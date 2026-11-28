#!/bin/bash
# R4 / T3 : rejoue la capture fautive et la capture normale dans Snort.
# Attendu : alerte(s) sid 1000401 sur R3_anomalie.pcap, AUCUNE sur R3_normal.pcap.
#
# Usage : ./r4_replay_snort.sh [capture_fautive] [capture_normale]
# -k none : ignore les sommes de controle (les captures du banc ont souvent des
#           sommes fausses a cause du dechargement, Snort les jetterait sinon).
set -uo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
BAD="${1:-$HERE/captures/R3_anomalie.pcap}"
GOOD="${2:-$HERE/captures/R3_normal.pcap}"
OUT="$HERE/traces/T3_snort.txt"
mkdir -p "$HERE/traces"
cd "$HERE/detection"
command -v snort >/dev/null || { echo "snort absent sur la VM : sudo apt install snort" >&2; exit 1; }
for f in "$BAD" "$GOOD"; do [ -f "$f" ] || { echo "Capture manquante : $f (lancer r3_anomalie.sh)" >&2; exit 1; }; done

run() {  # $1 = etiquette, $2 = pcap
  echo "===== $1 : $2"
  echo "\$ snort -q -k none -K none -A console -c snort.conf -r $(basename "$2")"
  local alerts
  # -K none : pas de journal sur disque (evite /var/log/snort, non accessible sans sudo)
  alerts=$(snort -q -k none -K none -A console -c snort.conf -r "$2" 2>&1)
  if echo "$alerts" | grep -qiE 'ERROR|Fatal'; then
    echo "$alerts"
    echo "-> Snort a echoue : resultat non valide (corriger snort.conf / local.rules)"
    exit 1
  fi
  echo "$alerts" | head -5
  local n
  n=$(echo "$alerts" | grep -c '1000401' || true)
  echo "-> $n alerte(s) sid:1000401"
  echo
}

{
  echo "# $(date -Is)   $(snort -V 2>&1 | grep -m1 -i version)"
  echo "# Regle :"; grep -v '^#' local.rules | sed 's/^/#   /'
  echo
  run "Capture FAUTIVE" "$BAD"
  run "Capture NORMALE" "$GOOD"
} | tee "$OUT"
