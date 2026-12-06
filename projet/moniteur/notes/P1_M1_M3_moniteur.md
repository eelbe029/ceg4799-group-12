# Phase 2, partie 1 - Validation (M1), liste blanche et RBAC (M2), file d'audit (M3)

Code : `monitor/src/` (SPARK_Mode => On). Essais : `monitor/tests/test_monitor.adb`.
Traces (VM) : `traces/P1_build.txt`, `traces/P1_flow.txt`, `traces/P1_prove.txt`,
`traces/P1_test_monitor.txt`.

| Paquet | Role | Exigence |
|---|---|---|
| `Input_Validator` | validateur du labo 3, contrats inchanges | M1 |
| `Request_Parser` | liste blanche des commandes et des options | M2 |
| `Monitor_Types` | types partages, table RBAC `Permitted` | M2 |
| `Audit_Log` | file circulaire de 256 entrees | M3 |
| `Monitor` | etat prive, `Initialize`, `Reset`, `Submit` | M1-M3 (M6 : forme) |
| `Decision_Function` | fonction de decision de R7, reprise telle quelle | M2 |

## M1 - Validation d'entree
- Validateur du labo 3 repris avec ses contrats; SEULS deux parametres changent :
  `Max_Length` 64 -> 256 (borne exigee par M1) et `Max_Raw_Length` 517 -> 1024
  (plus grande entree brute transmise par l'interface C). Corps identique.
- Ordre dans `Submit` : validation AVANT l'analyse et la decision. Prouve :
  `not Is_Valid (Raw) -> Result = Deny`.

## M2 - Liste blanche et controle d'acces par role
- Grammaire fermee (INTERFACE.md) : `etat`, `journal`, `reinit`,
  `ouvrir.<A|B>.<A|B>.<tcp|udp|icmp>.<port>.<new|est|rel>`. Les options sont
  converties en types enumeres : une valeur hors liste ne peut pas etre representee.
- Table des roles `Permitted` (fonction d'expression, visible par la preuve) :
  operateur = ouvrir, etat; auditeur = etat, journal; admin = tout.
- Le role est un parametre hors bande, jamais lu dans le texte (non fiable).
- Prouve (postcondition de `Submit`) : une requete autorisee a une commande de
  la liste blanche, permise pour le role, et, si c'est `ouvrir`, autorisee par
  `Decision_Function.Is_Authorized` (R7).

## M3 - File circulaire d'audit (composante L5-A)
**Structure.** Tableau fixe `Data (0 .. 255)` d'entrees, `Head` (position
physique de la plus ancienne), `Cnt` (conservees), `Lst` (perdues), `Tot`
(consignees depuis `Clear`). Aucune allocation (`No_Allocators`, `gnat.adc`).

**Algorithme.** `Append` attribue `Seq = Tot + 1`. File non pleine : ecriture a
la position logique `Cnt`, soit `Phys (Head, Cnt)`. File pleine : ecriture sur
`Data (Head)` (la plus ancienne), `Head` avance d'une case, `Lst + 1`.
`Phys (H, I) = H + I` replie sur 0 .. 255, ecrit sans `mod` (arithmetique
lineaire, plus facile a prouver). Cout O(1) par decision.

**Ordre des entrees.** Invariant `Valid` : l'entree logique `I` porte le numero
`Lost + I + 1`. Les entrees conservees sont donc les 256 plus recentes, dans
l'ordre d'arrivee, sans trou.

**Debordement.** Jamais silencieux : chaque entree ecrasee est comptee
(`Lost`), `Overflowed` passe a vrai, et l'invariant `Total = Count + Lost` est
prouve apres chaque operation. Si le compteur `Total` atteint `Natural'Last`
(2**31 - 1 decisions), le moniteur refuse explicitement (`Audit_Full`) : aucune
decision ne peut echapper au journal.

**Justification des choix.**
| Choix | Alternative | Raison |
|---|---|---|
| Ecraser la plus ancienne + compter la perte | Refuser toute requete quand la file est pleine | Pas d'operation de vidange dans l'interface : refuser bloquerait le moniteur apres 256 requetes (deni de service trivial). Les entrees recentes sont les plus utiles a l'enquete; la perte reste comptee et signalee. |
| Tableau fixe + indice de tete | Liste chainee, decalage du tableau | Pas d'allocation (M5), O(1) au lieu de O(n), bornes prouvables. |
| `Seq` attribue par la file | `Seq` fourni par l'appelant | L'ordre et l'absence de trou deviennent une propriete de la file, prouvee une fois. |
| `reinit` par requete n'efface pas le journal | Effacer le journal | Un client (meme admin) ne doit pas pouvoir effacer la trace de ses actions; seul l'appelant de confiance (`Reset`) le vide. |

**Prouve** (postconditions de `Append` et `Submit`) : `Total` augmente de 1 a
chaque decision; la derniere entree porte le client, le role, la decision, la
cause et l'horodatage de la decision; `Total = Count + Lost`; ordre preserve.

## Resultats (a remplir depuis les traces de la VM)
| Element | Resultat |
|---|---|
| gnatprove flow | __ |
| gnatprove prove --level=2 (ligne Total) | __ |
| test_monitor | __ OK / __ ECHEC |
| Contre-exemple obtenu pendant la preuve (pour M5) | __ (noter le message exact de GNATprove, la cause et la correction) |
