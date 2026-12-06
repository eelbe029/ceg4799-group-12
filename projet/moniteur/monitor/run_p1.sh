#!/bin/bash
# Partie 1 (M1-M3) : construit, prouve (flow puis prove niveau 2) et execute
# les essais du moniteur. Chaque sortie est gardee dans traces/ avec la
# commande executee (exigence « les traces montrent la commande et le resultat »).
#
# Usage (VM SEED) : projet/moniteur/monitor/run_p1.sh [flow|prove|test|all]
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"            # projet/moniteur/monitor
T="$HERE/../traces"
mkdir -p "$T"
cd "$HERE"
WHAT="${1:-all}"

# test : gprbuild seulement; flow/prove : gnatprove en plus
need="gprbuild"; [ "$WHAT" = test ] || need="gprbuild gnatprove"
for tool in $need; do
  command -v "$tool" >/dev/null || { echo "$tool absent du PATH (voir notes/P1_M1_M3_moniteur.md)"; exit 1; }
done
VERS="$( (command -v gnatprove >/dev/null && gnatprove --version || gnat --version) 2>&1 | head -1)"

step() {  # $1 = trace, reste = commande
  local f="$T/$1"; shift
  { echo "# $(date -Is)  $VERS"; echo "\$ $*"; "$@"; echo "[code de sortie : $?]"; } 2>&1 | tee "$f"
}

case "$WHAT" in
  flow|all)  step P1_flow.txt  gnatprove -P monitor.gpr --mode=flow --report=all -j1 ;;&
  prove|all) start=$(date +%s); step P1_prove.txt gnatprove -P monitor.gpr --mode=prove --level=2 --report=all -j1 -f
             echo "temps de preuve : $(( $(date +%s) - start )) s" | tee -a "$T/P1_prove.txt"
             grep -E '^(Total|Run-time|Assertions|Functional|Data|Flow|Initialization|Termination)' obj/gnatprove/gnatprove.out | tee "$T/P1_prove_resume.txt" ;;&
  test|all)  step P1_build.txt gprbuild -P monitor.gpr
             step P1_test_monitor.txt ./bin/test_monitor ;;
esac
