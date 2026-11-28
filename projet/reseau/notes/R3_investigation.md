# R3 - Investigation d'une anomalie (composante L4-B, CLO 6) - essai T2

Commandes : `scripts/r3_anomalie.sh` (captures + essai discriminant),
`python3 -I scripts/pcap_stats.py <pcap>` (mesures).
Captures (patte interne du routeur, seed-router:eth1) : `captures/R3_anomalie.pcap`,
`captures/R3_normal.pcap` (temoin).
Traces : `traces/R3_essai_discriminant.txt`, `traces/R3_stats_*.txt`,
`traces/R3_normal_connexions.txt`; capture d'ecran `Screenshots/R3_Anomalie.png`.
Execution du 28 novembre 2026, 16 h 15 (VM SEED, banc Labsetup Firewall).

## 1. Symptome observe
Dans `R3_anomalie.pcap`, 1502 SYN arrivent vers host1 (192.168.60.5:23) en
environ 32 s, avec un pic de 618 SYN/s, alors que le trafic temoin n'en compte
qu'un par seconde au plus. host1 repond par 1936 SYN-ACK, mais seulement 5 ACK
reviennent : presque aucune poignee de main ne se termine.

## 2. Hypotheses
| Id | Hypothese | Prediction si vraie |
|---|---|---|
| H1 | Inondation SYN a sources usurpees | Beaucoup de sources distinctes, sequences toutes differentes (0 retransmission), sources inexistantes sur le reseau, message noyau « Possible SYN flooding » |
| H2 | Clients legitimes dont le chemin de retour est casse | Peu de sources reelles (repondent a l'ARP/ping), memes (src, port, seq) retransmis a 1 s, 3 s, 7 s... |
| H3 | Balayage de ports par un seul hote | Une seule source, beaucoup de ports de destination, RST pour les ports fermes |

## 3. Essai discriminant
On mesure ce qui distingue les trois predictions :
- (a) sources distinctes, retransmissions et ports de destination par source (`pcap_stats.py`);
- (b) existence des sources : table ARP du routeur et ping depuis le routeur;
- (c) message « Possible SYN flooding » du noyau.

H2 predit des sources reelles et des retransmissions, H3 une source unique et
beaucoup de ports. Un resultat (a)+(b) suffit donc a en eliminer deux.

## 4. Mesures
| Mesure | Normal | Anomalie | Source |
|---|---|---|---|
| Paquets / duree | 29 / 11,574 s | 3446 / 32,215 s | `R3_stats_*.txt` |
| SYN / SYN-ACK / ACK sans SYN / RST | 5 / 5 / 12 / 2 | 1502 / 1936 / 5 / 1 | idem |
| Sources SYN distinctes | 1 | 152 | idem |
| SYN uniques / retransmissions | 5 / 0 | 1502 / 0 | idem |
| Ports de destination max par source | 1 | 1 | idem |
| Pic SYN/s | 1 | 618 | idem |
| Ratio SYN-ACK / SYN | 1,00 | 1,29 | idem |
| Horodatage premier / dernier paquet (epoch) | 1795900513,023932 / 1795900524,597873 | 1795900538,981900 / 1795900571,197163 | idem |
| Voisins ARP 10.9.0.x FAILED/INCOMPLETE vs REACHABLE/STALE | - | 151 vs 2 | `R3_essai_discriminant.txt` |
| Ping de 3 sources (10.9.0.100, .175, .250) depuis le routeur | - | aucune reponse (3/3) | idem |
| Message noyau | - | `TCP: request_sock_TCP: Possible SYN flooding on port 23. Sending cookies.` | idem |
| SYN_RECV sur host1 avant / pendant / apres | - | 0 / 128 / 54 | idem |
| Connexion legitime (ms) | 423 a 578 (5/5 OK) | pendant : 785 OK; apres : 710 OK | idem |
| tcp_syncookies, tcp_max_syn_backlog (host1) | | 1, 256 | idem |

Les 1502 SYN comprennent 1500 SYN forges et les 2 SYN des connexions legitimes
lancees pendant et apres la rafale; les 152 sources = 151 adresses usurpees + hostA.

## 5. Interpretation
- 152 sources distinctes, 1502 SYN tous uniques (0 retransmission) et un seul
  port vise par source : incompatible avec H2 (des clients reels
  retransmettraient le meme SYN) et avec H3 (une seule source, beaucoup de ports).
- 151 voisins ARP en echec cote externe et aucune reponse au ping des sources :
  ces adresses n'existent pas sur le banc, elles sont donc usurpees. Les 2
  voisins joignables sont des hotes reels du reseau 10.9.0.0/24 (dont hostA).
- Plus de SYN-ACK (1936) que de SYN (1502) : host1 retransmet ses SYN-ACK
  vers des sources qui ne repondent jamais (environ 434 retransmissions). C'est
  la signature des demi-connexions laissees ouvertes.
- SYN_RECV passe de 0 a 128 pendant la rafale, puis redescend a 54 : la file
  des demi-connexions de host1 se remplit puis se vide par expiration. Le
  noyau confirme la saturation (« Possible SYN flooding on port 23 »).

## 6. Conclusion
**H1 confirmee** : il s'agit d'une inondation SYN a sources usurpees visant
host1:23; H2 et H3 sont rejetees par les mesures (a) et (b).
Le service reste disponible : la connexion legitime aboutit pendant la rafale
(785 ms contre 423 a 578 ms au repos) parce que `tcp_syncookies = 1` (valeur
par defaut, le docker-compose ne la change pas). Le noyau passe en SYN cookies
des que la file deborde (« Sending cookies »). C'est la contre-mesure qui joue,
pas un echec de l'essai; le seul effet mesure est un leger allongement du
temps d'etablissement.

## 7. Limites de l'observation (ce que la capture ne permet PAS d'affirmer)
- L'adresse source IP ne prouve pas l'emetteur : on ne peut pas remonter a
  l'attaquant reel a partir des sources usurpees (on le sait ici seulement
  parce qu'on a produit le trafic depuis hostA).
- Capture sur une seule patte du routeur : on ne voit ni le trafic interne a
  192.168.60.0/24 (commute, il ne passe pas par le routeur) ni l'etat de la
  pile de host1; `netstat` n'est qu'un echantillon ponctuel (3 instants).
- `tcpdump` peut perdre des paquets sous charge (« packets dropped by
  kernel ») : ce compteur n'a pas ete releve, les totaux sont donc des minimums.
- Le message noyau vient du journal partage par tous les conteneurs de la VM :
  il nomme le port 23, mais pas le conteneur.
- Une seule rafale, une cible, un port, SYN cookies actifs : pas de
  generalisation au seuil de saturation sans cookies ni a d'autres services.
- Banc virtuel (conteneurs sur une meme VM, noyau partage) : debits et
  delais ne representent pas un reseau reel.
