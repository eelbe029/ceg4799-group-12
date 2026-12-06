# Demo phase 2 - partie 3 (banc d essai et portage) : scenarios 3, 5 et 6 via le harnais

Avant la seance : moniteur construit sur la VM ET sur Windows, `build_prove_run`
deja passe une fois sur chaque systeme (traces poussees), deux terminaux ouverts.

## Scenario 3 - Entrees dangereuses (environ 1 min 30)
```bash
cd ~/lab1/projet/moniteur/harnais && python3 -I run_harness.py --suite corpus
grep -E "L1-C1 |L2-01 |NET-N5 |M1-V3 |M2-W1 " ../traces/linux/corpus.txt
```
Dire : « 43 entrees des labos 1 et 2, du volet reseau et du moniteur; chacune
refusee ET consignee (le numero d'entree d'audit suit). Exemple : la charge de
517 octets du labo 2 est refusee par le validateur avant toute decision; le
contre-exemple de R8 (source oubliee) est refuse par Decide. »

A la main si l'assistant veut une entree precise (protocole du harnais) :
```bash
./bin/harness
INIT
SUBMIT 1 0 1000 3b726d202d7266202f      # « ;rm -rf / »
AUDIT
QUIT
```

## Scenario 5 - Robustesse et debordement (environ 2 min)
```bash
python3 -I run_harness.py --suite saturation
grep -E "^\[" ../traces/linux/saturation.txt
```
Dire : « 300 decisions pour 256 places : total = conservees + perdues, le
debordement est signale, l'ordre est preserve : aucune perte silencieuse.
15 requetes en 140 ms d'un meme client : 10 passent, les 5 suivantes sont
refusees RATE_LIMIT et consignees; un autre client et la fenetre suivante ne
sont pas penalises. Le temps est fourni par l'appelant, donc l'essai est
deterministe. »

## Scenario 6 - Portage (environ 2 min 30)
Linux (VM) :
```bash
cd ~/lab1 && projet/moniteur/portage/build_prove_run.sh
```
Windows (PowerShell, hote) :
```bash
powershell -ExecutionPolicy Bypass -File projet\moniteur\portage\build_prove_run.ps1
```
Puis : `python3 projet/moniteur/portage/compare.py` et montrer `notes/M8_tableau.md`.
Dire : « memes preuves (ligne Total de GNATprove), memes resultats d'essai sur
les deux systemes; seuls les temps et les messages different (chemins,
.exe). Une VM n'est pas une plateforme materielle distincte. »
Plan B si la preuve est trop longue en direct : montrer les traces deja
poussees (`traces/linux/monitor_prove.txt`, `traces/windows/monitor_prove.txt`).

## Questions probables
- Pourquoi le harnais est-il en C et pas en SPARK? (hors perimetre de la preuve,
  il ne fait qu'appeler l'interface; la preuve ne le couvre pas)
- Pourquoi fournir le temps de l'exterieur? (determinisme, pas d'effet de bord
  dans le coeur SPARK, rejeu identique sur deux systemes)
- Que garantit « aucune perte silencieuse »? (invariant total = conservees + perdues)
- Que ne prouve pas le portage? (independance materielle : meme PC sous la VM)
- Modif en direct : ajouter une entree au corpus (`build_corpus.py`), rejouer.
