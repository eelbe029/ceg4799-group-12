# R1 - Banc, capture et filtrage (essai T1)

Commande : `scripts/r1_captures.sh` (capture sur la patte interne du routeur,
trafic mixte genere pendant chaque capture). Traces : `traces/R1_*.txt` et
`traces/R1_verification.txt`. Captures d'ecran Wireshark annotees (exigees par
T1 pour le dossier du 9 dec., pas pour la demo) : `captures/img/R1_*.png`.

> A remplir APRES avoir lance le script : les chiffres viennent des traces,
> pas de ce gabarit. Les colonnes « attendu » servent de guide d'annotation.

| Capture | Filtre BPF | Type de filtre | Couche | Champs d'en-tete lus (attendu) | Ce que la capture montre (a constater) |
|---|---|---|---|---|---|
| `R1_proto_icmp.pcap` | `icmp` | protocole | 3 (IP/ICMP) | IP src/dst, TTL (decremente par le routeur), ICMP type 8/0, id, seq | Seuls les echo request/reply; aucun paquet TCP alors que du telnet circulait. Nb paquets : 16 |
| `R1_hote_host1.pcap` | `host 192.168.60.5` | hote | 3 | IP src ou dst = .60.5; proto (ICMP et TCP melanges) | Tout le trafic de host1, rien de host2. Nb paquets : 18 |
| `R1_sousres_int.pcap` | `net 192.168.60.0/24 and not icmp` | sous-reseau | 3-4 | IP src/dst dans .60.0/24; TCP sport/dport 23, drapeaux S, SA, A | Seul le TCP du reseau interne; poignee de main a trois temps visible. Nb paquets : 15 |

## Verification « seul le trafic vise »
Faite par le script (`traces/R1_verification.txt`) : nombre de paquets hors
filtre dans chaque capture, 0 attendu partout.

## Points a expliquer a l'assistant
- Filtre BPF applique dans le noyau a la capture (on ne stocke pas le reste) vs filtre
  d'affichage Wireshark (applique apres coup, syntaxe differente : `ip.addr==` vs `host`).
- Pourquoi capturer sur le routeur : sur un reseau commute un conteneur ne voit que son
  trafic et la diffusion; le routeur voit tout ce qui passe d'un reseau a l'autre
  (mais pas le trafic host1 <-> host2, commute dans 192.168.60.0/24).
- Pourquoi une seule patte et pas `-i any` : avec `any`, chaque paquet route est vu
  deux fois (entree sur eth0, sortie sur eth1), et le lien devient « Linux cooked »
  sans adresses MAC. Sur la patte interne on lit l'en-tete Ethernet complet.
- TTL : un ping de hostA vu sur la patte interne a un TTL de 63 (64 - 1 saut).
