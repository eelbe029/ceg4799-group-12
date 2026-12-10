# M8 - Portage Windows / Linux (essai T10) : tableau comparatif

Genere par `portage/compare.py` a partir de `traces/{linux,windows}/resume.json`.
Sorties completes des outils : `traces/linux/*.txt`, `traces/windows/*.txt`.

| Element | Linux | Windows | Comparaison |
|---|---|---|---|
| Systeme | Ubuntu 20.04.1 LTS Linux 5.4.0-54-generic x86_64 | Microsoft Windows 10 Pro 10.0.19045.0 |  |
| GNAT | GNAT 10.5.0 | GNAT 16.1.0 |  |
| gprbuild | GPRBUILD Community 2019 (20190517) (x86_64-pc-linux-gnu) | GPRBUILD 26.2 (2026-11-25) (x86_64-w64-mingw32) |  |
| GNATprove | 0.0w / Why3 for gnatprove version 1.5.0+git | FSF 16.2.0 / Why3 for gnatprove version 1.8.2+git |  |
| gcc | gcc (Ubuntu 9.4.0-1ubuntu1~20.04.2) 9.4.0 | gcc.exe (GNAT-FSF-builds) 16.1.0 |  |
| GNATprove decision (Total) | Total 5 4 (80%) 1 (20%) . . | Total 9 8 (89%) 1 (11%) . . | **ECART** |
| Temps flow decision (s) | 1.27 | 1.96 |  |
| Temps prove decision, niveau 2 (s) | 2.15 | 3.71 |  |
| GNATprove monitor (Total) | Total 124 37 (30%) 87 (70%) . . | Total 153 64 (42%) 89 (58%) . . | **ECART** |
| Temps flow monitor (s) | 1.33 | 2.03 |  |
| Temps prove monitor, niveau 2 (s) | 92.24 | 38.07 |  |
| Harnais : suite corpus | 130 PASS / 0 FAIL / 0 WARN | 130 PASS / 0 FAIL / 0 WARN | identique |
| Harnais : suite etat_sur | 7 PASS / 0 FAIL / 0 WARN | 7 PASS / 0 FAIL / 0 WARN | identique |
| Harnais : suite saturation | 10 PASS / 0 FAIL / 0 WARN | 10 PASS / 0 FAIL / 0 WARN | identique |
| Harnais : suite valides | 14 PASS / 0 FAIL / 0 WARN | 14 PASS / 0 FAIL / 0 WARN | identique |
| Resultat global | PASS | PASS | identique |

Adaptations, ecarts expliques et limites : voir `notes/M8_portage.md`.
Une machine virtuelle n'est pas une plateforme materielle distincte : si la VM SEED tourne sur le meme PC que Windows, les deux colonnes partagent le meme processeur et la meme memoire; seuls le systeme d'exploitation et la chaine d'outils changent.
