# M5 - Contre-exemple GNATprove obtenu pendant le projet

## 1. Mutation introduite (temporaire, jamais commitee)
Dans `monitor.adb` (limiteur de debit M4), on a supprime la garde qui protege l'incrementation :

    elsif Slot.Requests < Rate_Count'Last then
       Slot.Requests := Slot.Requests + 1;
    else
       Rate_Limited := True;
    end if;

remplacee par un `else` qui incremente sans condition. `Rate_Count` est le sous-type 0 .. 10.

## 2. Sortie de GNATprove (niveau 2, --counterexamples=on)
Trace complete : `projet/moniteur/traces/windows/M5_counterexample_windows.txt` (lignes 13 a 19).

    high: range check might fail, cannot prove upper bound for Slot.Requests + 1
    --> monitor.adb:65:44
    e.g. when Client = 0 and M = (Initialized => True,
      Rates => (0 => (Active => True, Window_Start => 1, Requests => 10), ...), ...)
    reason for check: result of addition must fit in the target type of the assignment

Modele concret : le client 0 est actif, dans la fenetre courante, avec deja `Requests = 10`.
`Requests + 1 = 11` sort de `Rate_Count` (0 .. 10) : debordement de plage, donc erreur d'execution.
GNATprove signale aussi que les prouveurs ont atteint la limite de temps, mais le modele
ci-dessus a bien ete produit : c'est un contre-exemple reel, pas un simple timeout.

## 3. Erreur revelee
La garde `Slot.Requests < Rate_Count'Last` n'est pas un detail : c'est elle qui garantit
l'invariant de plage du compteur. Sans elle, le 11e appel dans la meme fenetre deborde, et
le comportement fonctionnel (refus RATE_LIMIT) disparait aussi.

## 4. Correction
Retour au code correct (`git checkout -- monitor.adb`) : la garde et la branche
`Rate_Limited := True;` sont restaurees. Preuve relancee : `Success: all checks proved (153 checks)`,
et les essais (`test_monitor`, saturation du limiteur 10 PASS) passent.

## Remarque
Une premiere tentative avec le mutant `Rate_Limited := False;` n'a donne qu'un timeout, sans modele.
Elle n'est pas presentee comme un contre-exemple.
