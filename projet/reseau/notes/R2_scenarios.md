# R2 - Observation des scenarios du cours

Scenarios : ceux du plan de cours pour le laboratoire 4 (enonces SEED sur
Brightspace). Une capture `.pcap` par scenario dans `captures/R2_<scenario>.pcap`.

> A COMPLETER : verifier la liste exacte des scenarios dans le plan de cours.
> Lignes ci-dessous = modele de la synthese C07, a confirmer par vos observations.

| # | Scenario | Capture | Propriete supposee | Evenement observe | Contre-mesure |
|---|---|---|---|---|---|
| 4 | SYN flood (cf. R3) | `R3_anomalie.pcap` | Chaque SYN recu precede une connexion qui aboutit | 1502 SYN de 151 sources usurpees (pic 618/s), 5 ACK seulement; noyau « Possible SYN flooding » | SYN cookies (actifs, service maintenu), limite de debit, regle R4 |

Note : les scenarios 1 (reniflage), 2 (usurpation ICMP) et 3 (sniff-and-spoof)
prevus par l'enonce du laboratoire 4 n'ont pas ete executes/captures par
l'equipe (aucun fichier `R2_sniff.pcap`, `R2_spoof.pcap` ni
`R2_sniffspoof.pcap` dans le depot); seul le scenario 4 (inondation SYN) a ete
observe, capture et analyse en detail (voir `R3_investigation.md`, essai T2).
