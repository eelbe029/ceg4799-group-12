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
Noter ici les versions exactes (`traces/<os>/versions.txt`) :

| | Linux (VM SEED) | Windows (hote) |
|---|---|---|
| Systeme | Ubuntu 20.04.1 LTS, noyau 5.4.0-54-generic, x86_64 | Microsoft Windows 10 Pro 10.0.19045.0 |
| GNAT | 10.5.0 (paquet apt, choisi via `alr toolchain --select` pour correspondre a la chaine deja utilisee par l'equipe sur M1-M6) | 16.1.0 (`gnat_native`, par defaut Alire) |
| gprbuild | Community 2019 (20190517), x86_64-pc-linux-gnu (paquet apt) | 26.2 (2026-11-25), x86_64-w64-mingw32 (par defaut Alire) |
| GNATprove | 13.2.1 (`0.0w` / Why3 1.5.0+git), recupere par `alr get gnatprove` (Alire 1.2.2, seule version compatible avec la glibc 2.31 d'Ubuntu 20.04) | 16.2.0 (FSF, Why3 1.8.2+git), recupere par `alr get gnatprove` (Alire 2.1.0) |
| gcc (frontal C) | 9.4.0 (Ubuntu) | 16.1.0 (GNAT-FSF-builds, fourni par GNATprove) |
| Python | 3.8.5 | 3.12.10 |

Remarque sur Alire : la version 2.x d'Alire exige glibc >= 2.34, absente sur
Ubuntu 20.04 (glibc 2.31). La VM Linux utilise donc Alire 1.2.2, ce qui
entraine une version de GNATprove plus ancienne (13.2.1) que sous Windows
(16.2.0) - voir l'ecart de nombre de VC ci-dessous, qui en decoule directement.

## Adaptations necessaires (a completer au fil des essais)
| Ecart | Linux | Windows | Adaptation |
|---|---|---|---|
| Nom de l'executable | `bin/harness` | `bin/harness.exe` | detecte par `run_harness.py` (`sys.platform`) |
| Interpreteur | `python3` | `python` | deux scripts de portage, un par systeme |
| Script de pilotage | bash | PowerShell 5.1 | logique identique, sorties au meme format (`resume.json`) |
| Fins de ligne | LF | CRLF possibles | `.gitattributes` force LF sur `.sh`, `.py`, `.c`, `.h`, `.ad[sb]`, `.gpr` |
| Temps | horloge du systeme | idem | non utilisee par le coeur : `now_ms` fourni par le pilote, resultats identiques par construction |
| Decouverte du runtime SPARK | automatique (gnatprove 13.2.1 + gnat-10 systeme) | automatique en echec (`cannot locate file system.ads` en phase 2, "generation of Global contracts") | ajout d'un commutateur `--RTS=<chemin runtime embarque de gnatprove>`, active via la variable d'environnement `GNATPROVE_RTS` dans `build_prove_run.ps1` (non necessaire sous Linux) |
| Nombre de VC generees | 5 (decision), 124 (monitor) | 9 (decision), 153 (monitor) | ecart attribue a la difference de version de GNATprove (13.2.1 vs 16.2.0), voir ci-dessous |

## Ecarts observes et explication
- Resultats d'essai (harnais) : **identiques** sur les deux systemes - 161/161
  verifications passent (7 `etat_sur`, 14 `valides`, 130 `corpus`, 10
  `saturation`), 0 FAIL, 0 WARN, `RESULTAT GLOBAL : PASS` des deux cotes. C'est
  le resultat attendu puisque l'horloge (`now_ms`) est fournie par le pilote et
  que la logique de decision ne depend d'aucune primitive specifique au
  systeme.
- Preuve GNATprove : **100% des verifications prouvees sur les deux systemes**
  (0 "not proved", confirme par recherche textuelle dans
  `traces/<os>/{decision,monitor}_prove.txt`), mais le **nombre total** de
  verifications differe (decision : 5 sous Linux contre 9 sous Windows;
  monitor : 124 contre 153). Cet ecart vient de la version de GNATprove
  utilisee et non du code : Linux execute GNATprove 13.2.1 (impose par la
  contrainte glibc d'Ubuntu 20.04, voir plus haut), Windows execute GNATprove
  16.2.0, une chaine bien plus recente dont le decoupage des verifications de
  flux et de preuve (controles de plage et de debordement notamment) est plus
  fin. Un decoupage plus fin signifie plus de VC individuelles pour le meme
  programme, sans que cela indique une difference de comportement ou de
  risque : les deux versions concluent a l'absence d'erreur a l'execution.
- Messages des outils : identiques dans leur contenu logique (memes noms de
  sous-programmes, memes messages `info:`/`Success:`); differences purement
  cosmetiques attendues entre systemes : separateurs de chemin (`\` sous
  Windows contre `/` sous Linux), suffixe `.exe` des executables, bandeau de
  version des outils (voir tableau ci-dessus).
- Temps de preuve : le temps de `prove` sur `monitor.gpr` est plus eleve sous
  Linux (92.24 s) que sous Windows (38.07 s), et l'inverse pour `decision.gpr`
  (2.15 s contre 3.71 s). Ces ecarts sont attribues a la charge et au nombre de
  coeurs disponibles sur chaque machine au moment de l'essai (`-j0` = autant de
  taches paralleles que de coeurs detectes) ainsi qu'a la version des solveurs
  SMT embarques par chaque version de GNATprove, pas a une difference dans le
  code source analyse.

## Limites
- Une machine virtuelle n'est pas une plateforme materielle distincte : la VM
  SEED partage le processeur et la memoire de l'hote. Le portage montre
  l'independance vis-a-vis du systeme d'exploitation et de la chaine d'outils,
  pas vis-a-vis du materiel (boutisme, taille des mots, autre architecture).
- Meme famille de compilateur (GNAT/GCC) des deux cotes : un autre compilateur
  Ada ou C pourrait reveler d'autres ecarts.
- La preuve porte sur le modele SPARK; elle ne couvre ni le harnais, ni la
  frontiere C, ni le systeme d'exploitation.
