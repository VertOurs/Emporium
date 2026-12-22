<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Rules for agents working on Emporium

Repository conventions (scope, checks before a pull request, commits,
branches, merging, versions, releases): `CONTRIBUTING.md`. This file keeps
the working rules of the code.

Read `docs/internal/STATE.md` first ("Reprise" block), then:

1. Run `tools/check.sh` before every commit; commit and push after every lot. The CI of the pull request must be green before the owner merges.
2. Every statement in STATE, CHANGELOG or DESIGN cites the command (with backend and starting state) that proves it, or says "not verified". Never turn a guess into a fact without new evidence.
3. A line enters `docs/TESTING.md`, and a procedure enters the docs, only after it was run once.
4. Check API and behaviour in the official documentation or the source code, never from memory.
5. Anything that depends on timing (first start, empty cache, refresh) is checked on the real PackageKit backend in a `mageia:10` container, not on the dummy backend.
6. Before changing a name, id or domain, grep every consumer of the old one and write each outward effect (network, D-Bus, files, other programs) in STATE.
7. Any file a user or packager sees (README, desktop, metainfo, icons, paths under `/usr/share`) describes Emporium and is listed in STATE "Identity".
8. Before replacing or reshaping an upstream QML file, list its behaviours (actions, shortcuts, focus paths, states); keep each one or record it as dropped in CHANGELOG.
9. When copying upstream code, keep its licence and copyright lines, name the source file and tag in the header, and add the file to the table of "Moving to a newer Discover". Same table for every upstream file that is modified.
10. Every interaction added or fixed has a keyboard path checked by a script (`emporium --test`, see `tools/tests/`).
11. Before adding a string, grep `po/*/plasma-discover.po` and `po/*/libdiscover.po`: if the text exists, reuse it verbatim with `i18n()`. New strings use the `emporium` domain and go into `po/fr/emporium.po`.
12. Code that reads data from outside the process says in a comment who can write that data, bounds sizes and counts, logs its decisions at info level and has a test with bad input.
13. Every host the program contacts is listed in `docs/PRIVACY.md`; a new URL in the code comes with a line there.
14. As little C++ as possible. Internal names (plugins, libraries, QML module `org.kde.discover`, `Souk*.qml` files) are not renamed.
15. Never write an em dash in a French text.
16. Never work on `master` or `Plasma/6.5`: they are KDE's branches.
17. No new logic in a KDE file of `libdiscover`: the logic goes into a new file, and the KDE file only gets a one-line call.
18. Licences and reuse (the safeguard of the owner (VertOurs), checked before every commit and in every review):
    1. Never copy-paste, adapt or translate line by line the code of another project (other app stores such as Bazaar, GNOME Software or CachyOS packageinstaller, examples found online, any language). Take the idea, then write your own code. The only exceptions, both under the conditions of rule 9 (licence and copyright lines kept, source file and tag or version named in the header, the file listed in "Moving to a newer Discover"): KDE Discover, the upstream of this fork, and the KDE libraries Emporium already depends on (Kirigami Addons: `SoukAboutPage.qml` is adapted from its `AboutPage.qml`; the owner's decision of 22 Dec. 2026).
    2. Outside code or data may enter only under a licence compatible with `GPL-2.0-only OR GPL-3.0-only`, the licence of the KDE files (for example `libdiscover/ScreenshotsModel.cpp`): GPL-2.0-or-later, LGPL-2.1, MIT, BSD, CC0. Never GPL-3.0 (only or or-later), AGPL, Apache-2.0, a licence you cannot identify, or no licence. Check the licence in the source repository on the day, before taking anything; if you cannot check it, take nothing. Keep the attribution and copyright lines, add the SPDX header, and declare in `REUSE.toml` any file that cannot carry one.
    3. Every reuse is declared in the pull request description: source (URL and commit or tag), licence, and what was taken. A pull request without that section takes nothing from outside.
    4. The copyright lines that Emporium writes name VertOurs, and only that name; `tools/check-copyright.sh` checks it.
19. No regression: a defect found in an acceptance test first becomes an automatic test that fails (a unit test, a keyboard path of `tools/tests/interactions.qml`, or a scenario of `tools/tests/real/` run by `tools/check-real.sh`); only then is it fixed. The pull request names that test.
20. Language: pull request titles and descriptions, commit messages and documentation are written in English. A document that is in French today (`ROADMAP.md`, `docs/POLKIT.md`) keeps its language until the owner decides otherwise: do not translate it in passing. The texts shown by the program follow rule 11. Pull requests already merged are not rewritten.

## Central state (control tower)

The state of this repository is tracked in the private GitHub repository VertOurs/etats-projets,
file `claude/etat-emporium.md`. Rules: the `CLAUDE.md` of that repository.

At the end of every big session, and when the owner (VertOurs) says "synchro":
1. If VertOurs/etats-projets is reachable, or can be added to the session
   with write access: update the state following its rules, then commit
   on its `main` with the message `etat(emporium): synchro du YYYY-MM-DD`.
   This commit only touches etats-projets, never this repository.
2. Otherwise: give the owner (VertOurs) the complete file in a code block.

For details, point to this repository's `docs/internal/STATE.md` if it exists,
without copying it.
