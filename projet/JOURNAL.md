# Journal d'equipe - CEG4799/CSI4539, projet final (laboratoires 4-5 combines)

## Equipe
- El Hadj El Bechir (eelbe029)
- Sami Diouf
- Souheib Al-ahdal

Le detail complet (fiches d'exigences, matrice exigences/preuves, echeancier
reconstitue a partir de l'historique Git, repartition et rotation des roles,
journal des decisions incluant un desaccord traite, et distinction entre
contraintes reglementaires/deontologiques et consignes internes) est dans
`moniteur/notes/M9_dossier.md`. Ce fichier en est le resume exige comme
livrable 6 (JOURNAL.md).

## Jalon J2 (17 novembre) - lancement
- Perimetre : volet reseau (R1-R8) + moniteur SPARK (M1-M9), deux phases.
- Repartition initiale : El Hadj - banc/captures/detection (R1-R4); Sami -
  politique et regles a etats (R5-R6); Souheib - fonction de decision et
  conformite (R7-R8), puis banc d'essai et portage (M7-M9) en phase 2.
- Echeancier d'equipe etabli selon le calendrier de l'enonce (seances du 24
  novembre, du 1er et du 8 decembre; gel de la phase 1 le 4 decembre 23:59).

## Rotation des roles
Les trois roles (conception, preuve, validation) ont ete repartis entre les
deux phases plutot qu'a l'interieur d'une seule seance : chaque membre a
tenu au moins deux roles differents sur l'ensemble du projet (voir tableau
detaille dans `moniteur/notes/M9_dossier.md`, section 4).

## Decisions et desaccord traite
1. Chaine de preuve Linux choisie pour correspondre a celle deja utilisee par
   l'equipe sur M1-M6 (GNAT 10.5 / gprbuild 2019 via apt, GNATprove via
   Alire), pour garder les resultats comparables.
2. Desaccord/point de friction traite : le tableau de portage M8 signalait
   automatiquement un ecart ("ECART") entre le nombre de verifications
   GNATprove sous Linux et sous Windows. Verification faite (recherche de
   "not proved" dans les deux rapports) : 100% prouve des deux cotes: l'ecart
   de nombre vient de la version de GNATprove (13.2.1 vs 16.2.0), pas d'une
   preuve incomplete. Documente dans `moniteur/notes/M8_portage.md`.
3. Panne d'environnement Windows pour M8 (GNATprove ne trouvait plus son
   propre runtime apres deplacement du dossier installe par Alire) :
   diagnostic par elimination, corrige par un commutateur `--RTS` explicite,
   rendu optionnel (`GNATPROVE_RTS`) pour ne pas affecter la VM Linux.

## Contraintes reglementaires/deontologiques vs consignes internes
Voir `moniteur/notes/M9_dossier.md`, section 6, pour le tableau complet et la
distinction retenue par l'equipe.

## Declaration d'usage d'outils d'IA generative
__ A completer par l'equipe avant la remise : l'enonce (section 4, "Outils
d'IA generative") exige de declarer ici l'outil, la version et l'usage reel
qui en a ete fait (ou la mention "aucun usage"), et chaque membre doit pouvoir
expliquer et justifier tout code, contrat ou texte remis. Cette ligne engage
l'integrite academique de l'equipe (reglement A-4) : elle doit etre remplie
honnetement par les membres eux-memes, pas copiee d'un autre laboratoire.
