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
| 1 | `new_http_A_to_B` | ALLOW | ALLOW | OK |
| 2 | `established_A_to_B` | ALLOW | ALLOW | OK |
| 3 | `related_B_to_A_return` | ALLOW | voir section 3 (limite) | - |
| 4 | `new_http_B_to_A` | DENY | DENY | OK |
| 5 | `new_telnet_A_to_B` | DENY | DENY | OK |
| 6 | `new_udp_port80_A_to_B` | DENY | DENY | OK |
| 7 | `new_icmp_A_to_B` | DENY | DENY | OK |
| 8 | `established_reverse_dir` | ALLOW | ALLOW | OK |
| 9 | `invalid_http_A_to_B` | DENY | DENY (apres correction, section 4.1) | OK |
| 10 | `new_http_other_to_B` | DENY | DENY | OK |
| 11 | `new_http_wrong_port` | DENY | DENY | OK |
| 12 | `new_other_proto_port80` | DENY | DENY | OK |

Resultats obtenus par `./scripts/r8_conformite.sh` sur le banc SEED (traces
dans `traces/R8_conformite.txt`, `traces/R8_established.txt`); `OK` si
observe = attendu. Les 9 paquets a etat New/Invalid et les deux sens de la
session etablie (cas 2 et 8) concordent tous avec `Decide` une fois les deux
anomalies de la section 4 corrigees.

**Note sur le cas 10** : l'enonce suggere une source « hors des deux
reseaux » (modele `Zone_Other`); le harnais utilise en pratique
`192.168.60.99` (adresse non attribuee du sous-reseau B lui-meme) plutot
qu'une adresse reellement externe (ex. `172.16.0.1`). Raison : une adresse
reellement externe est refusee par la garde de securite de
`scripts/r8_packet.py` (meme garde que `r3_synflood.py` : source et
destination doivent appartenir au banc isole), car si le pare-feu l'acceptait
a tort, la reponse de l'hote destinataire tenterait de sortir du banc via la
route par defaut du routeur (risque deja documente dans `LISEZMOI.md`,
section Securite). `192.168.60.99` echoue au meme critere reel que testerait
une adresse externe (`-s 10.9.0.0/24` dans `scripts/charger_parefeu.sh`), et
toute reponse reste contenue dans le sous-reseau 192.168.60.0/24 directement
connu du routeur : la frontiere P2 testee est la meme, sans le risque.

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

## 4. Contre-exemples (trouve et provoque), correction, nouvel essai

Deux anomalies reelles sont apparues pendant l'execution de R8 - une
**trouvee** (non anticipee, dans le reglage du noyau du routeur) et une
**provoquee** (demandee par l'enonce, dans les regles elles-memes). Les deux
suivent le meme cycle : ecart observe -> cause isolee -> correction ->
nouvel essai conforme.

### 4.1 Contre-exemple trouve : `nf_conntrack_tcp_loose`

Premier essai du cas 9 (`invalid_http_A_to_B`, un `ACK` envoye sans `SYN`
prealable, cense etre classe `INVALID` par `conntrack` et donc refuse par
defaut) : **observe = ALLOW** au lieu de `DENY` attendu, alors que
`scripts/charger_parefeu.sh` (regle correcte) etait en place.

Cause isolee : `docker exec seed-router sysctl net.netfilter.nf_conntrack_tcp_loose`
retournait `1` (valeur par defaut de la plupart des distributions Linux). En
mode « loose », `conntrack` peut rattacher un segment TCP qui ne correspond a
aucune connexion suivie (ici l'`ACK` isole) a une connexion existante plutot
que de le classer `INVALID` - il est alors accepte par la regle P3
(`ESTABLISHED,RELATED`) au lieu de tomber au refus par defaut. Ce reglage,
et non une regle Netfilter mal ecrite, explique l'ecart.

Correction : `net.netfilter.nf_conntrack_tcp_loose=0` ajoute aux `sysctls:`
du service `Router` dans `Labsetup/docker-compose.yml` (a cote de
`net.ipv4.ip_forward=1`, deja present) - un reglage en direct
(`sysctl -w ...` dans le conteneur) echoue avec `Read-only file system`, le
sysctl doit donc etre declare a la creation du conteneur. Apres
`dcdown && dcbuild && dcup -d` puis rechargement de la politique, le cas 9
revient a `DENY`, conforme a l'attendu (voir tableau section 1). Cette seule
ligne ajoutee au `docker-compose.yml` du banc SEED est documentee ici
precisement parce qu'elle s'ecarte de la copie « non modifiee » annoncee
dans `LISEZMOI.md` - deviation volontaire et minimale, motivee par ce
contre-exemple.

### 4.2 Contre-exemple provoque : critere de source oublie

`scripts/charger_parefeu_bogue_R8.sh` retire le critere de source
`-s 10.9.0.0/24` de la regle P2 (exemple suggere par l'enonce : « un critere
de source oublie »). Charge sur le routeur (a la place de
`charger_parefeu.sh`, UNE SEULE FOIS, a des fins de demonstration), puis cas
10 et 4 rejoues :

| Cas | Attendu | Observe (regle buguee) | Verdict |
|---|---|---|---|
| `new_http_other_to_B` | DENY | ALLOW (1 paquet recu par `host1`) | ECART |
| `new_http_B_to_A` | DENY | DENY (0 paquet recu par `hostA`) | OK |

Le cas 10 bascule bien a `ALLOW` a tort (source `192.168.60.99`, hors
`10.9.0.0/24`, acceptee alors que ni P2 ni aucune autre propriete ne
l'autorise) : c'est le contre-exemple demande. Le cas 4 reste `DENY` malgre
le bogue, car la regle buguee filtre encore sur `-d 192.168.60.0/24`, et la
source reelle de `new_http_B_to_A` (`host1`, 192.168.60.0/24) n'est pas dans
ce sous-reseau de destination - confirme, aucun second bogue.

Correction : rechargement de `scripts/charger_parefeu.sh` (regle correcte,
critere de source retabli) et nouvel essai du cas 10 :

| Cas | Attendu | Observe (regle corrigee) | Verdict |
|---|---|---|---|
| `new_http_other_to_B` | DENY | DENY (0 paquet recu par `host1`, filtre `ip src 192.168.60.99 and ip dst 192.168.60.5`) | OK |

### 4.3 Anomalie de methode trouvee et corrigee : detection par taille de fichier

Un premier essai du cas 10 (regle correcte en place) avait signale a tort
`ECART` (`ALLOW` observe). Cause : `run_case` determinait `ALLOW`/`DENY` par
`test -s "$cap"` (le fichier de capture existe et n'est pas vide), or
`tcpdump -w` ecrit un en-tete pcap de 24 octets des le demarrage, meme
lorsque zero paquet n'est capture - le fichier n'est donc jamais vraiment
vide, et `test -s` renvoie toujours vrai. Corrige en comptant les paquets
reellement decodes (`tcpdump -r "$cap" | wc -l`) plutot que la taille du
fichier; rejoue de l'ensemble des 9 cas New/Invalid apres correction,
resultats tous conformes (tableau section 1).

## 5. Pieces jointes

`traces/R8_conformite.txt`, `traces/R8_established.txt`,
`traces/R7_gnatprove_flow.txt`, `traces/R7_gnatprove_prove.txt` (voir
`R7_fonction_decision.md`, section 3, pour les reproduire).
