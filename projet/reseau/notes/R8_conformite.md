# R8 - Conformite politique <-> regles

La preuve de R7 porte sur `Decision_Function.Decide`, c'est-a-dire sur la
politique abstraite, pas sur les regles Netfilter deployees par R6. Un bogue
dans `scripts/charger_parefeu.sh` (critere de source oublie, ordre de regle
errone, etc.) ne serait jamais detecte par GNATprove : il faut comparer, pour
des paquets reels injectes sur le banc, la decision ATTENDUE (celle que
`Decide` calcule pour la meme requete) a la decision OBSERVEE (ce que le
routeur fait vraiment).

Outil : `scripts/r8_conformite.sh` (orchestrateur, s'appuie sur `lib.sh` /
`bench.env` comme R1/R3) + `scripts/r8_packet.py` (emetteur d'un paquet,
sur le meme modele que `r3_synflood.py`). Oracle « attendu » :
`projet/moniteur/decision/tests/test_decision.adb`, qui appelle la fonction
prouvee en R7 sur les 12 memes requetes.

## 1. Tableau de conformite (12 paquets, >= 10 exiges)

Politique en place : `scripts/charger_parefeu.sh` (regles correctes de R6).
Commande : `./scripts/r8_conformite.sh` -> `traces/R8_conformite.txt`,
`traces/R8_established.txt`.

| # | Cas | Attendu (`Decide`) | Observe (banc) | Verdict |
|---|---|---|---|---|
| 1 | `new_http_A_to_B` | ALLOW | _a completer_ | _a completer_ |
| 2 | `established_A_to_B` | ALLOW | _a completer_ | _a completer_ |
| 3 | `related_B_to_A_return` | ALLOW | voir section 3 (limite) | - |
| 4 | `new_http_B_to_A` | DENY | _a completer_ | _a completer_ |
| 5 | `new_telnet_A_to_B` | DENY | _a completer_ | _a completer_ |
| 6 | `new_udp_port80_A_to_B` | DENY | _a completer_ | _a completer_ |
| 7 | `new_icmp_A_to_B` | DENY | _a completer_ | _a completer_ |
| 8 | `established_reverse_dir` | ALLOW | _a completer_ | _a completer_ |
| 9 | `invalid_http_A_to_B` | DENY | _a completer_ | _a completer_ |
| 10 | `new_http_other_to_B` | DENY | _a completer_ | _a completer_ |
| 11 | `new_http_wrong_port` | DENY | _a completer_ | _a completer_ |
| 12 | `new_other_proto_port80` | DENY | _a completer_ | _a completer_ |

(Remplir les colonnes « Observe » et « Verdict » a partir de
`traces/R8_conformite.txt` et `traces/R8_established.txt` une fois le script
execute sur la VM SEED; `OK` si observe = attendu, `ECART` sinon.)

## 2. Ordre des regles, etats de connexion, cas limites

- **Ordre des regles** : `Decide` teste ESTABLISHED/RELATED (P3) avant le cas
  P2, comme `charger_parefeu.sh`; les deux formulations sont equivalentes ici
  parce que P2 et P3 sont des conditions disjointes (P2 exige `New_State`,
  P3 l'exclut), mais l'ordre devient significatif des qu'une regle future
  chevaucherait une regle existante - raison pour laquelle le harnais fixe
  et documente cet ordre plutot que de le laisser implicite.
- **Etats de connexion** : les cas 1-9 couvrent les quatre etats conntrack
  distingues par le modele (`New_State`, `Established_State`,
  `Related_State`, `Invalid_State`); le cas 9 (`ACK` sans `SYN` prealable)
  verifie que `INVALID` ne beneficie d'aucun passe-droit implicite - il
  n'est ni `New_State` (donc n'atteint pas P2) ni `Established/Related_State`
  (donc n'atteint pas P3), et tombe au refus par defaut comme tout etat non
  cite par la politique.
- **Cas limites** : le cas 11 (`dport = 8080`, tout le reste identique au cas
  1) isole la frontiere exacte de P2 sur le port; le cas 12 (protocole hors
  `{tcp, udp, icmp}`) isole la frontiere sur le protocole; le cas 10
  (source hors des deux reseaux du banc) isole la frontiere sur la zone
  source. Chacun ne differe du cas 1 (autorise) que par UN seul champ, pour
  que tout ecart soit imputable sans ambiguite a ce champ.

## 3. Limite de l'observation : `related_B_to_A_return`

Le banc SEED minimal ne charge aucun module d'assistance conntrack
(`nf_conntrack_ftp`, `nf_conntrack_sip`, etc.) qui genererait un paquet
reellement classe `RELATED` par le noyau. Produire un paquet `RELATED`
observable demanderait un tel module ou un protocole applicatif que la
politique n'autorise pas a traverser le routeur en premier lieu (une erreur
ICMP liee a un flux non autorise ne traverserait pas davantage le pare-feu).
Le cas 3 n'est donc verifie qu'au niveau de la preuve (R7) et de la lecture
directe de la regle R6 (`--ctstate ESTABLISHED,RELATED`, qui ne distingue
pas les deux etats) : aucun ecart specifique a `RELATED` n'est attendu
puisque la regle deployee et `Is_Established_Or_Related` traitent les deux
etats de maniere strictement identique.

## 4. Contre-exemple (trouve ou provoque), correction, nouvel essai

Contre-exemple **provoque** : `scripts/charger_parefeu_bogue_R8.sh` retire le
critere de source `-s 10.9.0.0/24` de la regle P2 (exemple suggere par
l'enonce : « un critere de source oublie »). Charger cette variante sur le
routeur (a la place de `charger_parefeu.sh`, UNE SEULE FOIS, a des fins de
demonstration) et rejouer les cas 10 et 4 :

| Cas | Attendu | Observe (regle buguee) | Verdict |
|---|---|---|---|
| `new_http_other_to_B` | DENY | _a completer (ALLOW attendu a tort)_ | ECART |
| `new_http_B_to_A` | DENY | _a completer_ | _a completer_ |

Le cas 10 doit basculer a `ALLOW` a tort (source hors des deux reseaux,
acceptee alors que ni P2 ni aucune autre propriete ne l'autorise) : c'est le
contre-exemple. Le cas 4 reste `DENY` malgre le bogue, car la regle buguee
filtre encore sur `-d 192.168.60.0/24`, et `IP_A` (source de `new_http_B_to_A`
observee depuis B) n'est pas dans ce sous-reseau de destination - a verifier
et noter explicitement, car un ecart inattendu ici indiquerait un second
bogue.

Correction : recharger `scripts/charger_parefeu.sh` (regle correcte,
critere de source retabli) et rejouer le cas 10 une derniere fois; il doit
revenir a `DENY`, conforme a l'attendu.

| Cas | Attendu | Observe (regle corrigee) | Verdict |
|---|---|---|---|
| `new_http_other_to_B` | DENY | _a completer (DENY attendu)_ | OK |

## 5. Pieces jointes

`traces/R8_conformite.txt`, `traces/R8_established.txt`,
`traces/R7_gnatprove_flow.txt`, `traces/R7_gnatprove_prove.txt` (voir
`R7_fonction_decision.md`, section 3, pour les reproduire).
