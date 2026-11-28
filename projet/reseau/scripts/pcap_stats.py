#!/usr/bin/env python3
"""Mesures R3 a partir d'un .pcap, sans dependance (ni Scapy ni tshark).

Usage : python3 -I pcap_stats.py fichier.pcap
Lien supporte : Ethernet (1), Linux cooked SLL (113), SLL2 (276), IPv4 brut (101).
"""
import collections
import struct
import sys


def packets(path):
    with open(path, "rb") as f:
        hdr = f.read(24)
        magic = hdr[:4]
        if magic in (b"\xd4\xc3\xb2\xa1", b"\x4d\x3c\xb2\xa1"):
            e = "<"
        elif magic in (b"\xa1\xb2\xc3\xd4", b"\xa1\xb2\x3c\x4d"):
            e = ">"
        else:
            sys.exit("Format non reconnu (pcapng? convertir : editcap -F pcap in out)")
        nano = magic in (b"\x4d\x3c\xb2\xa1", b"\xa1\xb2\x3c\x4d")
        linktype = struct.unpack(e + "I", hdr[20:24])[0]
        while True:
            rh = f.read(16)
            if len(rh) < 16:
                return
            sec, frac, incl, _ = struct.unpack(e + "IIII", rh)
            data = f.read(incl)
            yield sec + frac / (1e9 if nano else 1e6), linktype, data


def ip_payload(linktype, d):
    if linktype == 1:
        off, et = 14, struct.unpack(">H", d[12:14])[0]
        if et == 0x8100:
            off, et = 18, struct.unpack(">H", d[16:18])[0]
    elif linktype == 113:
        off, et = 16, struct.unpack(">H", d[14:16])[0]
    elif linktype == 276:
        off, et = 20, struct.unpack(">H", d[0:2])[0]
    elif linktype == 101:
        off, et = 0, 0x0800
    else:
        return None
    return d[off:] if et == 0x0800 else None


def main(path):
    n = 0
    t_first = t_last = None
    proto = collections.Counter()
    flags = collections.Counter()
    syn_src = collections.Counter()
    syn_keys = collections.Counter()   # (src, sport, seq) -> occurrences
    syn_dports = collections.defaultdict(set)
    syn_per_sec = collections.Counter()
    talkers = collections.Counter()
    for ts, lt, d in packets(path):
        n += 1
        t_first = ts if t_first is None else t_first
        t_last = ts
        ip = ip_payload(lt, d)
        if not ip or len(ip) < 20:
            proto["non-IPv4"] += 1
            continue
        ihl = (ip[0] & 0x0F) * 4
        p = ip[9]
        src = ".".join(map(str, ip[12:16]))
        dst = ".".join(map(str, ip[16:20]))
        talkers[f"{src} -> {dst}"] += 1
        proto[{1: "ICMP", 6: "TCP", 17: "UDP"}.get(p, str(p))] += 1
        if p == 6 and len(ip) >= ihl + 14:
            fl = ip[ihl + 13]
            syn, ack, rst, fin = fl & 2, fl & 16, fl & 4, fl & 1
            if syn and not ack:
                flags["SYN"] += 1
                syn_src[src] += 1
                sport, dport = struct.unpack(">HH", ip[ihl:ihl + 4])
                seq = struct.unpack(">I", ip[ihl + 4:ihl + 8])[0]
                syn_keys[(src, sport, seq)] += 1
                syn_dports[src].add(dport)
                syn_per_sec[int(ts)] += 1
            elif syn and ack:
                flags["SYN-ACK"] += 1
            elif rst:
                flags["RST"] += 1
            elif fin:
                flags["FIN"] += 1
            elif ack:
                flags["ACK (sans SYN)"] += 1

    dur = (t_last - t_first) if n else 0
    print(f"Fichier            : {path}")
    print(f"Paquets            : {n}   duree : {dur:.3f} s")
    print(f"Premier / dernier  : {t_first:.6f} / {t_last:.6f}" if n else "")
    print("Protocoles         : " + ", ".join(f"{k}={v}" for k, v in proto.most_common()))
    print("Drapeaux TCP       : " + ", ".join(f"{k}={v}" for k, v in flags.most_common()))
    print(f"Sources SYN dist.  : {len(syn_src)}")
    if syn_keys:
        retrans = sum(v - 1 for v in syn_keys.values())
        print(f"SYN uniques        : {len(syn_keys)}   retransmissions (meme src,port,seq) : {retrans}")
        print(f"Ports dest. max/src: {max(len(p) for p in syn_dports.values())}")
    if syn_per_sec:
        print(f"Pic SYN/s          : {max(syn_per_sec.values())}")
        if flags["SYN"]:
            ratio = flags["SYN-ACK"] / flags["SYN"]
            print(f"Ratio SYN-ACK/SYN  : {ratio:.2f}   ACK sans SYN : {flags['ACK (sans SYN)']}")
    print("Top 5 flux         :")
    for k, v in talkers.most_common(5):
        print(f"  {v:6d}  {k}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
