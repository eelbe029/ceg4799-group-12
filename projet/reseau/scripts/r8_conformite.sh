#!/bin/bash
# R8 : rejoue les paquets d'essai de projet/moniteur/decision/tests/test_decision.adb
# sur le banc reel et compare a la decision attendue (sortie de test_decision,
# qui applique Decision_Function.Decide, prouvee en R7).
#
# Prealable : charger la politique correcte sur le routeur.
#   docker exec seed-router sh -c "$(cat ../../reseau/scripts/charger_parefeu.sh)"
# (ou copier le script dans le conteneur puis l'executer - voir LISEZMOI.md)
#
# Sortie : traces/R8_conformite.txt (paquet par paquet, ALLOW/DENY observe)
# et le texte a reporter dans notes/R8_conformite.md.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
T="$HERE/traces"
SCRIPT_REMOTE=/tmp/r8_packet.py

docker cp "$HERE/scripts/r8_packet.py" "$HOST_A:$SCRIPT_REMOTE" >/dev/null
docker cp "$HERE/scripts/r8_packet.py" "$HOST_1:$SCRIPT_REMOTE" >/dev/null

drop_count() {
  docker exec "$ROUTER" iptables -L FORWARD -v -n -x 2>/dev/null \
    | grep "R5-P1-P4-P5 default deny" | awk '{print $1}'
}

# $1 label  $2 src-container  $3 src-ip  $4 dst-container  $5 dst-ip
# $6 proto  $7 dport  $8 flags(tcp only)  $9 attendu (ALLOW|DENY)
run_case() {
  local label=$1 srcc=$2 srcip=$3 dstc=$4 dstip=$5 proto=$6 dport=$7 flags=$8 attendu=$9
  local before after cap="/tmp/R8_${label}.pcap" observed
  before=$(drop_count)
  docker exec -d "$dstc" timeout 4 tcpdump -n -i any -c 1 \
    "ip src $srcip and ip dst $dstip" -w "$cap" 2>/dev/null || true
  sleep 0.3
  docker exec "$srcc" python3 "$SCRIPT_REMOTE" "$srcip" "$dstip" "$proto" "$dport" "$flags"
  sleep 2
  after=$(drop_count)
  # Compter les paquets reellement decodes plutot que tester la taille du
  # fichier : tcpdump -w ecrit un en-tete pcap de 24 octets des le demarrage,
  # meme pour zero paquet capture, donc "test -s" est toujours vrai et signale
  # ALLOW a tort (trouve pendant R8, voir notes/R8_conformite.md section 4.3).
  pkt_count=$(docker exec "$dstc" sh -c "tcpdump -r '$cap' 2>/dev/null | wc -l" 2>/dev/null || echo 0)
  if [ "${pkt_count:-0}" -gt 0 ]; then observed=ALLOW; else observed=DENY; fi
  docker exec "$dstc" rm -f "$cap" 2>/dev/null || true
  local verdict=OK
  [ "$observed" = "$attendu" ] || verdict="ECART"
  printf '%-24s attendu=%-6s observe=%-6s (deny_count %s->%s)  %s\n' \
    "$label" "$attendu" "$observed" "$before" "$after" "$verdict"
}

echo "== R8 - paquets a etat New / Invalid (une seule politique chargee a la fois) =="
{
  echo "# $(date -Is)   politique en place : scripts/charger_parefeu.sh"
  run_case new_http_A_to_B      "$HOST_A" "$IP_A" "$HOST_1" "$IP_1" tcp 80   S ALLOW
  run_case new_http_B_to_A      "$HOST_1" "$IP_1" "$HOST_A" "$IP_A" tcp 80   S DENY
  run_case new_telnet_A_to_B    "$HOST_A" "$IP_A" "$HOST_1" "$IP_1" tcp 23   S DENY
  run_case new_udp_port80_A_to_B "$HOST_A" "$IP_A" "$HOST_1" "$IP_1" udp 80  -  DENY
  run_case new_icmp_A_to_B      "$HOST_A" "$IP_A" "$HOST_1" "$IP_1" icmp 0   -  DENY
  run_case invalid_http_A_to_B  "$HOST_A" "$IP_A" "$HOST_1" "$IP_1" tcp 80   A  DENY
  # Source hors des deux reseaux du banc (modele Zone_Other) representee par
  # 192.168.60.99 (non attribuee, dans le sous-reseau B lui-meme) plutot
  # qu'une adresse reellement externe : cf. notes/R8_conformite.md, note sous
  # le tableau section 1, pour la justification (garde de securite de
  # r8_packet.py + risque de sortie du banc via la route par defaut).
  run_case new_http_other_to_B  "$HOST_A" 192.168.60.99 "$HOST_1" "$IP_1" tcp 80 S DENY
  run_case new_http_wrong_port  "$HOST_A" "$IP_A" "$HOST_1" "$IP_1" tcp 8080 S DENY
  run_case new_other_proto_port80 "$HOST_A" "$IP_A" "$HOST_1" "$IP_1" other 80 - DENY
} | tee "$T/R8_conformite.txt"

echo
echo "== R8 - established_A_to_B / established_reverse_dir (session reelle) =="
{
  echo "# session nc sur $IP_1:80, demarree pour ce test puis arretee"
  docker exec -d "$HOST_1" timeout 20 nc -lk 80
  sleep 1
  docker exec -d "$ROUTER" timeout 15 tcpdump -n -i "$CAP_IF" -w /tmp/R8_established.pcap "host $IP_1 and port 80"
  sleep 1
  docker exec "$HOST_A" bash -c "echo bonjour | timeout 5 nc $IP_1 80" && echo "aller (A->B) : donnees transmises = ALLOW (attendu ALLOW)"
  sleep 1
} | tee "$T/R8_established.txt"
sleep 15
docker cp "$ROUTER:/tmp/R8_established.pcap" "$HERE/captures/R8_established.pcap" >/dev/null 2>&1 || true
python3 -I "$HERE/scripts/pcap_stats.py" "$HERE/captures/R8_established.pcap" 2>/dev/null \
  | tee -a "$T/R8_established.txt" || true

echo
echo "Fait. Remplir notes/R8_conformite.md avec traces/R8_conformite.txt et traces/R8_established.txt."
echo "Pour le contre-exemple (section 4), charger scripts/charger_parefeu_bogue_R8.sh,"
echo "relancer uniquement new_http_other_to_B et new_http_B_to_A, puis recharger"
echo "scripts/charger_parefeu.sh (la politique correcte) et les rejouer une derniere fois."
