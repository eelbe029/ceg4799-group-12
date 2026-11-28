#!/bin/bash
# R1 / T1 : trois captures, chacune avec un filtre BPF different
# (protocole, hote, sous-reseau). Capture sur la patte interne du routeur;
# trafic mixte genere pendant chaque capture pour montrer que SEUL le trafic
# vise est retenu.
#
# Usage (VM SEED, banc demarre) : ./scripts/r1_captures.sh
# Sorties : captures/R1_*.pcap et traces/R1_*.txt (commande + tcpdump -r)
# A lancer AVANT le chargement des regles de B (ou avec ICMP/telnet autorises).
set -euo pipefail
source "$(dirname "$0")/lib.sh"

traffic() {
  # Trafic mixte qui traverse le routeur : ICMP + TCP vers host1 et host2,
  # plus de l'ICMP du reseau interne vers le routeur.
  docker exec "$HOST_A" ping -c 3 -W 1 "$IP_1"   >/dev/null 2>&1 || true
  docker exec "$HOST_A" ping -c 3 -W 1 "$IP_2"   >/dev/null 2>&1 || true
  docker exec "$HOST_A" bash -c "timeout 2 bash -c '</dev/tcp/$IP_1/23'" >/dev/null 2>&1 || true
  docker exec "$HOST_A" bash -c "timeout 2 bash -c '</dev/tcp/$IP_2/23'" >/dev/null 2>&1 || true
  docker exec "$HOST_1" ping -c 2 -W 1 "$IP_R_INT" >/dev/null 2>&1 || true
}

capture() {  # $1 = nom, $2 = filtre BPF
  local name="$1" filter="$2" pcap="/tmp/R1_$1.pcap"
  local trace="$HERE/traces/R1_$name.txt"
  echo "== $name : filtre « $filter » sur $ROUTER:$CAP_IF"
  docker exec -d "$ROUTER" timeout 12 tcpdump -n -i "$CAP_IF" -w "$pcap" "$filter"
  sleep 1; traffic; sleep 12
  docker cp "$ROUTER:$pcap" "$HERE/captures/R1_$name.pcap" >/dev/null
  {
    echo "# $(date -Is)  routeur=$ROUTER interface=$CAP_IF"
    echo "\$ docksh $ROUTER"
    echo "# tcpdump -n -i $CAP_IF -w $pcap '$filter'"
    echo "# tcpdump -n -r $pcap"
    tcpdump -n -r "$HERE/captures/R1_$name.pcap" 2>&1
  } > "$trace"
  echo "   $(( $(wc -l < "$trace") - 4 )) paquets -> traces/R1_$name.txt"
}

capture proto_icmp  "icmp"
capture hote_host1  "host $IP_1"
capture sousres_int "net $NET_INT and not icmp"

echo "== Verification « seul le trafic vise » (0 attendu partout)"
{
  echo "icmp  : $(tcpdump -n -r "$HERE/captures/R1_proto_icmp.pcap"  'not icmp'      2>/dev/null | wc -l) paquet(s) hors filtre"
  echo "hote  : $(tcpdump -n -r "$HERE/captures/R1_hote_host1.pcap"  "not host $IP_1" 2>/dev/null | wc -l) paquet(s) hors filtre"
  echo "reseau: $(tcpdump -n -r "$HERE/captures/R1_sousres_int.pcap" 'icmp'          2>/dev/null | wc -l) paquet(s) hors filtre"
} | tee "$HERE/traces/R1_verification.txt"
