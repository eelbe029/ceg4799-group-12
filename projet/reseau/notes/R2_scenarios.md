# R2 - Observation des scenarios du cours

Scenarios : ceux du plan de cours pour le laboratoire 4 (enonces SEED sur
Brightspace). Une capture `.pcap` par scenario dans `captures/R2_<scenario>.pcap`.

> A COMPLETER : verifier la liste exacte des scenarios dans le plan de cours.
> Lignes ci-dessous = modele de la synthese C07, a confirmer par vos observations.

| # | Scenario | Capture | Propriete supposee | Evenement observe | Contre-mesure |
|---|---|---|---|---|---|
| 1 | Reniflage (sniffing) | `R2_sniff.pcap` | Seul le destinataire lit le trafic qui lui est adresse | __ (ex. mots de passe telnet en clair lus par un tiers) | Chiffrement (SSH), segmentation, port mirroring controle |
| 2 | Usurpation ICMP (spoofing) | `R2_spoof.pcap` | L'adresse source IP identifie l'emetteur | __ (ex. echo reply forge, IP src falsifiee) | Filtrage d'entree (BCP 38 / uRPF) sur le routeur |
| 3 | Sniff-and-spoof | `R2_sniffspoof.pcap` | Une reponse recue prouve que la cible est joignable | __ | Authentification au niveau applicatif, detection |
| 4 | SYN flood (cf. R3) | `R3_anomalie.pcap` | Chaque SYN recu precede une connexion qui aboutit | 1502 SYN de 151 sources usurpees (pic 618/s), 5 ACK seulement; noyau « Possible SYN flooding » | SYN cookies (actifs, service maintenu), limite de debit, regle R4 |
| … | __ | __ | __ | __ | __ |
