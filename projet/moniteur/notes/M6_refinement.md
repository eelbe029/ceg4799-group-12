\# M6 — Raffinement de la politique



La clarification du professeur indique qu'en phase 2 la fonction de décision peut être adaptée aux commandes, aux options et aux rôles du moniteur. Le principe de liste blanche, le refus par défaut et les garanties formelles sont conservés. Cette clarification ne crée pas de nouvelle exigence.



En phase 1, `Decision\_Function.Decide` évalue une requête réseau (zones, protocole, port et état de connexion). En phase 2, `Monitor.Submit` valide d'abord l'entrée (M1), analyse la commande et ses options selon la liste blanche (M2), puis vérifie le rôle (RBAC). La fonction `Decide` est appelée pour la commande `ouvrir`; les autres commandes ne sont autorisées que si le rôle les permet.



Une entrée invalide, une commande hors liste blanche ou une action interdite au rôle est refusée. Les postconditions du moniteur vérifient ces propriétés. GNATprove niveau 2 a prouvé les 151 vérifications rapportées; le scénario de saturation M4 a passé 10 tests sur 10.



La comparaison avec une implémentation C indépendante et son essai avec deux instances restent à réaliser.

