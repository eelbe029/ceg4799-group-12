#!/usr/bin/env python3
"""M7 : pilote Python du harnais C. Lance bin/harness, lui envoie les requetes
par le protocole texte (voir src/harness.c), compare chaque decision au
comportement specifie (INTERFACE.md) et ecrit une trace par suite.

Suites (scenarios de la demo du 8 decembre entre crochets) :
  etat_sur     [1] init, etat sur, journal vide; reinitialisation -> etat sur
  valides      [2] une requete autorisee par role, decision + entree d'audit
  corpus       [3] corpus/corpus.jsonl : chaque entree refusee et consignee
  saturation   [5] file d'audit (300 decisions) et limiteur (15 req en 140 ms)

Usage : python3 -I run_harness.py [--suite NOM ...] [--harness CHEMIN]
                                  [--traces DOSSIER] [--quiet]
Code de sortie : 0 si tout passe, 1 sinon.
"""
import argparse
import datetime
import json
import pathlib
import platform
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent                              # projet/moniteur
DEFAULT_HARNESS = HERE / "bin" / ("harness.exe" if sys.platform == "win32" else "harness")
DEFAULT_TRACES = ROOT / "traces" / ("windows" if sys.platform == "win32" else "linux")
CORPUS = ROOT / "corpus" / "corpus.jsonl"
AUDIT_CAP = 256
RATE_LIMIT = 10
ROLES = {0: "operateur", 1: "auditeur", 2: "admin"}


def kv(tokens):
    return dict(t.split("=", 1) for t in tokens if "=" in t)


class Harness:
    """Processus bin/harness, dialogue ligne a ligne."""

    def __init__(self, exe, log):
        self.log = log
        self.p = subprocess.Popen([str(exe)], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  text=True, encoding="ascii", bufsize=1)
        self.now = 1000

    def cmd(self, line, multi=False):
        self.log(f"> {line}")
        self.p.stdin.write(line + "\n")
        self.p.stdin.flush()
        out = []
        while True:
            r = self.p.stdout.readline()
            if not r:
                raise RuntimeError(f"le harnais s'est arrete apres « {line} »")
            r = r.rstrip("\n")
            out.append(r)
            self.log(f"< {r}")
            if not multi or r == "END" or r.startswith("ERROR"):
                break
        return out

    def state(self, tag="STATE"):
        r = self.cmd(tag)[0].split()
        return kv(r[1:])

    def submit(self, client, role, payload: bytes, now=None, step=150):
        """Par defaut le temps avance de 150 ms : moins de 10 req/s par client."""
        if now is None:
            self.now += step
            now = self.now
        r = self.cmd(f"SUBMIT {client} {role} {now} {payload.hex() or '-'}")[0].split()
        if r[0] != "RESULT":
            raise RuntimeError(" ".join(r))
        d = kv(r[3:])
        d["decision"], d["cause"] = r[1], r[2]
        return d

    def close(self):
        try:
            self.p.stdin.write("QUIT\n")
            self.p.stdin.flush()
            self.p.wait(timeout=5)
        except Exception:
            self.p.kill()


class Suite:
    def __init__(self, name, trace_dir, quiet):
        self.name, self.quiet = name, quiet
        self.lines, self.ok, self.ko, self.warn = [], 0, 0, 0
        self.path = trace_dir / f"{name}.txt"

    def log(self, s):
        self.lines.append(s)

    def check(self, cond, what, warn_only=False):
        tag = "PASS" if cond else ("WARN" if warn_only else "FAIL")
        if cond:
            self.ok += 1
        elif warn_only:
            self.warn += 1
        else:
            self.ko += 1
        self.lines.append(f"[{tag}] {what}")
        if not self.quiet and (not cond):
            print(f"  [{tag}] {what}")

    def save(self, header):
        summary = f"== {self.name} : {self.ok} PASS, {self.ko} FAIL, {self.warn} WARN"
        self.path.write_text("\n".join(header + self.lines + [summary]) + "\n", encoding="utf-8")
        try:
            shown = self.path.resolve().relative_to(ROOT).as_posix()
        except ValueError:
            shown = str(self.path)
        print(summary + f"   -> {shown}")
        return self.ko == 0


# ---------------------------------------------------------------------------

def suite_etat_sur(h, s):
    st = h.state("INIT")
    s.check(st.get("safe") == "1", "INIT : etat sur (safe=1)")
    s.check(st.get("count") == "0" and st.get("total") == "0", "INIT : journal vide (count=0, total=0)")
    s.check(st.get("overflow") == "0" and st.get("lost") == "0", "INIT : aucun debordement, aucune perte")
    for i in range(3):
        h.submit(1, 0, b"ouvrir.A.B.tcp.80.new")
    h.submit(1, 0, b"; rm -rf /")
    st = h.state()
    s.check(st.get("count") == "4", f"4 decisions consignees avant reinitialisation (count={st.get('count')})")
    st = h.state("RESET")
    s.check(st.get("safe") == "1", "RESET : retour a l'etat sur")
    s.check(st.get("count") == "0" and st.get("total") == "0", "RESET : journal vide")
    r = h.submit(1, 0, b"ouvrir.A.B.tcp.80.new")
    s.check(r["decision"] == "ALLOW", "apres RESET : la politique est toujours chargee (requete P2 autorisee)")


def suite_valides(h, s):
    h.state("INIT")
    cases = [
        (0, b"ouvrir.A.B.tcp.80.new", "operateur : nouvelle connexion HTTP A -> B (P2)"),
        (0, b"ouvrir.B.A.tcp.80.est", "operateur : retour d'une session etablie (P3)"),
        (0, b"etat", "operateur : lecture de l'etat"),
        (1, b"etat", "auditeur : lecture de l'etat"),
        (1, b"journal", "auditeur : lecture du journal"),
        (2, b"ouvrir.A.B.tcp.80.rel", "admin : flux RELATED (P3)"),
        (2, b"journal", "admin : lecture du journal"),
    ]
    for n, (role, p, what) in enumerate(cases, start=1):
        r = h.submit(10 + role, role, p)
        s.check(r["decision"] == "ALLOW" and r["cause"] == "OK", f"{what} -> {r['decision']} {r['cause']}")
        s.check(r.get("count") == str(n) and r.get("last", "").endswith("/ALLOW/OK"),
                f"  entree d'audit no {n} = ALLOW/OK (last={r.get('last')})")
    h.cmd("AUDIT", multi=True)


def suite_corpus(h, s):
    h.state("INIT")
    entries = [json.loads(l) for l in CORPUS.read_text(encoding="utf-8").splitlines() if l.strip()]
    s.check(len(entries) >= 30, f"corpus : {len(entries)} entrees (>= 30 exige par M7)")
    for n, e in enumerate(entries, start=1):
        r = h.submit(20, e["role"], bytes.fromhex(e["payload_hex"]))
        s.check(r["decision"] == "DENY",
                f"{e['id']:8s} ({e['origine'].split(' (')[0]}) {e['description'][:50]} -> {r['decision']}")
        s.check(r.get("count") == str(n) and "/DENY/" in r.get("last", ""),
                f"  {e['id']} consignee (entree no {n}, last={r.get('last')})")
        s.check(r["cause"] == e["cause_attendue"],
                f"  {e['id']} cause {r['cause']} (attendue {e['cause_attendue']})", warn_only=True)
    h.cmd("AUDIT", multi=True)


def suite_saturation(h, s):
    # --- File d'audit : 300 decisions > capacite 256 -----------------------
    h.state("INIT")
    n_total = AUDIT_CAP + 44
    for i in range(n_total):
        # 30 clients en alternance, 30 ms d'ecart : ~1 req/s par client, sous la limite
        h.submit(100 + i % 30, 0, b"ouvrir.A.B.tcp.80.new" if i % 2 else b"ouvrir.B.A.tcp.22.new", step=30)
    st = h.state()
    total, count, lost = int(st["total"]), int(st["count"]), int(st["lost"])
    s.check(total == n_total, f"file d'audit : total={total} (attendu {n_total})")
    s.check(count <= AUDIT_CAP, f"file d'audit : conservees={count} <= {AUDIT_CAP}")
    s.check(count + lost == total, f"aucune perte silencieuse : conservees + perdues = {count} + {lost} = {total}")
    s.check(st.get("overflow") == "1", "debordement signale (overflow=1)")
    out = h.cmd("AUDIT", multi=True)
    seqs = [int(kv(l.split())["seq"]) for l in out if l.startswith("ENTRY")]
    s.check(seqs == sorted(seqs) and len(set(seqs)) == len(seqs),
            f"ordre des entrees preserve (seq strictement croissants, {len(seqs)} entrees)")

    # --- Limiteur de debit : 15 requetes en 140 ms pour un meme client ------
    h.state("RESET")
    t0 = 50_000
    res = [h.submit(7, 0, b"ouvrir.A.B.tcp.80.new", now=t0 + 10 * i) for i in range(15)]
    first, rest = res[:RATE_LIMIT], res[RATE_LIMIT:]
    s.check(all(r["cause"] != "RATE_LIMIT" for r in first), f"limiteur : les {RATE_LIMIT} premieres passent")
    s.check(all(r["decision"] == "DENY" and r["cause"] == "RATE_LIMIT" for r in rest),
            f"limiteur : les {len(rest)} suivantes refusees RATE_LIMIT")
    s.check(int(h.state()["total"]) == 15, "limiteur : les 15 requetes sont consignees (refus compris)")
    other = h.submit(8, 0, b"ouvrir.A.B.tcp.80.new", now=t0 + 141)
    s.check(other["cause"] != "RATE_LIMIT", "limiteur : un autre client n'est pas penalise")
    later = h.submit(7, 0, b"ouvrir.A.B.tcp.80.new", now=t0 + 1200)
    s.check(later["cause"] != "RATE_LIMIT", "limiteur : le client 7 repasse apres la fenetre de 1000 ms")


SUITES = {"etat_sur": suite_etat_sur, "valides": suite_valides,
          "corpus": suite_corpus, "saturation": suite_saturation}


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--suite", nargs="*", choices=list(SUITES), default=list(SUITES))
    ap.add_argument("--harness", default=str(DEFAULT_HARNESS))
    ap.add_argument("--traces", default=str(DEFAULT_TRACES))
    ap.add_argument("--quiet", action="store_true")
    a = ap.parse_args()

    exe = pathlib.Path(a.harness)
    if not exe.exists():
        sys.exit(f"Harnais introuvable : {exe}\nConstruire d'abord : gprbuild -P harnais.gpr")
    trace_dir = pathlib.Path(a.traces)
    trace_dir.mkdir(parents=True, exist_ok=True)
    header = [f"# {datetime.datetime.now().isoformat(timespec='seconds')}  "
              f"{platform.system()} {platform.release()}  python {platform.python_version()}",
              f"# $ python3 run_harness.py --suite <suite>   (harnais : {exe.name})"]
    all_ok = True
    for name in a.suite:
        s = Suite(name, trace_dir, a.quiet)
        h = Harness(exe, s.log)
        try:
            SUITES[name](h, s)
        except Exception as ex:   # un plantage du moniteur est un echec, pas une exception python
            s.check(False, f"suite interrompue : {ex}")
        finally:
            h.close()
        all_ok &= s.save(header + [f"# suite : {name}"])
    print("RESULTAT GLOBAL :", "PASS" if all_ok else "FAIL")
    sys.exit(0 if all_ok else 1)


if __name__ == "__main__":
    main()
