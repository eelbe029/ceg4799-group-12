#!/usr/bin/env python3
"""M8 : compare traces/linux/resume.json et traces/windows/resume.json et
ecrit le tableau d'une page notes/M8_tableau.md (resultats d'essai, messages
des outils, temps de preuve). Les adaptations et la remarque sur la VM sont
dans notes/M8_portage.md, a completer a la main.

Usage : python3 -I projet/moniteur/portage/compare.py
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
data = {}
for osname in ("linux", "windows"):
    f = ROOT / "traces" / osname / "resume.json"
    if not f.exists():
        sys.exit(f"Manque {f.relative_to(ROOT).as_posix()} : lancer d'abord le script de portage sur ce systeme.")
    data[osname] = json.loads(f.read_text(encoding="utf-8-sig"))

L, W = data["linux"], data["windows"]


def cell(d, *keys):
    for k in keys:
        d = d.get(k, {}) if isinstance(d, dict) else {}
    return d if d != {} else "-"


def same(a, b):
    return "identique" if a == b else "**ECART**"


rows = [("Systeme", L["versions"][1] if len(L["versions"]) > 1 else "-",
         W["versions"][1] if len(W["versions"]) > 1 else "-", "")]
for i, label in ((2, "GNAT"), (3, "gprbuild"), (4, "GNATprove"), (5, "gcc")):
    rows.append((label, L["versions"][i] if len(L["versions"]) > i else "-",
                 W["versions"][i] if len(W["versions"]) > i else "-", ""))
for proj in sorted(set(L.get("gnatprove_total", {})) | set(W.get("gnatprove_total", {}))):
    a, b = cell(L, "gnatprove_total", proj), cell(W, "gnatprove_total", proj)
    rows.append((f"GNATprove {proj} (Total)", a, b, same(a, b)))
    rows.append((f"Temps flow {proj} (s)", cell(L, "flow_s", proj), cell(W, "flow_s", proj), ""))
    rows.append((f"Temps prove {proj}, niveau 2 (s)", cell(L, "prove_s", proj), cell(W, "prove_s", proj), ""))
for suite in sorted(set(L.get("harnais", {})) | set(W.get("harnais", {}))):
    fmt = lambda d: (f"{d['pass']} PASS / {d['fail']} FAIL / {d['warn']} WARN" if isinstance(d, dict) and "pass" in d else "-")
    a, b = fmt(cell(L, "harnais", suite)), fmt(cell(W, "harnais", suite))
    rows.append((f"Harnais : suite {suite}", a, b, same(a, b)))
rows.append(("Resultat global", L["resultat_global"], W["resultat_global"],
             same(L["resultat_global"], W["resultat_global"])))

md = ["# M8 - Portage Windows / Linux (essai T10) : tableau comparatif", "",
      "Genere par `portage/compare.py` a partir de `traces/{linux,windows}/resume.json`.",
      "Sorties completes des outils : `traces/linux/*.txt`, `traces/windows/*.txt`.", "",
      "| Element | Linux | Windows | Comparaison |", "|---|---|---|---|"]
md += [f"| {a} | {b} | {c} | {d} |" for a, b, c, d in rows]
md += ["", "Adaptations, ecarts expliques et limites : voir `notes/M8_portage.md`.",
       "Une machine virtuelle n'est pas une plateforme materielle distincte : si la VM SEED "
       "tourne sur le meme PC que Windows, les deux colonnes partagent le meme processeur "
       "et la meme memoire; seuls le systeme d'exploitation et la chaine d'outils changent."]
out = ROOT / "notes" / "M8_tableau.md"
out.parent.mkdir(exist_ok=True)
out.write_text("\n".join(md) + "\n", encoding="utf-8")
print("\n".join(md))
