# Demo phase 1 - partie A (T1 + T3), environ 3 minutes

Avant la seance : `cd ~/lab1/projet/reseau/Labsetup && dcup -d`, captures R1/R3
deja produites et poussees, deux terminaux ouverts dans `~/lab1/projet/reseau`.

## T1 - Capture filtree relue dans Wireshark (environ 1 min 30)
1. Terminal 1, trouver la patte interne du routeur puis capturer :
   ```bash
   docker exec seed-router ip -br addr        # reperer l'interface 192.168.60.11 (ex. eth1)
   docker exec seed-router timeout 15 tcpdump -n -i eth1 -w /tmp/demo.pcap icmp
   ```
2. Terminal 2, pendant les 15 s, trafic mixte :
   ```bash
   docker exec hostA-10.9.0.5 ping -c 3 192.168.60.5
   docker exec hostA-10.9.0.5 bash -c "timeout 2 bash -c '</dev/tcp/192.168.60.5/23'"
   ```
3. `docker cp seed-router:/tmp/demo.pcap . && wireshark demo.pcap &`
4. Dire : « seul l'ICMP est retenu alors que du telnet circulait; couche 3; je
   lis IP src/dst, TTL 63 (decremente par le routeur), ICMP type 8 puis 0,
   meme identifiant et numero de sequence. Filtre BPF = applique a la capture,
   different du filtre d'affichage Wireshark. »
5. Plan B si le direct echoue : `wireshark captures/R1_proto_icmp.pcap &`

Si la politique de B est deja chargee et bloque le ping, le montrer AVANT de
charger les regles, ou utiliser une capture d'un flux autorise.

## T3 - Regle de detection rejouee (environ 1 min 30)
1. `cat detection/local.rules` : en-tete, `flags:S`, `detection_filter by_dst 20/1 s`.
2. `./scripts/r4_replay_snort.sh`
3. Dire : « alerte sur la capture fautive, zero sur la normale; detection par
   anomalie (seuil de debit); faux positifs possibles : pic legitime, scanner
   autorise; suivi par destination parce que les sources sont usurpees. »

## Questions probables (a reviser)
- Filtre BPF de capture vs filtre d'affichage Wireshark?
- Pourquoi l'essai R3 est-il discriminant? (H1/H2/H3 predisent des sources,
  retransmissions et ports differents; les sources n'existent pas sur le banc)
- Que ne permet pas d'affirmer la capture? (source usurpee, pertes tcpdump,
  trafic interne commute non vu)
- Pourquoi la connexion legitime passe pendant la rafale? (SYN cookies)
- Modif en direct : changer le seuil (`count 20` -> `50`) ou le port, `rev:2`, rejouer.
- Partie de B (pourquoi ESTABLISHED,RELATED) et de C (que garantit la
  postcondition) : se les faire expliquer avant mardi.
