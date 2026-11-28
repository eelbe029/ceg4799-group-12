# Volet reseau - Phase 1 (R1-R4, essais T1-T3)

Banc : `Labsetup/`, copie non modifiee du Labsetup du « Firewall Exploration
Lab » de SEED (source : https://seedsecuritylabs.org/Labs_20.04/Files/Firewall/Labsetup.zip,
indique par l'assistant; seuls docker-compose.yml, router/ et volumes/ sont
repris). Hotes : hostA 10.9.0.5; host1-3 192.168.60.5-7; routeur seed-router
10.9.0.11 / 192.168.60.11 (pare-feu, chaine FORWARD).

## Demarrer / arreter le banc (VM SEED, depuis ce dossier)
```bash
cd Labsetup && dcbuild && dcup -d && dockps && cd ..
```
```bash
cd Labsetup && dcdown && cd ..
```

## Lancer le volet reseau (depuis ce dossier)
```bash
chmod +x scripts/*.sh
./scripts/r1_captures.sh          # R1 -> captures/R1_*.pcap, traces/R1_*.txt
./scripts/r3_anomalie.sh          # R3 -> captures/R3_*.pcap, traces/R3_*.txt
./scripts/r4_replay_snort.sh      # R4 -> traces/T3_snort.txt
```
R1 et R3 doivent tourner AVANT le chargement des regles de la politique (B),
ou avec ICMP et telnet autorises de 10.9.0.0/24 vers 192.168.60.0/24.

| Chemin | Contenu | Exigence |
|---|---|---|
| `Labsetup/` | Banc SEED (docker-compose.yml, image du routeur) | R1 |
| `bench.env` | Noms des conteneurs, adresses, plage d'usurpation | - |
| `scripts/lib.sh` | Verifie que le banc tourne; trouve la patte interne du routeur | - |
| `scripts/r1_captures.sh` | 3 captures, 3 filtres BPF (protocole, hote, sous-reseau) + verification | R1 / T1 |
| `scripts/r3_anomalie.sh` | Capture temoin + rafale SYN bornee + essai discriminant | R3 / T2 |
| `scripts/r3_synflood.py` | Emetteur Scapy (2000 SYN max, cibles et sources limitees au banc) | R3 |
| `scripts/pcap_stats.py` | Mesures sans dependance (SYN, retransmissions, sources, pic/s) | R3 |
| `scripts/r4_replay_snort.sh` | Rejeu Snort sur capture fautive et normale | R4 / T3 |
| `detection/` | Regle Snort (sid 1000401) et configuration minimale | R4 |
| `captures/` | `.pcap` cites dans le dossier (+ `img/` : captures d'ecran T1) | R1-R4 |
| `traces/` | Commande executee + sortie, pour chaque essai | T1-T3 |
| `notes/` | R1 annotations, R2 tableau, R3 investigation, R4 discussion | dossier |
| `DEMO_A.md` | Deroule de la demonstration T1 + T3 | demo |

## Securite (usage autorise)
Les scripts ne visent que les conteneurs du banc. `r3_synflood.py` refuse toute
cible hors 10.9.0.0/24 et 192.168.60.0/24 et n'usurpe que des adresses
inexistantes de 10.9.0.0/24 (100-250). Le routeur ayant une route par defaut vers
10.9.0.1, des sources publiques feraient sortir les SYN-ACK du banc.
