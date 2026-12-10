# M9 - Dossier et travail d'equipe (composante L5-E, CLO 11)

Ce document regroupe, pour la composante M9 : une fiche par exigence (R1-R8,
M1-M9), la matrice exigences/preuves, l'echeancier, la repartition et la
rotation des roles, le journal des decisions (incluant un desaccord traite) et
la distinction entre contraintes reglementaires/deontologiques et consignes
internes du laboratoire. Le journal d'equipe complet (roles, decisions,
declaration d'usage d'outils d'IA) est dans `projet/JOURNAL.md`.

## 1. Fiches d'exigences

Chaque fiche renvoie au fichier qui porte le detail complet (enonce integral,
contrat Ada/SPARK ou invariant, cas d'essai, trace brute). Les resultats de
preuve resumes ici sont ceux des traces versionnees dans le depot.

| Exigence | Enonce (resume) | Contrat / invariant | Cas d'essai | Resultat de preuve | Trace |
|---|---|---|---|---|---|
| R1 | Monter le banc, capturer avec 3 filtres BPF distincts, relire dans Wireshark | - (observation) | T1 | N/A (pas de preuve formelle; capture reproductible) | `reseau/notes/R1_captures.md`, `reseau/captures/*.pcap` |
| R2 | Observer des scenarios du cours; tableau propriete/evenement/contre-mesure | - | T1 | N/A | `reseau/notes/R2_scenarios.md` |
| R3 | Investiguer une anomalie : hypothese, essai discriminant, mesures, conclusion, limites | hypothese formulee avant l'essai | T2 | Hypothese confirmee/infirmee par mesure (voir note) | `reseau/notes/R3_investigation.md` |
| R4 | Regle de detection (Snort) rejouee sur capture fautive vs normale | alerte sur la capture fautive uniquement | T3 | Alerte declenchee sur la capture visee, aucune sur la capture normale | `reseau/notes/R4_detection.md` |
| R5 | Politique de filtrage numerotee (proprietes P1..Pn), refus par defaut | P1 : deny-by-default + journalisation | T4 | Paquet hors politique refuse et journalise | `reseau/notes/politique_R5.md` |
| R6 | Regles a etats (ESTABLISHED/RELATED) | P3 : retour d'une connexion autorisee accepte; paquet non sollicite refuse | T5 | Retour de session passe, paquet non sollicite refuse | `reseau/notes/politique_R5.md`, `reseau/scripts/charger_parefeu.sh` |
| R7 | Fonction de decision SPARK prouvee (absence d'erreur, refus par defaut) | postcondition `Decide` : resultat = Allow seulement si toutes les conditions de la politique sont satisfaites | T6 | GNATprove niveau 2 : 100% des obligations dechargees, 0 non prouve | `reseau/notes/R7_fonction_decision.md`, `reseau/traces/R7_gnatprove_flow.txt`, `R7_gnatprove_prove.txt` |
| R8 | Conformite politique/config, contre-exemple avant/apres correction | tableau de conformite complet | T7 | Ecart trouve (`nf_conntrack_tcp_loose`, critere de source oublie), corrige, re-verifie | `reseau/notes/R8_conformite.md`, `reseau/traces/` |
| M1 | Validation d'entree (reprise du labo 3) : jeu de caracteres et longueur controles | precondition/postcondition du validateur : requete invalide rejetee avant la decision | T8, T9 | Reutilise les preuves du labo 3; integre et reverifie dans `monitor.gpr` | `moniteur/notes/P1_M1_M3_moniteur.md`, `moniteur/traces/<os>/monitor_prove.txt` |
| M2 | Liste blanche de commandes/options + RBAC | postcondition : aucune requete hors liste blanche n'est autorisee | T8, T9 | Prouve (GNATprove niveau 2, voir M8) | `moniteur/notes/P1_M1_M3_moniteur.md` |
| M3 | File circulaire d'audit, capacite 256, aucune perte silencieuse | invariant : total = conservees + perdues; debordement signale | T9 | Prouve + verifie par le harnais (suite `saturation`) | `moniteur/notes/P1_M1_M3_moniteur.md`, `moniteur/traces/<os>/saturation.txt` |
| M4 | Limite de debit : 10 requetes/s/client | contrat `Rate_Exceeded` : au-dela de 10 req dans la fenetre, refus + consignation | T9 | Prouve (153 verifications, voir M6); verifie par le harnais (15 req en 140 ms : 10 passent, 5 RATE_LIMIT) | `moniteur/notes/M6_refinement.md`, `moniteur/traces/<os>/saturation.txt` |
| M5 | Specification et preuve (niveau 2, 100%, contre-exemple reel documente) | contrat complet du moniteur, `No_Allocators` | T8 | Contre-exemple obtenu (depassement de `Rate_Count` sans la garde), corrige, reprouve a 100% | `moniteur/notes/M5_contre_exemple.md`, `moniteur/notes/M5_hypotheses.md` |
| M6 | Paquet a etat prive vs version C, 2 instances, raffinement apres changement de politique | etat masque (partie privee), initialisation explicite | - (demonstration en seance) | Comparaison C/SPARK effectuee; raffinement documente | `moniteur/notes/M6_refinement.md`, `moniteur/harnais/src/m6_*` |
| M7 | Banc d'essai : >=30 entrees dangereuses rejouees, refusees et consignees; saturation | le harnais exige DENY + entree d'audit pour chaque entree du corpus (FAIL sinon) | T9 | 43 entrees rejouees, 161/161 verifications PASS (Linux et Windows) | `moniteur/notes/M7_banc_essai.md`, `moniteur/traces/<os>/corpus.txt`, `saturation.txt` |
| M8 | Portage Windows/Linux : memes resultats, tableau comparatif, ecarts documentes | - | T10 | Harnais identique (161/161) sur les deux systemes; preuve 100% sur les deux (nombre de VC different, explique par la version de GNATprove) | `moniteur/notes/M8_portage.md`, `moniteur/notes/M8_tableau.md` |
| M9 | Dossier et travail d'equipe | - | - | Present document + `projet/JOURNAL.md` | `moniteur/notes/M9_dossier.md`, `projet/JOURNAL.md` |

## 2. Matrice exigences / preuves / essais / composantes CLO

| Exigence | Essai(s) | Preuve principale | Composante CLO |
|---|---|---|---|
| R1 | T1 | Captures .pcap annotees | L4-B (CLO 6, observation) |
| R2 | T1 | Tableau propriete/evenement/contre-mesure | L4-B (CLO 6) |
| R3 | T2 | Note d'investigation, mesures | L4-B (CLO 6) |
| R4 | T3 | Sortie Snort | L4-B (CLO 6) |
| R5 | T4 | Politique numerotee + compteurs de regles | L4-A (CLO 7) |
| R6 | T5 | Capture + compteurs (etats) | L4-A (CLO 7) |
| R7 | T6 | Rapport GNATprove (flow + prove) | phase 1, fonction de decision |
| R8 | T7 | Tableau de conformite + contre-exemple | phase 1, conformite |
| M1, M2 | T8, T9 | Rapport GNATprove `monitor.gpr` | L5-B (CLO 5) |
| M3 | T9 | Rapport GNATprove + trace `saturation.txt` | L5-A (CLO 2) |
| M4 | T9 | Rapport GNATprove + trace `saturation.txt` | L5-B (CLO 5) |
| M5 | T8 | Contre-exemple + correction + reprevue | L5-B (CLO 5) |
| M6 | demonstration | Comparaison C/SPARK | L5-C (CLO 8) |
| M7 | T9 | `harnais_resultat.txt` (161/161) | L5-D (CLO 10) |
| M8 | T10 | `M8_tableau.md` | L5-D (CLO 10) |
| M9 | - | Present document | L5-E (CLO 11) |

## 3. Echeancier

Reconstitue a partir du calendrier de l'enonce et de l'historique Git reel de
l'equipe (`git log --all --date=short`).

| Date | Jalon / activite | Qui |
|---|---|---|
| 17 nov. | Jalon J2 : lancement, exigences, repartition initiale des roles, echeancier d'equipe | El Hadj, Souheib, Sami |
| 19 nov. | Revue de conception entre pairs (tutoriel) | equipe |
| 24 nov. | Phase 1, seance 1 : banc, captures (R1-R2), investigation (R3), detection (R4); jalon J3 (validateur du labo 3 integre) | El Hadj (banc/captures), Souheib/Sami (investigation) |
| 25 nov. - 1 dec. | Redaction de la politique (R5), debut des regles a etats (R6) et de la fonction de decision (R7); avancement de la file d'audit (M3) | Sami (R5/R6), Souheib (R7, M1-M3 en parallele) |
| 28 nov. | Commits R1-R4 (banc, captures, R4) | El Hadj |
| 29 nov. - 30 nov. | Commits R5 (politique de filtrage), R6 (regles a etats + capture T5) | Sami |
| 1 dec. | Phase 1, seance 2 : R6 finalise, R7 preuve, R8 conformite + contre-exemple, demonstration de la phase 1; annonce du changement d'exigence M6; jalon J4 | equipe complete (demonstration) |
| 1 dec. | Commits R7 (fonction de decision SPARK, prouvee) et R8 (tableau de conformite, 2 contre-exemples) | Souheib |
| 4 dec., 23:59 | Etiquette Git `phase1` posee (gel de la phase 1) | equipe |
| 6 dec. | P2 partie 1 : moniteur SPARK M1 (validation), M2 (liste blanche/RBAC), M3 (file d'audit); preuve 100% sous Windows et Linux | El Hadj |
| 9 dec. (avant la seance) | M4 (limiteur de debit), M5 (contre-exemple reel + correction), M6 (comparaison C/SPARK, raffinement) | Sami |
| 8 dec. | Phase 2, seance 3 : integration finale, demonstration des six scenarios obligatoires | equipe complete (demonstration) |
| 9 dec. (apres-midi/soir) | M7 (banc d'essai : installation GNATprove Linux, 161/161 PASS, preuve 100%), M8 (installation et portage Windows, correctif `--RTS`, tableau comparatif), M9 (present dossier) | Souheib |
| 9 dec., 23:59 | Remise de l'archive finale et des bilans individuels sur Brightspace | equipe complete |

## 4. Repartition et rotation des roles

Conformement a la consigne ("les roles de conception, de preuve et de
validation alternent a chaque seance; chaque membre doit avoir specifie,
prouve ou diagnostique au moins une propriete") :

| Membre | Phase 1 (volet reseau) | Phase 2 (moniteur) |
|---|---|---|
| El Hadj El Bechir | Conception/mise en place du banc, captures et regle de detection (R1, R4) | Specification et preuve : M1 (validation), M2 (liste blanche/RBAC), M3 (file d'audit) |
| Sami Diouf | Conception de la politique et des regles a etats (R5, R6) | Preuve et diagnostic : M4 (limiteur de debit), M5 (contre-exemple et correction), M6 (comparaison C/SPARK) |
| Souheib Al-ahdal | Preuve : fonction de decision R7 (SPARK), validation de conformite R8 (contre-exemples) | Validation : M7 (banc d'essai, installation de la chaine de preuve Linux), M8 (portage Windows, diagnostic et correction de l'environnement GNATprove), M9 (dossier) |

Chaque membre a donc occupe au moins deux des trois roles (conception, preuve,
validation) sur l'ensemble du projet, repartis entre les deux phases plutot
qu'a l'interieur d'une seule seance, en raison des contraintes d'horaire de
l'equipe (voir journal des decisions ci-dessous).

## 5. Journal des decisions

- **Repartition par composantes plutot que par seance stricte.** Plutot que de
  faire tourner les trois roles a l'interieur d'une meme seance de 3 heures,
  l'equipe a choisi de faire alterner les roles entre les composantes
  (R1/R4 vs R5/R6 vs R7/R8, puis M1-M3 vs M4-M6 vs M7-M9), ce qui est plus
  compatible avec des horaires de travail differents. Decision prise au jalon
  J2 (17 novembre) et reconduite au jalon J4 (1er decembre).
- **Choix de la chaine Linux (GNAT 10.5 / gprbuild 2019 via apt + Alire).**
  Pour M7/M8, la chaine Linux a ete choisie pour correspondre exactement a la
  version deja utilisee par El Hadj et Sami pendant P1/P2 (traces M1-M6), afin
  que les resultats de preuve du banc d'essai restent comparables a ceux deja
  commis par l'equipe, plutot que d'installer une version plus recente qui
  aurait change le nombre de verifications generees.
- **Desaccord traite : granularite des verifications GNATprove selon la
  version.** En comparant les traces Linux et Windows pour M8, le tableau
  genere automatiquement signalait un "ECART" sur le nombre de verifications
  prouvees (dossier `decision` : 5 sous Linux contre 9 sous Windows; `monitor`
  : 124 contre 153), ce qui aurait pu etre interprete a tort comme une preuve
  incomplete d'un cote ou de l'autre. Apres verification (recherche textuelle
  de "not proved" dans les deux rapports), il a ete etabli que les deux
  systemes atteignent 100% de verifications prouvees, et que l'ecart de
  nombre vient uniquement de la version de GNATprove disponible sur chaque
  systeme (13.2.1 sous Linux, contrainte par la glibc d'Ubuntu 20.04; 16.2.0
  sous Windows). La decision retenue a ete de documenter explicitement cet
  ecart et sa cause dans `M8_portage.md` plutot que de forcer artificiellement
  les deux systemes a la meme version de GNATprove, ce qui aurait demande de
  recompiler une chaine non supportee par apt sur la VM fournie par le cours.
- **Contrainte d'environnement Windows (M8).** L'execution de GNATprove sous
  Windows echouait initialement ("cannot locate file system.ads", phase de
  generation des contrats globaux) apres le deplacement du dossier extrait
  par Alire. Diagnostic par elimination (ordre du PATH, reference a un chemin
  perime, integrite du fichier runtime) jusqu'a la cause reelle : la
  decouverte automatique du runtime par GNATprove echoue sur cette
  installation; ajout d'un commutateur explicite `--RTS` pointant vers le
  runtime embarque de GNATprove, rendu optionnel via la variable
  d'environnement `GNATPROVE_RTS` pour ne pas affecter l'execution sous
  Linux (voir commit "M8: fix GNATprove Windows runtime").

## 6. Contraintes reglementaires/deontologiques vs consignes internes du laboratoire

| Type | Exemples dans ce projet | Source |
|---|---|---|
| **Reglementaire/deontologique** (s'applique au-dela du cours, engage la responsabilite professionnelle et legale) | Ne jamais diriger une manipulation reseau (capture, paquet construit, regle) contre un systeme tiers, y compris un systeme de l'Universite ou un service en ligne; integrite academique (citer toute source reutilisee, ne pas partager de code entre equipes); confidentialite du bilan individuel de chaque membre | Loi applicable (acces non autorise a un systeme informatique), Reglement A-4 (fraude scolaire) de l'Universite d'Ottawa, entente d'usage autorise signee au laboratoire 1 |
| **Consigne interne du laboratoire** (specifique a ce cours, sans portee legale propre) | Executer les essais uniquement sur le banc de conteneurs isole fourni; poser l'etiquette Git `phase1` au plus tard le 4 decembre; declarer l'usage d'outils d'IA generative dans le dossier; alterner les roles de conception/preuve/validation a chaque seance; remettre une archive nommee selon la convention `CEG4799_Projet_<NomA>_<NomB>.zip` | Enonce du projet (sections 2.1, 4, 7, 9) |

La distinction pratique retenue par l'equipe : une violation du premier type
(reglementaire/deontologique) resterait une faute meme en dehors de ce cours
et peut engager une responsabilite individuelle; une violation du second type
(consigne interne) est une question de conformite a l'enonce et affecte la
note, mais ne constitue pas en soi une inconduite academique ou legale.
