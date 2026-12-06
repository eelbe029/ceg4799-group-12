# Demo phase 2 - partie 1 (M1-M3) : scenarios 1, 2, 3 et file d'audit du 5

Avant la seance : traces deja dans `traces/` (Windows : `run_p1.ps1 all`;
VM : `run_p1.sh test`). Essais sur la VM (ou Windows); preuve sous Windows.

## Scenarios 1, 2, 3 et saturation de la file (environ 4 min)
```bash
cd ~/lab1/projet/moniteur/monitor && gprbuild -q -P monitor.gpr && ./bin/test_monitor
```
Dire, en suivant la sortie :
1. **Etat sur** : « avant Initialize le moniteur n'est pas sur (pas
   d'initialisation implicite); apres Initialize : politique chargee, journal
   vide; Reset ramene a cet etat. »
2. **Requetes valides** : « une requete autorisee par role; chaque decision a
   son numero d'entree dans le journal. `reinit` par requete est consigne mais
   n'efface pas le journal. »
3. **Entrees dangereuses** : « refus par le validateur (M1) avant toute
   decision, puis liste blanche, role, politique R7; chaque refus est consigne. »
5. **File d'audit** : « 300 decisions, 256 places : conservees + perdues =
   total, debordement signale, entrees 45 a 300 dans l'ordre, sans trou. »

## Preuve de la partie 1 (si l'assistant la demande)
Sous Windows, dans PowerShell (environ 45 s) :
```powershell
cd $HOME\spark\outils; alr -n exec -- gnatprove -P C:\Users\dahda\Documents\Repos\ceg4799-group-12\projet\moniteur\monitor\monitor.gpr --mode=prove --level=2 --report=fail -j1 -f
```
Attendu : aucune ligne `medium`/`high`; `monitor/obj/gnatprove/gnatprove.out`
donne Total 148, 0 non prouve, 0 pragma Assume.
Montrer la postcondition de `Submit` dans `src/monitor.ads` (M1, M2, M3) et
l'invariant `Valid` de `src/audit_log.ads`.

## Questions probables
- Pourquoi ecraser la plus ancienne entree plutot que refuser? (pas de vidange,
  refuser = deni de service; la perte est comptee : Total = Count + Lost, prouve)
- Comment l'ordre est-il garanti? (invariant : entree logique I a Seq = Lost + I + 1)
- Pourquoi le role n'est-il pas dans la requete? (texte non fiable : role usurpe)
- Que garantit la postcondition de Submit, et que ne couvre-t-elle pas?
  (pipeline et journal; pas le systeme, ni le C, ni le temps reel)
- Modif en direct : ajouter une commande a la liste blanche, ou retirer
  `etat` a l'auditeur dans `Permitted`, puis relancer la preuve et les essais.
