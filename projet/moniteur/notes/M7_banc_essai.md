# M7 - Banc d'essai et corpus (essai T9, scenarios 1, 2, 3 et 5)

## Architecture du banc
```
run_harness.py (Python)  --protocole texte stdin/stdout-->  bin/harness (C, harness.c)
                                                              | appels C (mon_api.h)
                                                              v
                                        Monitor_C_API (Ada, hors SPARK, conversions seulement)
                                                              v
                                        Monitor (SPARK) -> Input_Validator, Decision_Function
```
- Le harnais C est la seule partie qui appelle le composant, et seulement par
  son interface exportee (`mon_api.h`). Il ne contient aucune logique de decision.
- Le pilote Python fournit les requetes, l'horloge (`now_ms`) et le comportement
  attendu, compare et ecrit les traces. Il ne parle qu'au harnais C.
- Temps fourni par l'appelant : la saturation du limiteur est deterministe et
  rejouable a l'identique sous Linux et sous Windows (M8).

## Corpus (`corpus/corpus.jsonl`, genere par `corpus/build_corpus.py`)
43 entrees, toutes a refuser, chacune avec son origine et sa cause attendue :

| Origine | Nb | Exemples |
|---|---|---|
| Labo 1 (`lab1/corpus/corpus.txt`) | 9 | `;`, `&&`, `|`, `$()`, backticks, saut de ligne, PATH, IFS, LD_PRELOAD |
| Labo 2 (`lab2/corpus/*.bin`) | 8 | charges de debordement de 517 octets, ret2libc, bords 12/13 octets, vide |
| Volet reseau (R5, R3, R8) | 8 | B -> A nouveau (P4), telnet/UDP/ICMP (P5), critere de source oublie (contre-exemple R8), source usurpee (R3), etat INVALID |
| Moniteur, liste blanche et RBAC (M2) | 8 | operateur -> reinit, auditeur -> ouvrir, majuscules, champ en trop/manquant/vide |
| Moniteur, validation (M1) | 10 | 257 octets, 256 octets (bord exact), NUL, `%n`, `../`, homoglyphe UTF-8, CRLF, role usurpe |
| Corpus fourni avec l'enonce | 0 | __ deposer les fichiers dans `corpus/fourni/` et relancer `build_corpus.py` |

Cause attendue calculee selon INTERFACE.md (validateur -> liste blanche -> RBAC
-> Decide). Le harnais exige DENY + une entree d'audit pour chacune (FAIL sinon);
un ecart de cause seulement est signale WARN (l'ordre des controles est un choix
de conception du coeur).

## Suites et resultats

| Suite | Verifie | Linux | Windows |
|---|---|---|---|
| `etat_sur` | init : etat sur, journal vide; reinit -> etat sur, politique toujours chargee | 7 PASS / 0 FAIL / 0 WARN | 7 PASS / 0 FAIL / 0 WARN |
| `valides` | une requete autorisee par role, decision ALLOW + entree d'audit ALLOW/OK | 14 PASS / 0 FAIL / 0 WARN | 14 PASS / 0 FAIL / 0 WARN |
| `corpus` | 43 entrees : DENY + consignee, cause attendue | 130 PASS / 0 FAIL / 0 WARN | 130 PASS / 0 FAIL / 0 WARN |
| `saturation` | 300 decisions : total = conservees + perdues, debordement signale, ordre preserve; 15 req en 140 ms : 10 passent, 5 RATE_LIMIT consignees, autre client et fenetre suivante non penalises | 10 PASS / 0 FAIL / 0 WARN | 10 PASS / 0 FAIL / 0 WARN |

Resultat global des 4 suites : **PASS** sous Linux et sous Windows (161/161 verifications
individuelles, 0 FAIL, 0 WARN, sur les deux systemes - voir `traces/<os>/harnais_resultat.txt`).

Traces : `traces/linux/<suite>.txt`, `traces/windows/<suite>.txt` (chaque ligne
`>` = commande envoyee, `<` = reponse du composant, `[PASS]/[FAIL]/[WARN]` = verdict).

## Verification du pilote lui-meme
Avant l'arrivee du moniteur, le pilote a ete rejoue contre un modele de
reference jetable (non versionne) : 161 PASS sur ce modele, puis contre une
version volontairement fautive (sans limiteur, perte silencieuse dans la
file) : les 3 verifications concernees passent en FAIL et le code de sortie
vaut 1. Le banc detecte donc bien les deux defauts que M3 et M4 interdisent.
