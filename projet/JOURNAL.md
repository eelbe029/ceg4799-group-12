# Journal d'equipe - Projet final (laboratoires 4 et 5)

CEG 4799 / CSI 4539 - Automne 2026 - Groupe 12
Equipe : El Hadj El Bechir, Souheib Al-ahdal, Sami Diouf
Depot : https://github.com/eelbe029/ceg4799-group-12 (dossier `projet/`)

Les dates et les auteurs ci-dessous viennent de l'historique Git (`git log`) et
des notes de chaque exigence (`reseau/notes/`, `moniteur/notes/`).
Fiches d'exigences detaillees et matrice : `moniteur/notes/M9_dossier.md`.

## 1. Repartition et rotation des roles

Le projet a ete decoupe en trois parts par phase. Le role de conception (ecrire
la specification ou le script), de preuve (lancer GNATprove ou l'outil et lire
le resultat) et de validation (rejouer les essais sur le banc) a tourne d'une
phase a l'autre et d'une exigence a l'autre.

| Phase | Part | Exigences | Conception | Preuve / outil | Validation sur banc |
|---|---|---|---|---|---|
| 1 | A - observer et detecter | R1-R4 | El Hadj | El Hadj (Snort) | El Hadj (VM SEED) |
| 1 | B - politique et regles | R5-R6 | Sami | - | Sami (capture T5) |
| 1 | B - decision et conformite | R7-R8 | Souheib | Souheib (GNATprove R7) | Souheib (12 paquets R8) |
| 2 | 1 - moniteur SPARK | M1-M3 | El Hadj | El Hadj (GNATprove, Windows) | El Hadj (essais Linux et Windows) |
| 2 | 2 - debit, preuve, version C | M4-M6 | Sami | Sami (contre-exemple M5) | Sami (comparaison C/Ada) |
| 2 | 3 - banc et portage | M7-M8 | El Hadj (harnais C/Python, corpus, scripts de portage) | Souheib (GNATprove Linux et Windows) | Souheib (harnais 161/161 PASS, Linux et Windows) |
| 2 | dossier | M9 | El Hadj (redaction) | - | toute l'equipe (relecture) |

Chaque membre a specifie, prouve ou diagnostique au moins une propriete :
El Hadj (contrats M1-M3, invariant de la file d'audit), Sami (contrat M4
`Rate_Exceeded`, contre-exemple M5), Souheib (postcondition de `Decide`, R7).

## 2. Echeancier reel

| Date | Evenement | Auteur |
|---|---|---|
| 17 nov. | Jalon J2 - lancement : perimetre (R1-R8, M1-M9), repartition initiale, echeancier selon le calendrier de l'enonce | equipe |
| 24 nov. | Seance 1 : enonce, verification des outils | equipe |
| 28 nov. | R1-R4 : scripts, captures, investigation SYN flood, regle Snort, rejeu T3 | El Hadj |
| 29-30 nov. | R5 politique numerotee, R6 regles Netfilter, capture T5 | Sami |
| 1er dec. | Demonstration phase 1; R7 fonction de decision prouvee; R8 conformite (12 paquets, 2 contre-exemples) | Souheib, equipe |
| 1er dec. | Etiquette `Phase-1` (pointe sur le commit e261feb) | equipe |
| 6 dec. | M1-M3 : moniteur SPARK, preuve 100 %, essais Linux et Windows; harnais, corpus et scripts de portage | El Hadj |
| 8 dec. | Demonstration phase 2 (enregistrement video demande par l'assistant) | equipe |
| 9 dec. | M4 limiteur, M5 contre-exemple, M6 comparaison C | Sami |
| 9 dec. | M7/M8 : preuve et harnais sous Linux et Windows (161/161 PASS), tableau comparatif | Souheib |
| 9 dec. | Dossier final et videos de demonstration | El Hadj, equipe |

## 3. Journal des decisions

| Date | Decision | Raison | Auteur |
|---|---|---|---|
| 28 nov. | Capturer sur la patte interne du routeur (`eth1`), pas `-i any` | `any` voit chaque paquet route deux fois et perd l'en-tete Ethernet | El Hadj |
| 28 nov. | Regle Snort par anomalie (seuil 20 SYN/s par destination, `by_dst`) | aucun contenu ne distingue un SYN malveillant; les sources sont usurpees | El Hadj |
| 28 nov. | Copie du Labsetup Firewall dans le depot | la VM n'avait pas `~/Labsetup`; reproductibilite depuis le depot | El Hadj |
| 29 nov. | Liste blanche + filtrage a etats | refus par defaut (P1) et retour de session (P3) | Sami |
| 1er dec. | `nf_conntrack_tcp_loose=0` dans `docker-compose.yml` | un ACK isole etait accepte (contre-exemple trouve R8) | Souheib |
| 1er dec. | Compter les paquets decodes plutot que la taille du pcap | l'en-tete pcap de 24 octets faussait le verdict R8 | Souheib |
| 6 dec. | Grammaire des requetes a separateur `.` | le jeu de caracteres du validateur (labo 3) n'a ni espace ni `=` | El Hadj |
| 6 dec. | File d'audit : ecraser la plus ancienne entree et compter la perte | refuser a file pleine bloquerait le moniteur (deni de service) | El Hadj |
| 6 dec. | `reinit` par requete n'efface pas le journal | un client ne doit pas effacer la trace de ses actions | El Hadj |
| 6 dec. | GNATprove sous Windows : PowerShell et `-j1`, gnatprove 14.1.1 | depuis Git Bash ou avec `-j0`, aucun prouveur n'est appele; gnatprove 16 ne trouve pas son runtime | El Hadj |
| 9 dec. | Limiteur : fenetre fixe de 1000 ms, 10 requetes par client | M4; temps fourni par l'appelant pour des essais deterministes | Sami |
| 9 dec. | Chaine Linux : GNAT 10.5 / gprbuild 2019 (apt), comme sur M1-M6 | garder des resultats comparables a ceux deja obtenus par l'equipe | Souheib |
| 9 dec. | Linux : Alire 1.2.2 + gnatprove 13.2.1 sur la VM | Alire 2.x exige glibc >= 2.34, la VM Ubuntu 20.04 a 2.31 | Souheib |
| 9 dec. | Windows : `--RTS` via `GNATPROVE_RTS` dans `build_prove_run.ps1` | gnatprove 16.2 ne trouvait pas `system.ads` (diagnostic par elimination : PATH, chemin perime, integrite du runtime); option sans effet sur Linux | Souheib |
| 9 dec. | Ecart du nombre de verifications Linux/Windows (5 vs 9, 124 vs 153) documente, pas masque | `compare.py` le signalait `ECART`; recherche de "not proved" dans les deux rapports : 100 % prouve des deux cotes, l'ecart vient de la version de GNATprove (13.2.1 vs 16.2.0) | Souheib |

## 4. Journal des essais

| Date | Essai | Resultat | Trace |
|---|---|---|---|
| 28 nov. | T1 trois captures filtrees | 0 paquet hors filtre dans chaque capture | `reseau/traces/R1_verification.txt` |
| 28 nov. | T2 investigation | H1 (SYN flood a sources usurpees) confirmee | `reseau/traces/R3_*.txt` |
| 28 nov. | T3 rejeu Snort | 1464 alertes (fautive), 0 (normale) | `reseau/traces/T3_snort.txt` |
| 1er dec. | T4/T7 conformite, 12 paquets | 11 conformes, 1 limite documentee (RELATED) | `reseau/traces/R8_conformite.txt` |
| 1er dec. | T5 session etablie | retour accepte | `reseau/traces/R8_established.txt`, `reseau/captures/R6_T5.pcap` |
| 6 dec. | T8 preuve M1-M3 (Windows) | 148/148, 0 non prouve | trace remplacee le 9 dec. par la preuve du moniteur complet |
| 6 dec. | essais M1-M3 (Linux, Windows) | 54 OK / 0 ECHEC | `moniteur/traces/P1_test_monitor.txt` |
| 9 dec. | T8 preuve moniteur complet (Windows) | 153/153, 0 non prouve | `moniteur/traces/P1_prove_windows.txt` |
| 9 dec. | M6 deux instances (Ada et C) et comparaison C/Ada | 8 OK (Ada), 4 PASS (C), comparaison identique | `moniteur/traces/P1_test_monitor_windows.txt`, `moniteur/traces/windows/m6_compare.txt` |
| 9 dec. | M5 contre-exemple | range check, `Requests = 10` | `moniteur/traces/windows/M5_counterexample_windows.txt` |
| 9 dec. | T9 harnais (Linux) | 161 PASS, 0 FAIL | `moniteur/traces/linux/harnais_resultat.txt` |
| 9 dec. | T9/T10 harnais et preuve (Windows) | 161 PASS, 0 FAIL; decision 9/9 et moniteur 153/153 prouves | `moniteur/traces/windows/`, `moniteur/notes/M8_tableau.md` |

## 5. Desaccord traite

Aucun desaccord n'est survenu pendant le projet. Le point le plus proche a ete
l'ecart `ECART` signale par le tableau de portage M8 : il aurait pu etre lu
comme une preuve incomplete; il a ete verifie et documente (section 3,
derniere ligne) plutot que debattu.

## 6. Contraintes reglementaires et deontologiques vs consignes internes

- Reglementaires et deontologiques : usage autorise des outils de capture et
  d'attaque seulement sur le banc isole (aucun trafic vers un reseau tiers);
  integrite academique (reglement A-4) et declaration de l'usage de l'IA
  generative; confidentialite du bilan individuel; entente d'usage autorise du
  cours; protection des donnees (aucune donnee personnelle capturee).
- Consignes internes du laboratoire : etiquette `phase1`, structure du depot,
  nommage de l'archive, langue du dossier, presence aux demonstrations,
  `SPARK_Mode`, absence de `pragma Suppress`, niveau de preuve 2, rotation
  des roles.

Les premieres engagent une responsabilite legale ou academique meme hors de
ce cours; les secondes sont propres a l'enonce du laboratoire.

## 7. Declaration d'usage d'outils d'IA generative

Outil : Claude (Anthropic), modele Claude Opus 5.5, utilise par les trois
membres (Claude Code et interface de clavardage).

Usage : explications de concepts (SPARK/GNATprove, chaine Alire sous Linux et
Windows), diagnostic de messages d'outils, aide a l'ecriture et au debogage
des scripts (captures, statistiques pcap, harnais, portage), aide a la
redaction des notes, de ce journal et du dossier a partir de nos traces,
montage des videos de demonstration.

Toutes les captures, sorties d'outils et mesures viennent d'executions reelles
sur notre banc ou nos machines. Tout le code, les contrats et le texte remis
ont ete revus par l'equipe, et chaque membre peut expliquer sa partie.
