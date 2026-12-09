# M5 - Hypotheses et restrictions

- `pragma Assume` : aucun dans les sources Ada/SPARK (monitor, decision, validateur). Aucune hypothese non prouvee.
- `pragma Suppress` : aucun dans les sources. (Les `pragma Suppress` visibles dans `obj/b__*.adb` sont generes automatiquement par le binder GNAT et ne font pas partie du code du projet.)
- `No_Allocators` : `pragma Restrictions (No_Allocators);` dans `projet/moniteur/monitor/gnat.adc`.
- GNATprove niveau 2 : `Success: all checks proved (153 checks)`, 0 non prouve.
- Hypotheses hors preuve : le temps `Now_Ms` est fourni par l'appelant et suppose monotone par le test, et la preuve ne couvre ni l'OS ni les bibliotheques externes (voir enonce, section 1).
