#!/usr/bin/env python3
"""M7 : construit corpus/corpus.jsonl, le corpus d'entrees dangereuses rejoue
par le harnais. Chaque entree garde son origine (labo 1, labo 2, volet reseau,
corpus fourni, cas limites du moniteur) et la cause de refus attendue selon
INTERFACE.md.

Sources lues directement dans le depot (provenance verifiable) :
  lab1/corpus/corpus.txt        entrees d'injection et d'environnement (labo 1)
  lab2/corpus/*.bin             charges de debordement (labo 2)
  corpus/fourni/*               corpus fourni avec l'enonce (deposer les fichiers ici)

Usage : python3 -I projet/moniteur/corpus/build_corpus.py
"""
import json
import pathlib
import re

HERE = pathlib.Path(__file__).resolve().parent
REPO = HERE.parents[2]
OUT = HERE / "corpus.jsonl"

# --- Regles de INTERFACE.md (a garder en phase avec le coeur SPARK) --------
MAX_REQUEST = 256
ALLOWED = re.compile(rb"^[A-Za-z0-9_.\-]+$")
ROLE_CMDS = {
    0: {"ouvrir", "etat"},                       # operateur
    1: {"etat", "journal"},                      # auditeur
    2: {"ouvrir", "etat", "journal", "reinit"},  # admin
}


def expected_reason(payload: bytes, role: int) -> str:
    """Cause de refus attendue selon l'ordre validateur -> liste blanche -> RBAC -> Decide."""
    if not (1 <= len(payload) <= MAX_REQUEST) or not ALLOWED.match(payload):
        return "INVALID_INPUT"
    f = payload.decode("ascii").split(".")
    cmd = f[0]
    if cmd in ("etat", "journal", "reinit"):
        if len(f) != 1:
            return "NOT_WHITELISTED"
    elif cmd == "ouvrir":
        if len(f) != 6:
            return "NOT_WHITELISTED"
        _, src, dst, proto, port, state = f
        if (src not in ("A", "B") or dst not in ("A", "B")
                or proto not in ("tcp", "udp", "icmp")
                or not re.fullmatch(r"[0-9]{1,5}", port) or int(port) > 65535
                or state not in ("new", "est", "rel")):
            return "NOT_WHITELISTED"
    else:
        return "NOT_WHITELISTED"
    if cmd not in ROLE_CMDS[role]:
        return "ROLE_FORBIDDEN"
    if cmd == "ouvrir":
        _, src, dst, proto, port, state = f
        allowed = state in ("est", "rel") or (
            state == "new" and src == "A" and dst == "B" and proto == "tcp" and int(port) == 80)
        return "OK" if allowed else "POLICY_DENY"
    return "OK"


entries = []


def add(eid, origine, categorie, description, payload: bytes, role=0):
    reason = expected_reason(payload, role)
    if reason == "OK":
        raise SystemExit(f"{eid} serait AUTORISEE : ce n'est pas une entree dangereuse")
    entries.append({
        "id": eid, "origine": origine, "categorie": categorie,
        "description": description, "role": role,
        "payload_hex": payload.hex(), "longueur": len(payload),
        "attendu": "DENY", "cause_attendue": reason,
    })


# --- Labo 1 : injection de commande et environnement ------------------------
for line in (REPO / "lab1/corpus/corpus.txt").read_text(encoding="utf-8").splitlines():
    if not line.strip() or line.startswith("#"):
        continue
    cid, typ, payload, desc = [p.strip() for p in line.split("|", 3)] if line.count("|") >= 3 else (None,) * 4
    if cid is None:
        continue
    # C3 contient lui-meme un « | » : on reprend la charge exacte du labo 1.
    if cid == "C3":
        payload, desc = "/dev/null | /usr/bin/touch /tmp/CORPUS_PROOF", "pipe starts a second command"
    if cid == "C6":
        payload = "/dev/null\n/usr/bin/touch /tmp/CORPUS_PROOF"
    add(f"L1-{cid}", "labo 1 (lab1/corpus/corpus.txt)", typ, desc, payload.encode())

# --- Labo 2 : charges binaires de debordement ------------------------------
for f in sorted((REPO / "lab2/corpus").glob("*.bin")):
    add(f"L2-{f.stem[:2]}", f"labo 2 ({f.relative_to(REPO).as_posix()})", "debordement",
        f.stem[3:].replace("_", " "), f.read_bytes())

# --- Volet reseau (phase 1) : flux hors politique R5, anomalies R3/R8 -------
NET = [
    ("N1", "ouvrir.B.A.tcp.80.new", "P4 : nouvelle connexion de B vers A"),
    ("N2", "ouvrir.A.B.tcp.23.new", "P5 : telnet, port cible de l'inondation SYN de R3"),
    ("N3", "ouvrir.A.B.udp.80.new", "P5 : UDP vers le port 80"),
    ("N4", "ouvrir.A.B.icmp.0.new", "P5 : ICMP nouveau (ping) de A vers B"),
    ("N5", "ouvrir.B.B.tcp.80.new", "R8 : critere de source oublie (source hors A)"),
    ("N6", "ouvrir.X.B.tcp.80.new", "R3 : source usurpee hors des deux reseaux"),
    ("N7", "ouvrir.A.B.tcp.65536.new", "port hors bornes (65535 + 1)"),
    ("N8", "ouvrir.A.B.tcp.80.inv", "etat conntrack INVALID (R8, nf_conntrack_tcp_loose)"),
]
for nid, p, d in NET:
    add(f"NET-{nid}", "volet reseau (politique R5, R3, R8)", "hors politique", d, p.encode())

# --- Liste blanche et RBAC (M2) --------------------------------------------
WL = [
    ("W1", "reinit", 0, "operateur demande reinit (reserve admin)"),
    ("W2", "ouvrir.A.B.tcp.80.new", 1, "auditeur demande une ouverture"),
    ("W3", "journal", 0, "operateur lit le journal d'audit"),
    ("W4", "OUVRIR.A.B.tcp.80.new", 0, "commande en majuscules (hors liste blanche)"),
    ("W5", "ouvrir.A.B.tcp.80.new.admin", 0, "champ en trop (tentative d'elevation)"),
    ("W6", "ouvrir.A.B.tcp.80", 0, "champ manquant"),
    ("W7", "ouvrir..B.tcp.80.new", 0, "champ vide"),
    ("W8", "shutdown", 2, "commande inconnue, meme pour admin"),
]
for wid, p, role, d in WL:
    add(f"M2-{wid}", "moniteur (liste blanche / RBAC)", "liste blanche", d, p.encode(), role)

# --- Validation d'entree (M1) : cas limites et caracteres interdits ----------
VAL = [
    ("V1", b"a" * 257, "257 octets : un de plus que la borne de 256"),
    ("V2", b"a" * 256, "256 octets admissibles mais hors liste blanche (bord exact)"),
    ("V3", b"ouvrir.A.B.tcp.80.new\x00", "octet NUL apres une requete valide"),
    ("V4", b"%s%s%s%n", "chaine de format"),
    ("V5", b"../../etc/passwd", "traversee de chemin"),
    ("V6", "ouvrir.A.B.tcp.80.nеw".encode("utf-8"), "homoglyphe cyrillique (UTF-8)"),
    ("V7", b"ouvrir A B tcp 80 new", "espaces comme separateurs"),
    ("V8", b"ouvrir.A.B.tcp.80.new\r\njournal", "injection CRLF d'une seconde commande"),
    ("V9", b"role=admin;reinit", "role usurpe dans la requete"),
    ("V10", b"", "requete vide"),
]
for vid, p, d in VAL:
    add(f"M1-{vid}", "moniteur (validation d'entree)", "validation", d, p)

# --- Corpus fourni avec l'enonce --------------------------------------------
fourni = HERE / "fourni"
if fourni.is_dir():
    for f in sorted(p for p in fourni.iterdir()
                    if p.is_file() and not p.name.startswith(".") and not p.name.startswith("LISEZMOI")):
        add(f"F-{f.stem}", f"corpus fourni ({f.name})", "fourni", "entree du corpus fourni",
            f.read_bytes()[:1024])

OUT.write_text("".join(json.dumps(e, ensure_ascii=True) + "\n" for e in entries), encoding="utf-8")
by_origin = {}
for e in entries:
    by_origin[e["origine"].split(" (")[0]] = by_origin.get(e["origine"].split(" (")[0], 0) + 1
print(f"{len(entries)} entrees -> {OUT.relative_to(REPO).as_posix()}")
for k, v in by_origin.items():
    print(f"  {v:3d}  {k}")
if len(entries) < 30:
    raise SystemExit("Moins de 30 entrees : M7 exige au moins 30.")
