# Interface du moniteur

Repartition de la phase 2 en trois parties :
- **Partie 1 (El Hadj)** : M1 validation, M2 liste blanche et RBAC, M3 file
  d'audit -> `monitor/` (implante selon ce document).
- **Partie 2** : M4 limite de debit, M5 campagne de preuve et contre-exemple,
  M6 comparaison avec une version C, raffinement apres le changement
  d'exigence du 1er decembre.
- **Partie 3** : M7 banc d'essai, M8 portage, M9 dossier. Le harnais
  (`harnais/`), le corpus (`corpus/`) et les scripts (`portage/`) sont deja
  ecrits contre cette interface.

Si l'interface change, changer `harnais/src/mon_api.h` et
`corpus/build_corpus.py` au meme endroit, puis relancer
`python3 corpus/build_corpus.py`.

## 1. Chaine de traitement d'une requete

```
client non fiable --(texte brut)--> [1 limite de debit M4] -> [2 validateur M1]
  -> [3 analyse + liste blanche commande/options M2] -> [4 RBAC M2]
  -> [5 Decision_Function.Decide (R7), pour « ouvrir »] -> decision
chaque issue, autorisation comme refus -> [file d'audit M3]
```
Toute requete invalide est refusee a l'etape 2, avant la decision (M1).
L'ordre 1-2 est un choix : limiter le debit d'abord evite qu'un client inonde
le validateur; a confirmer par C.

## 2. Format des requetes (compatible avec le validateur du labo 3)

Le validateur n'admet que `a-z A-Z 0-9 _ - .` : pas d'espace ni de `=`.
Les champs sont donc separes par `.`. Longueur bornee a **256 octets** (M1) :
le labo 3 fixe `Max_Length = 64`, a porter a 256 (seul changement du validateur,
a documenter dans le dossier).

| Commande | Syntaxe | Effet |
|---|---|---|
| `ouvrir` | `ouvrir.<src>.<dst>.<proto>.<port>.<etat>` | Construit un `Decision_Function.Request` et appelle `Decide` |
| `etat` | `etat` | Lecture de l'etat du moniteur (aucun effet) |
| `journal` | `journal` | Lecture du journal d'audit (aucun effet) |
| `reinit` | `reinit` | Autorisee pour admin et consignee; n'efface JAMAIS le journal d'audit (seul l'appelant de confiance peut le vider, par `mon_reset`) |

Options en liste blanche (toute autre valeur -> refus `NOT_WHITELISTED`) :
`src`, `dst` dans {`A`, `B`}; `proto` dans {`tcp`, `udp`, `icmp`};
`port` = 1 a 5 chiffres, valeur 0..65535; `etat` dans {`new`, `est`, `rel`}.
Commande ou option inconnue, champ manquant, champ en trop, champ vide : refus.

## 3. Roles (RBAC, M2)

| Role | Code C | `ouvrir` | `etat` | `journal` | `reinit` |
|---|---|---|---|---|---|
| operateur | 0 | oui | oui | non | non |
| auditeur | 1 | non | oui | oui | non |
| admin | 2 | oui | oui | oui | oui |

Le role n'est PAS lu dans la requete (non fiable) : il vient de la session,
passe hors bande par l'appelant.

## 4. Temps : fourni par l'appelant

`now_ms` (millisecondes, croissant) est un parametre de `mon_submit`. Le coeur
SPARK reste sans horloge (pas d'effet de bord a modeliser pour GNATprove) et la
saturation du limiteur est deterministe et rejouable. Limite : 10 requetes par
client par fenetre de 1000 ms; la 11e et les suivantes sont refusees
`RATE_LIMIT` et consignees.

## 5. Journal d'audit : invariant verifie par le harnais

Capacite fixe 256. Quelle que soit la politique de debordement choisie par B
(ecraser la plus ancienne ou refuser l'ecriture), le harnais verifie :
`total = conservees + perdues`, `conservees <= 256`, et `debordement = 1` des
que `total > 256`. Aucune perte silencieuse = toute entree non conservee est
comptee dans `perdues` et signalee.

## 6. Interface C (frontiere avec le harnais) - `harnais/src/mon_api.h`

Exportee depuis Ada par un paquet mince hors SPARK (`harnais/src/monitor_c_api.ads`,
gabarit fourni), `Convention => C`. Une seule instance exportee au harnais;
le test des deux instances simultanees (M6) se fait cote Ada et cote C par B.

| Fonction C | Role |
|---|---|
| `void mon_init(void)` | Initialisation explicite (M6) : politique chargee, journal vide |
| `void mon_reset(void)` | Retour a l'etat sur |
| `int mon_is_safe(void)` | 1 si etat sur (initialise, invariants tenus) |
| `int mon_submit(client, role, data, len, now_ms, &reason)` | Decision : 0 = ALLOW, 1 = DENY; `reason` : code de cause |
| `unsigned mon_audit_count/lost/total(void)`, `int mon_audit_overflowed(void)` | Etat du journal |
| `int mon_audit_get(i, &entry)` | i-eme entree conservee, 0 = plus ancienne |

Codes de cause : 0 OK, 1 INVALID_INPUT, 2 NOT_WHITELISTED, 3 ROLE_FORBIDDEN,
4 POLICY_DENY, 5 RATE_LIMIT, 6 AUDIT_FULL (si la politique de B refuse quand
la file est pleine).

## 7. Arborescence proposee

```
projet/moniteur/
  decision/            R7 (existant, inchange)
  monitor/monitor.gpr  coeur SPARK (partie 1 : M1-M3; partie 2 : M4-M6)
  harnais/             harnais C + Python (M7)
  corpus/              entrees dangereuses (M7)
  portage/             scripts Windows/Linux (M8)
  traces/              sorties du harnais et du portage
```
