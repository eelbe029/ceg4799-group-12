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
(capture temoin `R3_normal.pcap` : 1 SYN/s au maximum, voir `R3_investigation.md`).

## Resultat (`traces/T3_snort.txt`, Snort 2.9.7.0, 28 nov. 2026 16 h 27)
| Capture | Alertes sid 1000401 | Attendu | Verdict |
|---|---|---|---|
| `R3_anomalie.pcap` (1502 SYN, pic 618/s) | 1464 | >= 1 | OK |
| `R3_normal.pcap` (5 SYN, max 1/s) | 0 | 0 | OK |

- Premiere alerte a 16:15:39.022, environ 40 ms apres le debut de la capture
  (premier paquet a 16:15:38.982) : la rafale est detectee des le 21e SYN.
- 1464 alertes pour 1502 SYN : `detection_filter` alerte sur CHAQUE paquet au-dela
  du seuil. En exploitation, ce volume noierait l'analyste; on ajouterait un
  `event_filter` (ex. `type limit, track by_dst, count 1, seconds 60`) pour ne
  garder qu'une alerte par minute et par cible. Non applique ici pour garder la
  regle simple et le rejeu lisible.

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
