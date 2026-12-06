# M8 - Portage Windows / Linux (composante L5-D, CLO 10) - essai T10

Tableau d'une page (genere) : `notes/M8_tableau.md` (`python3 portage/compare.py`).
Sorties brutes : `traces/linux/*.txt` et `traces/windows/*.txt`.

## Procedure
| Etape | Linux (VM SEED) | Windows (hote) |
|---|---|---|
| Chaine | GNAT FSF + gprbuild + GNATprove par Alire | idem, installeur Alire pour Windows |
| Tout faire | `projet/moniteur/portage/build_prove_run.sh` | `powershell -ExecutionPolicy Bypass -File projet\moniteur\portage\build_prove_run.ps1` |
| Construit | `decision.gpr`, `monitor.gpr`, `harnais.gpr` (C + Ada) | idem |
| Prouve | flow puis prove `--level=2` sur decision et monitor, temps mesure | idem |
| Execute | `run_harness.py`, 4 suites | idem |

## Installation de la chaine sous Windows (a faire avant le 8)
1. Installer Alire (installeur Windows, alire.ada.dev), ouvrir un terminal.
2. `alr toolchain --select` : choisir `gnat_native` et `gprbuild`.
3. `alr get gnatprove` puis ajouter son `bin` au PATH (ou `alr exec -- gnatprove`).
4. Verifier : `gnat --version`, `gprbuild --version`, `gnatprove --version`, `gcc --version`.
Noter ici les versions exactes : __

## Adaptations necessaires (a completer au fil des essais)
| Ecart | Linux | Windows | Adaptation |
|---|---|---|---|
| Nom de l'executable | `bin/harness` | `bin/harness.exe` | detecte par `run_harness.py` (`sys.platform`) |
| Interpreteur | `python3` | `python` | deux scripts de portage, un par systeme |
| Script de pilotage | bash | PowerShell 5.1 | logique identique, sorties au meme format (`resume.json`) |
| Fins de ligne | LF | CRLF possibles | `.gitattributes` force LF sur `.sh`, `.py`, `.c`, `.h`, `.ad[sb]`, `.gpr` |
| Temps | horloge du systeme | idem | non utilisee par le coeur : `now_ms` fourni par le pilote, resultats identiques par construction |
| __ | __ | __ | __ |

## Ecarts observes et explication
- Resultats d'essai : __ (attendu : identiques, puisque le temps est fourni par le pilote).
- Messages des outils : __ (chemins `\` vs `/`, noms d'executables, versions).
- Temps de preuve : __ (ecarts dus a la VM et au parallelisme `-j0`, pas au code).

## Limites
- Une machine virtuelle n'est pas une plateforme materielle distincte : la VM
  SEED partage le processeur et la memoire de l'hote. Le portage montre
  l'independance vis-a-vis du systeme d'exploitation et de la chaine d'outils,
  pas vis-a-vis du materiel (boutisme, taille des mots, autre architecture).
- Meme famille de compilateur (GNAT/GCC) des deux cotes : un autre compilateur
  Ada ou C pourrait reveler d'autres ecarts.
- La preuve porte sur le modele SPARK; elle ne couvre ni le harnais, ni la
  frontiere C, ni le systeme d'exploitation.
