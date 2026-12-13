<!--
SPDX-FileCopyrightText: 2026 Raphaël Perrin
SPDX-License-Identifier: CC0-1.0
-->

# Rules for agents working on Emporium

Repository conventions (scope, checks before a pull request, commits,
branches, merging, versions, releases): `CONTRIBUTING.md`. This file keeps
the working rules of the code.

Read `docs/internal/STATE.md` first ("Reprise" block), then:

1. Run `tools/check.sh` before every commit; commit and push after every lot.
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

## Central state (control tower)

The state of this repository is tracked in the private GitHub repository VertOurs/etats-projets,
file `claude/etat-emporium.md`. Rules: the `CLAUDE.md` of that repository.

At the end of every big session, and when Raf says "synchro":
1. If VertOurs/etats-projets is reachable, or can be added to the session
   with write access: update the state following its rules, then commit
   on its `main` with the message `etat(emporium): synchro du YYYY-MM-DD`.
   This commit only touches etats-projets, never this repository.
2. Otherwise: give Raf the complete file in a code block.

For details, point to this repository's `docs/internal/STATE.md` if it exists,
without copying it.
