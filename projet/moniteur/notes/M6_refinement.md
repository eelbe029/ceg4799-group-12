\# M6 — Raffinement de la politique



La clarification du professeur indique qu'en phase 2 la fonction de décision peut être adaptée aux commandes, aux options et aux rôles du moniteur. Le principe de liste blanche, le refus par défaut et les garanties formelles sont conservés. Cette clarification ne crée pas de nouvelle exigence.



En phase 1, `Decision\_Function.Decide` évalue une requête réseau (zones, protocole, port et état de connexion). En phase 2, `Monitor.Submit` valide d'abord l'entrée (M1), analyse la commande et ses options selon la liste blanche (M2), puis vérifie le rôle (RBAC). La fonction `Decide` est appelée pour la commande `ouvrir`; les autres commandes ne sont autorisées que si le rôle les permet.



Une entrée invalide, une commande hors liste blanche ou une action interdite au rôle est refusée. Les postconditions du moniteur vérifient ces propriétés. GNATprove niveau 2 a prouvé les 151 vérifications rapportées; le scénario de saturation M4 a passé 10 tests sur 10.



Comparaison avec une implémentation C indépendante : `harnais/src/m6_reference.c` et `m6_compare.c` soumettent les mêmes requêtes au modèle C et au moniteur Ada; décisions, causes, compteurs et entrées d'audit identiques (`traces/windows/m6_compare.txt`).



Essai avec deux instances (9 décembre, Windows) :

- Ada (`monitor/tests/test_monitor.adb`, section « M6 : deux instances indépendantes ») : deux `Monitor_State` A et B. Le client 7 épuise son débit sur B (11e requête -> RATE_LIMIT) pendant que le journal de A reste inchangé; le même client au même instant est ALLOW sur A; `Reset (A)` vide A et B garde ses 12 entrées; le client 7 reste limité sur B. 8 vérifications OK (`traces/P1_test_monitor_windows.txt`).
- C (`harnais/src/m6_compare.c`, `two_instances`) : deux `M6_State` indépendants, mêmes vérifications (limiteur, journal, `m6_reset`), 4 PASS (`traces/windows/m6_compare.txt`).

Conclusion : aucun état partagé entre instances, ni en Ada (type limité privé, aucune variable globale : `Global => null`) ni dans le modèle C (état passé par pointeur). En C, l'isolement repose sur la discipline du programmeur; en Ada, il est imposé par le compilateur et vérifié par GNATprove.

