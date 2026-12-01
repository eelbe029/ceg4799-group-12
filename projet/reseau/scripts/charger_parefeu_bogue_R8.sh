#!/bin/sh
# R8 - variante VOLONTAIREMENT BOGUEE de scripts/charger_parefeu.sh, utilisee
# une seule fois pour provoquer et montrer un contre-exemple (section 4 du
# tableau de conformite, notes/R8_conformite.md), puis jamais redeployee.
#
# Bogue introduit : la regle P2 n'a plus le critere de source
# "-s 10.9.0.0/24". Elle autorise alors toute nouvelle connexion TCP:80 vers
# le reseau B, quelle que soit son origine - violation de P2 et de P4 (une
# connexion depuis B resterait exclue par -d 192.168.60.0/24 si le port
# source cote B n'est pas 80, mais une source hors des deux reseaux, ou une
# source interne a B visant un autre hote de B, passerait a tort).
#
# Run only inside the isolated course router container.
set -eu

iptables -F FORWARD
iptables -P FORWARD DROP

iptables -A FORWARD \
  -m conntrack --ctstate ESTABLISHED,RELATED \
  -m comment --comment "R5-P3 established-related return" \
  -j ACCEPT

# BOGUE R8 : critere de source "-s 10.9.0.0/24" oublie par rapport a la regle
# correcte de scripts/charger_parefeu.sh.
iptables -A FORWARD \
  -d 192.168.60.0/24 \
  -p tcp --dport 80 \
  -m conntrack --ctstate NEW \
  -m comment --comment "R5-P2 HTTP A to B (BOGUE: source non verifiee)" \
  -j ACCEPT

iptables -A FORWARD \
  -m comment --comment "R5-P1 log denied traffic" \
  -j LOG --log-prefix "FW-DROP " --log-level 4

iptables -A FORWARD \
  -m comment --comment "R5-P1-P4-P5 default deny" \
  -j DROP
