#!/bin/bash
# M8 / T10 (Linux) : construit, prouve et execute le moniteur et son banc
# d'essai, en gardant chaque sortie d'outil et les temps de preuve.
# Pendant Windows : build_prove_run.ps1. Comparaison : python3 compare.py
#
# Usage (depuis n'importe ou) : projet/moniteur/portage/build_prove_run.sh
# Sorties : projet/moniteur/traces/linux/{*.txt, resume.json}
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"          # projet/moniteur
OUT="$ROOT/traces/linux"
mkdir -p "$OUT"
# Projets prouves (le harnais est construit, jamais prouve).
PROVE_GPRS=("decision/decision.gpr" "monitor/monitor.gpr")
FAIL=0

run() {  # $1 = fichier de trace, reste = commande; ecrit commande + sortie
  local f="$OUT/$1"; shift
  { echo "\$ $*"; "$@"; echo "[code de sortie : $?]"; } > "$f" 2>&1
  tail -1 "$f" | grep -q "code de sortie : 0" || { echo "  ECHEC : $* (voir traces/linux/$(basename "$f"))"; FAIL=1; }
}

summary_line() {  # ligne « Total » du rapport GNATprove
  grep -m1 -E '^Total' "$1/obj/gnatprove/gnatprove.out" 2>/dev/null | tr -s ' ' || echo "rapport introuvable"
}

# Une ligne par element, meme ordre que build_prove_run.ps1 (compare.py s'y fie) :
# date, systeme, gnat, gprbuild, gnatprove, gcc, python
{
  echo "# $(date -Is)"
  echo "$(. /etc/os-release 2>/dev/null; echo "$PRETTY_NAME") $(uname -srm)"
  gnat --version 2>&1 | head -1
  gprbuild --version 2>&1 | head -1
  gnatprove --version 2>&1 | head -2 | paste -sd'/' - | sed 's#/# / #'
  gcc --version 2>&1 | head -1
  python3 --version 2>&1
} > "$OUT/versions.txt"
cat "$OUT/versions.txt"

declare -A FLOW_S PROVE_S TOTAL
for gpr in "${PROVE_GPRS[@]}"; do
  name=$(basename "$gpr" .gpr); dir="$ROOT/$(dirname "$gpr")"
  if [ ! -f "$ROOT/$gpr" ]; then echo "== $gpr absent, saute"; FAIL=1; continue; fi
  echo "== $name"
  run "${name}_build.txt" gprbuild -P "$ROOT/$gpr"
  t0=$(date +%s.%N); run "${name}_flow.txt"  gnatprove -P "$ROOT/$gpr" --mode=flow  --report=all -j0
  t1=$(date +%s.%N); run "${name}_prove.txt" gnatprove -P "$ROOT/$gpr" --mode=prove --level=2 --report=all -j0
  t2=$(date +%s.%N)
  FLOW_S[$name]=$(python3 -c "print(round($t1-$t0,2))"); PROVE_S[$name]=$(python3 -c "print(round($t2-$t1,2))")
  TOTAL[$name]=$(summary_line "$dir")
  echo "   flow ${FLOW_S[$name]} s, prove ${PROVE_S[$name]} s : ${TOTAL[$name]}"
done

echo "== harnais"
run "harnais_build.txt" gprbuild -P "$ROOT/harnais/harnais.gpr"
python3 -I "$ROOT/harnais/run_harness.py" --traces "$OUT" | tee "$OUT/harnais_resultat.txt"
HARNESS_RC=${PIPESTATUS[0]}
[ "$HARNESS_RC" -eq 0 ] || FAIL=1

python3 -I - "$OUT" <<PY
import json, sys, pathlib, re
out = pathlib.Path(sys.argv[1])
res = (out / "harnais_resultat.txt").read_text() if (out / "harnais_resultat.txt").exists() else ""
suites = {m[0]: {"pass": int(m[1]), "fail": int(m[2]), "warn": int(m[3])}
          for m in re.findall(r"== (\w+) : (\d+) PASS, (\d+) FAIL, (\d+) WARN", res)}
json.dump({
  "systeme": "Linux",
  "versions": (out / "versions.txt").read_text().splitlines(),
  "flow_s": {$(for k in "${!FLOW_S[@]}"; do printf '"%s": %s, ' "$k" "${FLOW_S[$k]}"; done)},
  "prove_s": {$(for k in "${!PROVE_S[@]}"; do printf '"%s": %s, ' "$k" "${PROVE_S[$k]}"; done)},
  "gnatprove_total": {$(for k in "${!TOTAL[@]}"; do printf '"%s": "%s", ' "$k" "${TOTAL[$k]}"; done)},
  "harnais": suites,
  "resultat_global": "PASS" if "RESULTAT GLOBAL : PASS" in res else "FAIL",
}, open(out / "resume.json", "w"), indent=2, ensure_ascii=True)
PY
echo "Resume : traces/linux/resume.json  (comparer : python3 portage/compare.py)"
exit $FAIL
