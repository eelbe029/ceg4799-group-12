# R4 - Regle de detection (essai T3)

Regle : `detection/local.rules` (sid 1000401). Config : `detection/snort.conf`.
Rejeu : `scripts/r4_replay_snort.sh` -> `traces/T3_snort.txt`.

## Regle
```
alert tcp any any -> $HOME_NET 23 (msg:"R4 SYN flood vers telnet (seuil 20 SYN/s par destination)";
  flow:stateless; flags:S,12; detection_filter:track by_dst, count 20, seconds 1;
  classtype:attempted-dos; sid:1000401; rev:1;)
```
- En-tete : TCP, toute source, vers le reseau interne, port 23.
- `flags:S,12` : SYN seul (ignore les bits reserves 1 et 2 / ECN), donc pas les SYN-ACK.
- `detection_filter ... by_dst, count 20, seconds 1` : alerte a partir du 21e SYN
  vers la MEME destination dans la meme seconde.
- `flow:stateless` : un SYN arrive avant toute session, il ne faut pas exiger d'etat.

## Signature ou anomalie?
**Anomalie (seuil de debit).** Aucun contenu ne distingue un SYN malveillant d'un
SYN legitime; seul le volume est anormal. On compare a un profil « normal »
(capture temoin : __ SYN/s au maximum).

## Resultat (a remplir depuis `traces/T3_snort.txt`)
| Capture | Alertes sid 1000401 | Attendu |
|---|---|---|
| `R3_anomalie.pcap` | __ | >= 1 |
| `R3_normal.pcap` | __ | 0 |

## Faux positifs et faux negatifs
- **Faux positifs** : un serveur tres sollicite (pic legitime, plusieurs clients
  derriere un NAT), un balayage de ports autorise (audit) ou un client qui
  retransmet beaucoup sur un lien degrade. Attenuation : seuil calibre sur le
  trafic normal mesure, liste d'exceptions pour les scanners autorises.
- **Faux negatifs** : un flot lent (< 20 SYN/s) passe sous le seuil; un flot
  reparti sur plusieurs destinations echappe au suivi `by_dst`; un flot vers un
  autre port que 23 n'est pas couvert. Compromis : baisser le seuil augmente les
  faux positifs.
- Suivi `by_dst` plutot que `by_src` : les sources sont usurpees et changent a
  chaque paquet.

## Modification en direct probable
- Changer le seuil : `count 20` -> `count 50` et relancer le rejeu.
- Elargir a tous les ports : remplacer `23` par `any`.
- Incrementer `rev` a chaque modification.
