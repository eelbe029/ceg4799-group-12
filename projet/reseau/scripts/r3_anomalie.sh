#!/bin/bash
# R3 / T2 : captures et mesures de l'investigation.
#   captures/R3_normal.pcap   : 5 connexions telnet legitimes (temoin, sert aussi a R4)
#   captures/R3_anomalie.pcap : rafale de SYN + connexions legitimes pendant/apres
#   traces/R3_*.txt           : mesures de l'essai discriminant et statistiques
#
# Symptome (vu dans la capture) : pic de SYN vers host1:23 dont les poignees
# de main ne se terminent pas. Hypotheses a departager :
#   H1  inondation SYN a sources usurpees (attaque)
#   H2  clients legitimes dont le chemin de retour est casse (retransmissions)
#   H3  balayage de ports par un seul hote
# Essai discriminant (chaque hypothese predit autre chose) :
#   - sources distinctes et numeros de sequence : H1 = beaucoup de sources,
#     sequences toutes differentes; H2 = memes (src,port,seq) retransmis;
#     H3 = une source, beaucoup de ports de destination
#   - les sources existent-elles? (voisins ARP du routeur, ping) : H1 = non
#   - le noyau signale-t-il « Possible SYN flooding »? H1 = oui
set -euo pipefail
source "$(dirname "$0")/lib.sh"
T="$HERE/traces"
FILTER="tcp port 23"

try_connect() {  # $1 = etiquette
  local t0 t1 rc
  t0=$(date +%s%N)
  if docker exec "$HOST_A" bash -c "timeout 5 bash -c '</dev/tcp/$IP_1/23'" 2>/dev/null; then rc=OK; else rc=ECHEC; fi
  t1=$(date +%s%N)
  echo "$1 : connexion $IP_A -> $IP_1:23 = $rc ($(( (t1 - t0) / 1000000 )) ms)"
}
syn_recv() { docker exec "$HOST_1" bash -c "netstat -tna 2>/dev/null | grep -c SYN_RECV" || true; }

echo "== Capture temoin (trafic normal) sur $ROUTER:$CAP_IF"
docker exec -d "$ROUTER" timeout 15 tcpdump -n -i "$CAP_IF" -w /tmp/R3_normal.pcap "$FILTER"
sleep 1
{ echo "# $(date -Is)"; for i in 1 2 3 4 5; do try_connect "normal $i"; sleep 1; done; } | tee "$T/R3_normal_connexions.txt"
sleep 10
docker cp "$ROUTER:/tmp/R3_normal.pcap" "$HERE/captures/R3_normal.pcap" >/dev/null

echo "== Capture anomalie"
docker cp "$HERE/scripts/r3_synflood.py" "$HOST_A:/tmp/r3_synflood.py"
docker exec "$ROUTER" ip neigh flush all 2>/dev/null || true
docker exec -d "$ROUTER" timeout 40 tcpdump -n -i "$CAP_IF" -w /tmp/R3_anomalie.pcap "$FILTER"
sleep 1
{
  echo "# $(date -Is)   interface de capture : $ROUTER:$CAP_IF"
  echo "sysctl host1 : $(docker exec "$HOST_1" sysctl -n net.ipv4.tcp_syncookies 2>/dev/null | sed 's/^/tcp_syncookies=/') $(docker exec "$HOST_1" sysctl -n net.ipv4.tcp_max_syn_backlog 2>/dev/null | sed 's/^/tcp_max_syn_backlog=/')"
  echo "SYN_RECV sur host1 avant   : $(syn_recv)"
  docker exec -d "$HOST_A" python3 /tmp/r3_synflood.py "$IP_1" 23 1500 "$SPOOF_PREFIX" "$SPOOF_MIN" "$SPOOF_MAX"
  sleep 3
  echo "SYN_RECV sur host1 pendant : $(syn_recv)"
  try_connect "pendant la rafale"
  sleep 3
  echo
  echo "-- Les sources existent-elles? (table ARP du routeur, cote externe)"
  echo "Voisins 10.9.0.x FAILED/INCOMPLETE : $(docker exec "$ROUTER" ip neigh show | grep -E "^$SPOOF_PREFIX" | grep -cE 'FAILED|INCOMPLETE' || true)"
  echo "Voisins 10.9.0.x REACHABLE/STALE   : $(docker exec "$ROUTER" ip neigh show | grep -E "^$SPOOF_PREFIX" | grep -cE 'REACHABLE|STALE|DELAY' || true)"
  for ip in "${SPOOF_PREFIX}$SPOOF_MIN" "${SPOOF_PREFIX}$(( (SPOOF_MIN + SPOOF_MAX) / 2 ))" "${SPOOF_PREFIX}$SPOOF_MAX"; do
    if docker exec "$ROUTER" ping -c 1 -W 1 "$ip" >/dev/null 2>&1; then r="repond"; else r="aucune reponse"; fi
    echo "ping $ip depuis le routeur : $r"
  done
  echo
  echo "-- Message du noyau (journal partage avec la VM)"
  docker exec "$HOST_1" dmesg 2>/dev/null | grep -i 'syn flooding' | tail -2 || echo "(dmesg inaccessible; sur la VM : sudo dmesg | grep -i 'syn flooding')"
  sleep 15
  echo
  echo "SYN_RECV sur host1 apres   : $(syn_recv)"
  try_connect "apres la rafale"
} | tee "$T/R3_essai_discriminant.txt"
sleep 15
docker cp "$ROUTER:/tmp/R3_anomalie.pcap" "$HERE/captures/R3_anomalie.pcap" >/dev/null

echo "== Mesures"
for f in normal anomalie; do
  python3 -I "$HERE/scripts/pcap_stats.py" "$HERE/captures/R3_$f.pcap" | tee "$T/R3_stats_$f.txt"
  echo
done
echo "Fait. Remplir notes/R3_investigation.md avec ces chiffres."
