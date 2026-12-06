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

## Resultats (traces dans ../traces/)
| Element | Windows (Alire : GNAT 14.2, gnatprove 14.1.1, gprbuild 26) | Linux (VM SEED : GNAT 10.5 apt) |
|---|---|---|
| Construction | OK (`P1_build_windows.txt`) | OK (`P1_build.txt`) |
| test_monitor | 54 OK / 0 ECHEC (`P1_test_monitor_windows.txt`) | 54 OK / 0 ECHEC (`P1_test_monitor.txt`) |
| gnatprove flow | 0 erreur, 0 avertissement (`P1_flow_windows.txt`) | non execute : Alire 2.x exige glibc >= 2.34, la VM (Ubuntu 20.04) a 2.31 |
| gnatprove prove --level=2 | Total 148 : 62 flow + 86 prouveurs (CVC5 96 %, Trivial 3 %, Alt-Ergo 1 %), 0 non prouve, 0 pragma Assume; 44 s avec -f (`P1_prove_windows.txt`) | idem (pas de gnatprove) |

### Messages d'outils reellement obtenus et corrections
1. **Flow** (`P1_flow_windows_v1_avertissement.txt`) : `monitor.ads:65:21: warning: unused initial value of "M"`.
   Cause : `Reset` etait `in out` mais n'a pas besoin de lire l'ancien etat. Correction : mode `out`
   (Reset remet l'etat sur depuis n'importe quel etat). Relance : 0 avertissement.
2. **Compilation GNAT 10.5 (VM)** : `prefix of attribute "Old" that is potentially unevaluated must denote an entity`
   (`'Old` sous `and then`/`if` dans les postconditions de `Append` et `Submit`). Correction :
   `pragma Unevaluated_Use_Of_Old (Allow)` dans `audit_log.ads` et `monitor.ads`; legitime car les prefixes
   (`Count`, `Lost`, `Total`, `Audit_Saturated`, `Audit_Total`) sont des fonctions sans precondition.
3. **Compilation** : `operator for type "Status_Type" ... is not directly visible`. Correction : `use type`.
4. Aucun contre-exemple de prouveur n'est apparu sur M1-M3 (100 % au premier passage valide). Le
   contre-exemple exige par M5 viendra de la partie 2 (M4/M5).

### Ecarts d'outillage (pour M8)
- Sous Windows, gnatprove lance depuis Git Bash (msys) ou avec `-j0` n'appelle aucun prouveur
  (rapport a 0-1 % sans message d'erreur) : utiliser PowerShell (`run_p1.ps1`) et `-j1`.
- gnatprove 16.2 (Alire) sous Windows : `cannot locate file system.ads`; gnatprove 14.1.1 fonctionne.
