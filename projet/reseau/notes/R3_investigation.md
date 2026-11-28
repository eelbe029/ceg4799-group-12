# R3 - Investigation d'une anomalie (composante L4-B, CLO 6) - essai T2

Commandes : `scripts/r3_anomalie.sh` (captures + essai discriminant),
`python3 -I scripts/pcap_stats.py <pcap>` (mesures).
Captures (patte interne du routeur) : `captures/R3_anomalie.pcap`,
`captures/R3_normal.pcap` (temoin).
Traces : `traces/R3_essai_discriminant.txt`, `traces/R3_stats_*.txt`,
`traces/R3_normal_connexions.txt`.

> Tous les `__` se remplissent avec les valeurs des traces. Ne rien inventer.

## 1. Symptome observe
Dans `R3_anomalie.pcap`, en __ s, __ SYN arrivent vers host1 (192.168.60.5:23)
alors que le trafic temoin en compte __ au plus par seconde. host1 repond par
SYN-ACK, mais presque aucune poignee de main ne se termine (__ ACK).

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
| Paquets / duree | __ / __ s | __ / __ s | `R3_stats_*.txt` |
| SYN / SYN-ACK / ACK sans SYN / RST | __ / __ / __ / __ | __ / __ / __ / __ | idem |
| Sources SYN distinctes | __ | __ | idem |
| SYN uniques / retransmissions | __ / __ | __ / __ | idem |
| Ports de destination max par source | __ | __ | idem |
| Pic SYN/s | __ | __ | idem |
| Horodatage premier / dernier paquet | __ / __ | __ / __ | idem |
| Voisins ARP 10.9.0.x FAILED/INCOMPLETE vs REACHABLE | - | __ vs __ | `R3_essai_discriminant.txt` |
| Ping de 3 sources depuis le routeur | - | __ | idem |
| Message noyau « SYN flooding » | - | __ | idem |
| SYN_RECV sur host1 avant / pendant / apres | - | __ / __ / __ | idem |
| Connexion legitime pendant / apres (ms) | __ (temoin) | __ / __ | idem |
| tcp_syncookies, tcp_max_syn_backlog | | __, __ | idem |

## 5. Interpretation
__ (ex. : __ sources distinctes, 0 retransmission et un seul port vise ->
H2 et H3 incompatibles; __ voisins ARP en echec et aucune reponse au ping ->
les sources n'existent pas, donc usurpees; message noyau present -> la pile
de host1 a detecte la saturation de sa file de demi-connexions.)

## 6. Conclusion
H__ confirmee : __.
Si `tcp_syncookies = 1` (valeur par defaut, le docker-compose ne la change
pas) et que la connexion legitime reussit pendant la rafale : c'est la defense
qui joue (le noyau passe en SYN cookies, cf. message du noyau), pas un echec de
l'essai. Le noter comme resultat et comme contre-mesure dans R2.

## 7. Limites de l'observation (ce que la capture ne permet PAS d'affirmer)
- L'adresse source IP ne prouve pas l'emetteur : on ne peut pas remonter a
  l'attaquant reel a partir des sources usurpees (on le sait ici seulement
  parce qu'on a produit le trafic depuis hostA).
- Capture sur une seule patte du routeur : on ne voit ni le trafic interne a
  192.168.60.0/24 (commute, il ne passe pas par le routeur) ni l'etat de la
  pile de host1; `netstat` n'est qu'un echantillon ponctuel.
- `tcpdump` peut perdre des paquets sous charge (« packets dropped by
  kernel ») : relever ce compteur avant de conclure sur des totaux.
- Une seule rafale, une cible, un port : pas de generalisation au seuil de
  saturation ni a d'autres services.
- Banc virtuel (conteneurs sur une meme VM, noyau partage) : debits et
  delais ne representent pas un reseau reel.
