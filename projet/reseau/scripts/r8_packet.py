#!/usr/bin/env python3
"""R8 : emet UN paquet d'essai vers le banc isole, pour comparer la decision
observee (ce script) a la decision attendue (Decision_Function.Decide,
projet/moniteur/decision, R7).

Refuse d'emettre hors des deux reseaux du banc (meme garde que r3_synflood.py).

Usage (execute DANS le conteneur source, docker exec) :
  python3 r8_packet.py <src> <dst> <proto> <dport> [flags]

  proto  : tcp | udp | icmp | other   ("other" = IGMP, protocole 2, pour le
           cas new_other_proto_port80 : un protocole que la politique ne
           nomme pas)
  flags  : pour tcp seulement ; "S" (SYN, defaut = nouvelle connexion) ou
           "A" (ACK seul, aucun SYN prealable = etat INVALID cote conntrack)
"""
import sys

from scapy.all import IP, TCP, UDP, ICMP, send

BENCH_NETS = ("10.9.0.", "192.168.60.")

src, dst, proto, dport = sys.argv[1], sys.argv[2], sys.argv[3].lower(), int(sys.argv[4])
flags = sys.argv[5] if len(sys.argv) > 5 else "S"

if not (src.startswith(BENCH_NETS) and dst.startswith(BENCH_NETS)):
    sys.exit("Refus : source et destination doivent appartenir au banc isole "
             "(10.9.0.0/24 ou 192.168.60.0/24)")

ip = IP(src=src, dst=dst)
if proto == "tcp":
    pkt = ip / TCP(sport=51000, dport=dport, flags=flags, seq=1000)
elif proto == "udp":
    pkt = ip / UDP(sport=51000, dport=dport) / b"R8-test"
elif proto == "icmp":
    pkt = ip / ICMP(type=8, code=0)
elif proto == "other":
    pkt = ip / bytes([0x02, 0x00, 0x00, 0x00])  # IGMP-shaped payload, proto field set below
    pkt.proto = 2
else:
    sys.exit(f"proto inconnu : {proto}")

send(pkt, verbose=False)
print(f"envoye : {src} -> {dst} proto={proto} dport={dport} flags={flags if proto=='tcp' else '-'}")
