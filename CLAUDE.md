<!--
SPDX-FileCopyrightText: 2026 Raphaël Perrin
SPDX-License-Identifier: CC0-1.0
-->

# Rules for agents working on Emporium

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

## État central (Tour de contrôle)

L'état de ce dépôt est suivi dans le dépôt GitHub privé VertOurs/etats-projets,
fichier `claude/etat-Emporium.md`. Règles : le `CLAUDE.md` de ce dépôt-là.

À la fin de chaque grosse séance, et quand je dis « synchro » :
1. Si VertOurs/etats-projets est accessible, ou peut être ajouté à la session
   avec accès en écriture : mets l'état à jour selon ses règles, puis committe
   sur son `main` avec le message `etat(Emporium): synchro du AAAA-MM-JJ`.
   Ce commit ne touche que etats-projets, jamais ce dépôt-ci.
2. Sinon : donne-moi le fichier complet dans un bloc de code.

Pour le détail, renvoie au `docs/internal/STATE.md` de ce dépôt s'il existe,
sans le recopier.
