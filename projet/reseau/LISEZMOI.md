# Volet reseau - Phase 1 (R1-R4, essais T1-T3) et politique/decision (R5-R8)

Banc : `Labsetup/`, copie du Labsetup du « Firewall Exploration Lab » de SEED
(source : https://seedsecuritylabs.org/Labs_20.04/Files/Firewall/Labsetup.zip,
indique par l'assistant; seuls docker-compose.yml, router/ et volumes/ sont
repris), avec UNE seule ligne ajoutee par rapport a l'original : dans
`docker-compose.yml`, service `Router`, `sysctls:` contient aussi
`net.netfilter.nf_conntrack_tcp_loose=0` (defaut Linux : `1`). Deviation
necessaire pour R8 - voir `notes/R8_conformite.md`, section 4.1, pour la
cause et le contre-exemple qui l'a revelee. Hotes : hostA 10.9.0.5; host1-3
192.168.60.5-7; routeur seed-router 10.9.0.11 / 192.168.60.11 (pare-feu,
chaine FORWARD).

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

## Politique, regles et fonction de decision (R5-R8)
```bash
docker exec -i seed-router sh < scripts/charger_parefeu.sh   # R6, sur le routeur
cd ../moniteur/decision && gprbuild -P decision.gpr && ./bin/test_decision   # R7
cd ../../reseau && ./scripts/r8_conformite.sh                 # R8 -> traces/R8_*.txt
```
`notes/politique_R5.md` (politique numerotee), `scripts/charger_parefeu.sh`
(regles R6), `projet/moniteur/decision/` (fonction de decision SPARK, R7,
projet GPR distinct), `notes/R7_fonction_decision.md`,
`notes/R8_conformite.md` (tableau de conformite et contre-exemple).
`scripts/charger_parefeu_bogue_R8.sh` : variante buguee utilisee UNE SEULE
FOIS pour la demonstration du contre-exemple de R8, jamais deployee autrement.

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
| `notes/` | R1 annotations, R2 tableau, R3 investigation, R4 discussion, politique R5, fonction de decision R7, conformite R8 | dossier |
| `DEMO_A.md` | Deroule de la demonstration T1 + T3 | demo |
| `scripts/r8_packet.py` | Emetteur d'un paquet d'essai (meme garde que `r3_synflood.py`) | R8 |
| `scripts/r8_conformite.sh` | Rejoue les 12 cas de test, compare a `Decide`, tee vers `traces/R8_*.txt` | R8 |
| `scripts/charger_parefeu_bogue_R8.sh` | Variante buguee (critere de source oublie), demonstration unique du contre-exemple | R8 |
| `../moniteur/decision/` | Projet GPR SPARK, fonction de decision `Decision_Function.Decide` (prouvee R7, reprise par le moniteur phase 2) | R7 |

## Securite (usage autorise)
Les scripts ne visent que les conteneurs du banc. `r3_synflood.py` refuse toute
cible hors 10.9.0.0/24 et 192.168.60.0/24 et n'usurpe que des adresses
inexistantes de 10.9.0.0/24 (100-250). Le routeur ayant une route par defaut vers
10.9.0.1, des sources publiques feraient sortir les SYN-ACK du banc.
