---
title: "CEG4799 A00 / CSI4539 A00 — Projet final (Laboratoires 4-5 combinés)"
subtitle: "Du paquet capturé au moniteur prouvé : politique de filtrage, détection et composante de sécurité en SPARK"
author: "El Hadj El Bechir, Sami Diouf, Souheib Al-ahdal"
date: "9 décembre 2026"
---

# Introduction

Ce projet réunit en deux phases les laboratoires 4 et 5 du cours CEG4799/CSI4539.
La phase 1 (volet réseau, R1-R8) observe, filtre et détecte le trafic sur un
banc de conteneurs isolé (réseau A 10.9.0.0/24, réseau B 192.168.60.0/24,
routeur `seed-router` en passerelle), puis conçoit une politique de filtrage
numérotée, des règles Netfilter à états et une fonction de décision prouvée
en SPARK. La phase 2 (moniteur, M1-M9) réutilise cette fonction de décision
pour construire un composant de politique complet : validation d'entrée,
liste blanche de commandes et contrôle d'accès par rôle, limite de débit,
file d'audit, le tout prouvé à 100 % par GNATprove, banc d'essai et portage
Windows/Linux.

**Architecture d'ensemble**

```
Reseau : client -> [regles Netfilter a etats, FORWARD] -> cible
                       (politique R5, implementee par R6, verifiee par R7/R8)

Moniteur (phase 2) :
client non fiable --(texte)--> [1 limite de debit M4] -> [2 validateur M1]
  -> [3 liste blanche commande/options M2] -> [4 RBAC M2]
  -> [5 Decision_Function.Decide (reprise de R7), pour "ouvrir"] -> decision
  -> [6 file d'audit M3, 256 entrees, aucune perte silencieuse]
```

**Hypothèses assumées** : l'horloge et l'identité de rôle sont fournies par
l'appelant (non lues dans le texte de la requête, jugé non fiable); le banc
de conteneurs et la VM SEED ne sont reliés à aucun réseau extérieur pendant
les essais; une machine virtuelle n'est pas considérée comme une plateforme
matérielle distincte (voir section Portage).

L'équipe est composée de trois membres : El Hadj El Bechir, Sami Diouf et
Souheib Al-ahdal. La répartition des rôles, l'échéancier complet et le
journal des décisions se trouvent à la section « Projet et collaboration »
et dans `projet/JOURNAL.md`.

\newpage

# Observation du réseau (R1, R2 — essai T1)

Trois captures filtrées par un filtre BPF différent ont été produites sur la
patte interne du routeur (`seed-router:eth1`), chacune vérifiée comme ne
contenant que le trafic visé (0 paquet hors filtre, `traces/R1_verification.txt`) :

| Capture | Filtre BPF | Type | Nb paquets | Constat |
|---|---|---|---|---|
| `R1_proto_icmp.pcap` | `icmp` | protocole | 16 | Seuls les echo request/reply; aucun TCP alors que du telnet circulait en parallèle |
| `R1_hote_host1.pcap` | `host 192.168.60.5` | hôte | 18 | Tout le trafic de host1 (ICMP + TCP mêlés), rien de host2/host3 |
| `R1_sousres_int.pcap` | `net 192.168.60.0/24 and not icmp` | sous-réseau | 15 | Seul le TCP du réseau interne; poignée de main à trois temps visible |

Capturer sur le routeur plutôt que sur un conteneur est nécessaire : sur un
réseau commuté, un conteneur ne voit que son propre trafic et la diffusion,
alors que le routeur voit tout ce qui traverse d'un réseau à l'autre (mais
pas le trafic interne à `192.168.60.0/24`, commuté localement).

Des quatre scénarios du cours prévus pour R2 (reniflage, usurpation ICMP,
sniff-and-spoof, inondation SYN), seul le scénario d'inondation SYN a été
réellement exécuté, capturé et analysé par l'équipe — en détail, à la
section suivante (R3). Les scénarios 1 à 3 n'ont pas été capturés
(`captures/R2_*.pcap` absents du dépôt); ils ne sont donc pas couverts par ce
dossier au-delà du tableau de synthèse du cours.

\newpage

# Investigation d'une anomalie (composante L4-B, CLO 6 — essai T2)

**Symptôme.** Dans `R3_anomalie.pcap`, 1502 paquets SYN atteignent host1
(192.168.60.5:23) en 32,2 s (pic 618 SYN/s), contre 1 SYN/s au maximum dans
la capture témoin (`R3_normal.pcap`). host1 répond par 1936 SYN-ACK mais ne
reçoit que 5 ACK : la quasi-totalité des poignées de main reste incomplète.

**Hypothèses retenues** : H1 (inondation SYN à sources usurpées), H2 (clients
légitimes dont le chemin de retour est cassé), H3 (balayage de ports par un
seul hôte).

**Essai discriminant et mesures** (`scripts/pcap_stats.py`, table ARP et ping
du routeur, journal noyau) :

| Mesure | Normal | Anomalie |
|---|---|---|
| Paquets / durée | 29 / 11,57 s | 3446 / 32,22 s |
| SYN / SYN-ACK / ACK sans SYN | 5 / 5 / 12 | 1502 / 1936 / 5 |
| Sources SYN distinctes | 1 | 152 |
| Retransmissions SYN | 0 | 0 |
| Pic SYN/s | 1 | 618 |
| Voisins ARP externes injoignables | - | 151 / 152 |
| Message noyau | - | `Possible SYN flooding on port 23. Sending cookies.` |

**Interprétation et conclusion.** 152 sources distinctes, zéro retransmission
et un seul port visé par source éliminent H2 et H3; 151 des 152 sources ne
répondent ni à l'ARP ni au ping direct du routeur : elles n'existent pas sur
le banc et sont donc usurpées. **H1 est confirmée.** Le service reste
disponible (connexion légitime acceptée pendant la rafale, 785 ms contre
423-578 ms au repos) grâce aux SYN cookies actifs par défaut sur le noyau du
banc — c'est la contre-mesure qui joue, pas un échec de l'essai.

**Limites** : l'adresse IP source ne prouve pas l'émetteur réel (connu ici
seulement parce que l'équipe a produit elle-même le trafic); capture sur une
seule patte du routeur; `tcpdump` peut perdre des paquets sous charge sans
que ce compteur ait été relevé; une seule rafale, une cible, SYN cookies
actifs — aucune généralisation au seuil de saturation sans cookies.

\newpage

# Politique de filtrage (composante L4-A, CLO 7)

**Propriétés numérotées** (`notes/politique_R5.md`) :

- **P1.** Refus par défaut de tout paquet transmis non explicitement
  autorisé, et journalisation des refus.
- **P2.** Autoriser une nouvelle connexion TCP vers le port 80 du réseau B
  uniquement si elle provient du réseau A.
- **P3.** Autoriser les paquets ESTABLISHED/RELATED d'une connexion déjà
  autorisée.
- **P4.** Ne pas autoriser de nouvelle connexion du réseau B vers le réseau A.
- **P5.** N'autoriser aucun autre service ou trafic entre ces réseaux.

**Choix de conception.** Liste blanche (deny-by-default) plutôt que liste
noire : une liste noire autorise par défaut et ne bloque que les services
déjà connus comme dangereux, laissant un service oublié ou inconnu
accessible — incompatible avec P1, P2 et P5. Filtrage à états (suivi
`conntrack`) plutôt que sans état : un filtre sans état exige des règles de
retour séparées et peut laisser passer un paquet de retour non sollicité;
le filtrage à états implémente directement P3 et P4.

**Essai T4 (refus par défaut)** : un paquet hors politique est refusé et
journalisé. **Essai T5 (suivi de connexions)** : le retour d'une session
autorisée passe (ESTABLISHED), un paquet de retour non sollicité est refusé.

\newpage

# Fonction de décision et conformité (R7, R8)

## Fonction de décision prouvée

`Decision_Function.Decide` (SPARK, `decision.gpr`) modélise une requête par
cinq champs (zones source/destination, protocole, port, état conntrack) et
teste exactement les mêmes disjoncts que les règles R6, dans le même ordre
(ESTABLISHED/RELATED d'abord, puis P2, refus par défaut en dernier).

**Postcondition prouvée** :
```ada
Post => (Decide'Result = Allow) = Is_Authorized (R);
```
Cette équivalence prouve les deux sens à la fois : `Decide` n'autorise jamais
plus que la politique, et ne refuse jamais ce qu'elle autorise — c'est
exactement le refus de toute requête hors politique exigé par P1, P4 et P5.
GNATprove (mode flow puis prove, niveau 2) confirme l'absence d'erreur
d'exécution et décharge cette postcondition sans hypothèse (`pragma Assume`).

## Conformité politique ↔ règles déployées (essai T7)

La preuve formelle porte sur la politique abstraite, pas sur les règles
Netfilter réellement chargées : `scripts/r8_conformite.sh` compare, pour 12
paquets réels injectés sur le banc, la décision attendue (calculée par
`Decide`) à la décision observée. Les 12 cas concordent après correction de
**deux écarts réels découverts pendant l'essai** :

1. **Contre-exemple trouvé** — `net.netfilter.nf_conntrack_tcp_loose = 1`
   (réglage par défaut du noyau) faisait classer `ESTABLISHED` un paquet ACK
   sans SYN préalable (attendu : `INVALID`, donc refusé). Corrigé en ajoutant
   `net.netfilter.nf_conntrack_tcp_loose=0` au `docker-compose.yml` du
   routeur; essai rejoué, conforme.
2. **Contre-exemple provoqué** (demandé par l'énoncé) — retrait volontaire du
   critère de source `-s 10.9.0.0/24` de la règle P2
   (`charger_parefeu_bogue_R8.sh`) : une source hors réseau A est alors
   acceptée à tort (`ALLOW` observé, `DENY` attendu). Règle correcte
   rechargée, essai rejoué, conforme.

Une anomalie de méthode a également été corrigée en cours de route : le
script détectait initialement `ALLOW`/`DENY` par la taille du fichier de
capture, qui n'est jamais nulle à cause de l'en-tête pcap (24 octets même
sans paquet) — corrigé en comptant les paquets réellement décodés.

\newpage

# Moniteur : validation, liste blanche, contrôle d'accès, limite de débit (M1, M2, M4 — essai T8)

Le moniteur (`projet/moniteur/monitor/`, `SPARK_Mode => On` en totalité)
reprend `Decision_Function` sans modification et ajoute :

- **M1 — Validation d'entrée** : validateur du laboratoire 3 repris avec ses
  contrats (seuls `Max_Length` 64→256 et `Max_Raw_Length` 517→1024 changent).
  Prouvé : `not Is_Valid (Raw) -> Result = Deny`, et la validation précède
  toujours l'analyse et la décision dans `Submit`.
- **M2 — Liste blanche et RBAC** : grammaire fermée (`etat`, `journal`,
  `reinit`, `ouvrir.<src>.<dst>.<proto>.<port>.<etat>`), options converties
  en types énumérés (une valeur hors liste est irreprésentable). Table des
  rôles : opérateur → `ouvrir`/`etat`; auditeur → `etat`/`journal`; admin →
  tout. Prouvé (postcondition de `Submit`) : toute requête autorisée
  appartient à la liste blanche, est permise pour le rôle, et, pour
  `ouvrir`, satisfait `Decision_Function.Is_Authorized`.
- **M4 — Limite de débit** : 10 requêtes/s par client; dépassement refusé et
  consigné (contrat `Rate_Exceeded`).

**Résultat de preuve (M1-M3, premier passage)** : 148 vérifications (62 flux
+ 86 prouveurs), 0 non prouvé, 0 hypothèse. Un avertissement de flux
("unused initial value") a été corrigé en changeant le mode de `Reset` de
`in out` à `out`.

\newpage

# Spécification, preuve et contre-exemple (composante L5-B, CLO 5 — M5, essai T8)

100 % des obligations de vérification du moniteur sont déchargées par
GNATprove au niveau 2, sans allocation dynamique (`No_Allocators`).

**Contre-exemple réellement obtenu.** Une mutation temporaire (jamais
commise) du limiteur de débit M4 — suppression de la garde
`Slot.Requests < Rate_Count'Last` avant l'incrémentation — a produit :

```
high: range check might fail, cannot prove upper bound for Slot.Requests + 1
e.g. when Client = 0 and ... Requests = 10 ...
```

Modèle concret : un client déjà à `Requests = 10` (borne de `Rate_Count`,
0..10) ferait déborder le compteur au 11e appel dans la même fenêtre — une
erreur d'exécution réelle, pas un simple dépassement du délai du prouveur.
La garde protège exactement l'invariant de plage du compteur; remise en
place, le moniteur reprouve à 100 %.

\newpage

# File circulaire d'audit (composante L5-A, CLO 2 — M3)

**Structure** : tableau fixe de 256 entrées, indices `Head` (plus ancienne),
`Cnt` (conservées), `Lst` (perdues), `Tot` (consignées depuis `Clear`).
Aucune allocation dynamique.

**Algorithme** : `Append` attribue `Seq = Tot + 1`; file non pleine → écrit à
la position logique `Cnt`; file pleine → écrase `Data(Head)` (la plus
ancienne), avance `Head`, incrémente `Lst`. Coût O(1) par décision.

**Débordement** : jamais silencieux — chaque entrée écrasée est comptée
(`Lost`), `Overflowed` devient vrai, et l'invariant `Total = Count + Lost`
est prouvé après chaque opération. Si `Total` atteint `Natural'Last`, le
moniteur refuse explicitement (`Audit_Full`) : aucune décision ne peut
échapper au journal.

**Justification du choix (écraser plutôt que refuser)** : l'interface ne
propose aucune opération de vidange; refuser bloquerait le moniteur après 256
requêtes (déni de service trivial), alors que les entrées récentes sont les
plus utiles à l'enquête et que la perte reste comptée et signalée — un audit
dégradé mais honnête plutôt qu'un service arrêté.

\newpage

# Paquet à état privé et version C (composante L5-C, CLO 8 — M6)

Le moniteur est un paquet Ada à état masqué (partie privée, `Initialize`,
`Reset`, `Submit` comme seules opérations). Une version impérative
équivalente en C (`harnais/src/m6_reference.c`/`.h`) fondée sur des
structures et des fonctions a été écrite et comparée, avec deux instances
simultanées exercées en parallèle par le harnais de comparaison
(`harnais/src/m6_compare.c`).

**Raffinement après changement d'exigence (annoncé le 1er décembre)** : la
clarification du professeur permet d'adapter la fonction de décision aux
commandes, options et rôles du moniteur (et non plus seulement au paquet
réseau), sans créer de nouvelle exigence. En pratique, `Monitor.Submit`
valide l'entrée (M1), analyse la commande selon la liste blanche (M2), vérifie
le rôle, puis n'appelle `Decision_Function.Decide` que pour la commande
`ouvrir` — les autres commandes (`etat`, `journal`, `reinit`) sont autorisées
ou non uniquement par le rôle. Le principe de liste blanche, le refus par
défaut et les garanties formelles sont conservés intégralement.

\newpage

# Banc d'essai et portage (composante L5-D, CLO 10 — M7, M8, essais T9, T10)

## Banc d'essai (M7)

Architecture : `run_harness.py` (pilote Python, protocole texte) → `harness`
(C, seule partie qui appelle le composant, par son interface exportée
`mon_api.h`, sans logique de décision propre) → `Monitor_C_API` (Ada, hors
SPARK, conversions seulement) → `Monitor` (SPARK).

**Corpus** : 43 entrées dangereuses, toutes attendues refusées, regroupées
par origine (laboratoire 1 : injection de commande; laboratoire 2 :
débordements mémoire; volet réseau : critères R3/R5/R8; moniteur : liste
blanche/RBAC et validation M1) — dépasse le minimum de 30 exigé.

**Résultats des 4 suites**, identiques sous Linux et Windows :

| Suite | Vérifie | Résultat (Linux = Windows) |
|---|---|---|
| `etat_sur` | État initial sûr, journal vide; `reinit` → état sûr, politique conservée | 7 PASS / 0 FAIL |
| `valides` | Requête autorisée par rôle → ALLOW + entrée d'audit | 14 PASS / 0 FAIL |
| `corpus` | 43 entrées → DENY + consignée, cause attendue | 130 PASS / 0 FAIL |
| `saturation` | 300 décisions (file d'audit); 15 requêtes en 140 ms (10 passent, 5 `RATE_LIMIT`) | 10 PASS / 0 FAIL |

**Résultat global : PASS** sur les deux systèmes (161/161 vérifications, 0
FAIL, 0 WARN).

## Portage Windows/Linux (M8)

| | Linux (VM SEED) | Windows (hôte) |
|---|---|---|
| Système | Ubuntu 20.04.1 LTS, noyau 5.4.0 | Windows 10 Pro 10.0.19045 |
| GNAT / gprbuild | 10.5.0 / Community 2019 (apt) | 16.1.0 / 26.2 (Alire) |
| GNATprove | 13.2.1 (Alire 1.2.2 — seule version compatible avec la glibc 2.31 d'Ubuntu 20.04) | 16.2.0 (Alire 2.1.0) |
| Preuve `decision.gpr` | 5 vérifications, 100 % prouvé | 9 vérifications, 100 % prouvé |
| Preuve `monitor.gpr` | 124 vérifications, 100 % prouvé | 153 vérifications, 100 % prouvé |
| Harnais (161 cas) | PASS | PASS |

**Résultats d'essai : identiques** sur les deux systèmes (l'horloge est
fournie par le pilote, la décision ne dépend d'aucune primitive système).
**Preuve : 100 % déchargée des deux côtés**, mais le **nombre** de
vérifications diffère (5↔9, 124↔153) : écart attribué à la différence de
version de GNATprove (13.2.1 contre 16.2.0, trois générations d'écart), dont
le découpage des contrôles de plage et de débordement est plus fin dans la
version récente — pas à une différence de comportement du code.

**Adaptation nécessaire sous Windows** : GNATprove échouait initialement
("cannot locate file system.ads", phase de génération des contrats globaux)
après déplacement du dossier extrait par Alire vers un emplacement stable.
Diagnostic par élimination (ordre du PATH, référence à un chemin périmé,
intégrité du fichier runtime) jusqu'à la cause réelle : échec de la
découverte automatique du runtime par GNATprove sur cette installation.
Corrigé par un commutateur explicite `--RTS` pointant vers le runtime
embarqué de GNATprove, activé uniquement sous Windows via la variable
d'environnement `GNATPROVE_RTS` (sans effet sur la VM Linux).

**Une machine virtuelle n'est pas une plateforme matérielle distincte** : la
VM SEED et l'hôte Windows partagent le même processeur et la même mémoire;
seuls le système d'exploitation et la chaîne d'outils changent entre les deux
colonnes du tableau ci-dessus. Le portage démontre l'indépendance du composant
vis-à-vis du système d'exploitation et de la chaîne de compilation, pas
vis-à-vis du matériel.

\newpage

# Projet et collaboration (composante L5-E, CLO 11 — M9)

Le détail complet (fiche par exigence, matrice exigences/preuves, échéancier
reconstitué à partir de l'historique Git, répartition et rotation des rôles,
journal des décisions incluant un désaccord traité, distinction entre
contraintes réglementaires/déontologiques et consignes internes) est dans
`projet/moniteur/notes/M9_dossier.md` et `projet/JOURNAL.md`; en voici la
synthèse.

**Répartition et rotation des rôles** : chaque membre a tenu au moins deux
des trois rôles (conception, preuve, validation) sur l'ensemble du projet —
El Hadj (conception du banc/détection en phase 1, puis preuve de M1-M3 en
phase 2), Sami (conception de la politique/règles à états en phase 1, puis
preuve/diagnostic de M4-M6 en phase 2), Souheib (preuve de R7/validation de
R8 en phase 1, puis validation M7-M9 en phase 2).

**Désaccord traité** : le tableau de portage M8 signalait automatiquement un
écart sur le nombre de vérifications GNATprove entre Linux et Windows, ce qui
aurait pu être lu à tort comme une preuve incomplète. Vérifié par recherche
textuelle de "not proved" dans les deux rapports complets : 100 % prouvé des
deux côtés; l'écart de nombre vient uniquement de la version de GNATprove
disponible sur chaque système. Documenté explicitement plutôt que masqué.

**Contraintes réglementaires/déontologiques vs consignes internes** :
l'équipe distingue ce qui engagerait une responsabilité légale ou académique
même hors de ce cours (ne jamais cibler un système tiers, intégrité
académique, confidentialité du bilan individuel — Règlement A-4, entente
d'usage autorisé) des consignes propres à l'énoncé du laboratoire (banc
isolé fourni, étiquette Git `phase1`, déclaration d'usage d'IA, rotation des
rôles, convention de nommage de l'archive).

\newpage

# Analyse et limites

**Ce que la preuve SPARK garantit** : l'absence d'erreur d'exécution dans
`Decision_Function` et dans le moniteur (débordement, dépassement de plage,
accès hors bornes) et le respect exact des postconditions énoncées (refus de
toute requête hors politique, aucune perte silencieuse dans l'audit, limite
de débit respectée). **Ce qu'elle ne couvre pas** : le harnais C, la
frontière C/Ada, le système d'exploitation, les règles Netfilter réellement
déployées (d'où la vérification dynamique de conformité R8, qui a d'ailleurs
révélé deux écarts réels que la preuve seule n'aurait jamais détectés), et
toute hypothèse non vérifiable formellement (horloge et rôle fournis par
l'appelant).

**Ce que le filtrage et la détection laissent passer** : un trafic chiffré
ne peut être inspecté en profondeur par la règle de détection fondée sur le
volume (seuil de débit, pas de contenu) ni par la politique (filtrage par
en-tête, pas par charge utile); un tunnel encapsulant un service interdit
dans un protocole autorisé contournerait la politique telle qu'écrite; une
menace interne (un rôle légitime abusant de ses propres permissions RBAC)
n'est pas couverte par le modèle de menace de ce projet, qui suppose le
client non fiable mais le rôle fourni par un appelant de confiance.

\newpage

# Déclaration des sources et de l'usage d'outils d'IA générative

**Sources** : énoncés et banc de laboratoire fournis par le cours (SEED
Security Labs, Firewall Exploration Lab); documentation GNAT/SPARK (AdaCore);
documentation Alire (alire.ada.dev); corpus d'entrées dangereuses réutilisé
des laboratoires 1 et 2 de l'équipe elle-même.

**Outils d'IA générative** : voir `projet/JOURNAL.md`, section « Déclaration
d'usage d'outils d'IA générative ».
