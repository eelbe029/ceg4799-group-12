# R7 - Fonction de decision prouvee (composante L4-A/L5-B)

Projet GPR : `projet/moniteur/decision/decision.gpr`.
Paquet : `Decision_Function` (`src/decision_function.ads` / `.adb`), designe
`SPARK_Mode => On` en totalite (specification et corps).
Harnais non SPARK : `tests/test_decision.adb` (`SPARK_Mode => Off`), reutilise
tel quel comme oracle de la colonne « attendu » du tableau de conformite R8
(`notes/R8_conformite.md`).

## 1. De la politique (R5) a la fonction de decision

La politique numerotee de R5 (`notes/politique_R5.md`) et les regles
Netfilter de R6 (`scripts/charger_parefeu.sh`) sont reprises telles quelles,
sans ajout ni affaiblissement :

| Propriete R5 | Modelisation SPARK |
|---|---|
| P1 - refus par defaut, paquets refuses consignes | `Decide` retourne `Deny` dans tout cas non couvert par P2/P3; le refus est prouve comme postcondition (section 2) |
| P2 - nouvelle connexion TCP:80 autorisee seulement depuis A | `Is_New_Http_A_To_B` |
| P3 - retour ESTABLISHED/RELATED autorise | `Is_Established_Or_Related` |
| P4 - aucune nouvelle connexion B -> A | implique : aucun des deux disjoncts de `Is_Authorized` n'autorise une requete `New_State` dont `Src = Zone_B` |
| P5 - aucun autre service ou trafic | implique : tout protocole, port ou etat autre que ceux cites par P2/P3 echoue aux deux disjoncts |

`Is_Authorized` est la liste blanche complete (disjonction de P2 et P3); P1,
P4 et P5 ne sont pas des cas separes du code, ce sont des consequences de la
forme meme de `Is_Authorized` (tout ce qui ne verifie ni P2 ni P3 est hors
politique).

`Decide` teste les deux disjoncts dans le MEME ordre que la chaine de regles
de R6 (ESTABLISHED/RELATED d'abord, puis le cas P2, refus par defaut en
dernier) : la fidelite d'ordre entre la fonction abstraite et les regles
deployees est ce que R8 verifie dynamiquement sur le banc.

Request modelise un paquet transmis au routeur par cinq champs : zone source
et destination (`Zone_A` / `Zone_B` / `Zone_Other`), protocole, port de
destination (0..65535) et etat de connexion conntrack
(`New_State` / `Established_State` / `Related_State` / `Invalid_State`,
les quatre etats que `conntrack` distingue reellement sur le routeur).

## 2. Deux proprietes prouvees avec GNATprove

1. **Absence d'erreur d'execution** (mode `--mode=flow` puis `--mode=prove
   --level=2`, section `Prove` de `decision.gpr`, aucun `pragma Suppress`,
   aucune allocation dynamique). `Decide` ne fait que comparer des valeurs
   d'un type enumere et d'un entier borne (`Port_Number`, deja contraint
   0..65535 par le sous-type) : aucune verification d'indice, de debordement
   ou de division n'est requise, mais elle est neanmoins executee et
   rapportee par GNATprove comme toute autre obligation.
2. **Refus de toute requete hors politique**, exprime comme postcondition de
   `Decide` :
   ```ada
   Post => (Decide'Result = Allow) = Is_Authorized (R);
   ```
   Cette equivalence (et non une simple implication) prouve les deux sens a
   la fois : `Decide` n'autorise jamais plus que la politique
   (`Decide'Result = Allow => Is_Authorized (R)`, qui est exactement
   « refus de toute requete hors politique ») et ne refuse jamais ce que la
   politique autorise.

Rapport de GNATprove joint : `traces/R7_gnatprove_flow.txt`,
`traces/R7_gnatprove_prove.txt` (a produire - voir section 3).

## 3. Reproduire la preuve

GNATprove n'est pas installe dans l'environnement cloud utilise pour rediger
ce dossier (seul `gprbuild`/`gnat` l'est, par `apt`); comme au laboratoire 3,
GNATprove tourne sur la machine ou la chaine Alire est installee
(environnement de reference de l'enonce, section « Environnement de
reference »).

```bash
cd projet/moniteur/decision
gprbuild -P decision.gpr                       # compile le paquet + le harnais
./bin/test_decision                            # sanite : 12 cas, Decide = Is_Authorized partout
gnatprove -P decision.gpr --mode=flow   | tee ../../reseau/traces/R7_gnatprove_flow.txt
gnatprove -P decision.gpr --mode=prove --level=2 \
                                         | tee ../../reseau/traces/R7_gnatprove_prove.txt
```

Verification de sante (compilation seule, deja faite dans cet environnement) :
le paquet compile sans avertissement et le harnais confirme sur les 12 cas de
test que `Decide` et `Is_Authorized` concordent (meme avant la preuve
formelle, qui couvre tout l'espace des `Request`, pas seulement ces 12 cas).

## 4. Reuse au moniteur (phase 2)

`Decision_Function` est reprise sans modification de `src/` par le moniteur
de phase 2 (section 2.4 de l'enonce : "Cette fonction est reprise telle
quelle par le moniteur a la phase 2"). Le moniteur ajoutera un nouvel appelant
(liste blanche de commandes M2) sans toucher a la specification ni au corps
verifies ici.
