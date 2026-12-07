<!--
SPDX-FileCopyrightText: 2026 Souk contributors
SPDX-License-Identifier: CC0-1.0
-->

# External review 4/4: repository, fork maintenance and Mageia integration

- Axis: repository, fork maintenance, checks, documentation, licences,
  history and way of working, Mageia integration and packaging.
- Branch examined: `claude/elegant-faraday-nlmvyz` at `2b2646118` (the
  branch named as active in the "Reprise" block of its own
  `docs/internal/STATE.md`). Upstream base: tag `v6.5.5` (`58ca60507`).
- Report branch: `claude/bold-hamilton-yaexux`.
- Date: 2026-12-07.
- Method: static reading of `git diff v6.5.5...HEAD`, plus real runs in a
  `mageia:10` Docker container (packagekit 1.3.5, Qt 6.10.0, KF 6.22,
  discover 6.5.5-4.1.mga10): `tools/build-mageia.sh deps` and `build`,
  `tools/check.sh` (with and without `--screenshots`), a pristine `v6.5.5`
  build with the same options for comparison, trial merges and rebases onto
  upstream `v6.5.6`, `v6.6.7` and `v6.7.6`, `reuse lint` 6.3.0,
  `appstreamcli validate`, `desktop-file-validate`, and the GitHub REST API.

## 1. Findings

| ID | Severity | Area | File:line | Title | Certainty | Effort | Already known |
|---|---|---|---|---|---|---|---|
| REPO-01 | High | Docs / repo | `README.md:1-40`, GitHub default branch | The public face of the repository is KDE Discover: default branch `master`, unmodified Discover README that sends support and bug reports to KDE | verified | S | no |
| REPO-02 | Medium | Upgrade | `docs/internal/STATE.md:292-300` | "Merge or rebase onto the new tag" is wrong: a merge of 6.6.7 or 6.7.6 conflicts in 249-250 files, 247 of them never touched by Souk | verified | S | no |
| REPO-03 | Medium | Upgrade | `docs/internal/STATE.md:305-310` | The upgrade procedure misses the copied upstream files, the Qt/KF minimums of Mageia, the known warnings and the build requirements | verified | M | no |
| REPO-04 | Medium | Checks | `tools/check.sh:168-183` | `KNOWN_WARNINGS` also hides messages located in Souk's own QML files | verified | S | no |
| REPO-05 | Medium | Checks | `tools/check.sh:110-118` | The qmllint gate demotes the categories that catch real mistakes: 442 notes, 69 of them `missing-property`, never read | verified | M | no |
| REPO-06 | Medium | Checks / repo | GitHub settings, `.gitlab-ci.yml`, `.kde-ci.yml` | No automated gate at all: no GitHub CI, no hook, no branch protection; the KDE CI files are inert | verified | M | partly (STATE:180) |
| REPO-07 | Medium | Docs / process | `docs/internal/STATE.md:100-101` | An unverified guess ("the machine is up to date") was turned into a fact; Updates was never seen with a pending update | verified | S | no |
| REPO-08 | Medium | Docs | `CHANGELOG.md:62-66` | The "Unchanged" section lists two C++ changes out of seven, and misses a search behaviour change that applies on every system | verified | S | no |
| REPO-09 | Medium | Mageia / l10n | `discover/io.github.vertours.Souk.desktop.cmake`, `discover/io.github.vertours.Souk.metainfo.xml` | The renamed desktop and metainfo files dropped the upstream translations (e.g. GenericName 58 to 1) and will never receive new ones | verified | S | no |
| REPO-10 | Medium | Licences | `discover/qml/SoukHeader.qml:1-5,76-88`, `discover/qml/SoukWindow.qml:1-5` | Licence metadata of derived QML is wrong: GPL-only code relabelled LGPL, attribution invented for an unlicensed upstream file | read | S | no |
| REPO-11 | Medium | Branding / Mageia | `discover/io.github.vertours.Souk.desktop.cmake:9`, `discover/main.cpp:123` | Souk installs and shows KDE Discover's icon: two identical launchers on a Mageia desktop | verified | M | yes (STATE:246) |
| REPO-12 | Medium | Mageia packaging | `discover/CMakeLists.txt`, `CMakeLists.txt:4` | No real RPM is possible: 254 of 266 installed files collide with the `discover` package, no `.spec`, no version of its own | verified | L | partly (STATE:248-252) |
| REPO-13 | Medium | Mageia coexistence | `discover/FeaturedModel.cpp:30` | The vendor featured list is read from `/usr/share/discover/featuredurlrc`: Souk and Discover cannot be configured separately | read | S | no |
| REPO-14 | Medium | Process | repository root, `docs/internal/STATE.md:10-14` | No durable rules for agents (no `CLAUDE.md`, no settings) and no integration branch: the "active branch" moves every session | verified | S | no |
| REPO-15 | Low | Licences | `docs/screenshots/*.png`, `discover/io.github.vertours.Souk.desktop.cmake` | REUSE: 19 new files have no licence information; no licence file at the root, GitHub shows "no license" | verified | S | no |
| REPO-16 | Low | Licences | `libdiscover/backends/PackageKitBackend/PackageKitBackend.cpp`, `.h`, `libdiscover/appstream/AppStreamConcurrentPool.cpp`, `discover/DiscoverObject.cpp`, `discover/qml/Navigation.qml` | Modified upstream files carry no notice of modification and no date | read | S | no |
| REPO-17 | Low | Mageia tooling | `tools/build-mageia.sh:24-26`, `docs/TESTING.md:14-17` | After the documented `deps`, `tools/check.sh` fails: `breeze` (colour schemes) is not installed | verified | S | no |
| REPO-18 | Low | Docs | `CHANGELOG.md:17-18`, `docs/TESTING.md:81`, `docs/internal/STATE.md:246-247`, `tools/build-mageia.sh:44-49` | Small doc drift: tab component, "RPM media", where the icon comes from | verified | S | no |
| REPO-19 | Low | History | commits `334d37fd8`..`97f4df4de` | Commits created in bulk (6 in 14 s), never built one by one; the first one fails its own check | verified | S | partly (STATE:180) |
| REPO-20 | Low | Checks | `tools/check.sh:74-76` | One unit test only: Souk's other C++ changes are untested, the 4 upstream tests that pass offline are not run, the metainfo is not validated | verified | M | no |

Count: 0 Critical, 1 High, 13 Medium, 6 Low.

## 2. Details

### REPO-01 (High): the public face of the repository is KDE Discover

- Problem: the GitHub repository is public, its default branch is `master`
  (pristine KDE Discover), it has no description and no homepage. On the
  Souk branch, `README.md` is the unmodified upstream file: title
  "Discover", a screenshot of Discover from cdn.kde.org, support on KDE
  Discuss, "This repository is managed in KDE Invent", bug reports to
  `bugs.kde.org` product Discover.
- Why it matters: Souk's About page and metainfo send users to
  `https://github.com/VertOurs/souk` (`discover/main.cpp:151`,
  `io.github.vertours.Souk.metainfo.xml:23`). They land on KDE's code and
  README, find nothing about Souk, and are told to report problems to KDE.
  KDE will receive bugs about a fork; users will not find Souk at all.
- Evidence:
  - `gh api repos/VertOurs/souk` returns `"default_branch":"master"`,
    `"description":null`, `"homepage":null`, `"license":null`.
  - `git diff v6.5.5...HEAD -- README.md` is empty; `README.md:1`
    `# Discover`, `README.md:16` (KDE Discuss), `README.md:32` (KDE
    Invent), `README.md:35` (bugs.kde.org).
- Suggested fix: write a Souk README (what it is, Mageia only, how to build,
  where to report bugs, based on KDE Discover v6.5.5), make the Souk branch
  the GitHub default and set the description.

### REPO-02 (Medium): step 1 of "Moving to a newer Discover" is wrong

- Problem: STATE says "Merge or rebase onto the new tag; conflicts can only
  come from" six files. Stable tags live on separate `Plasma/x.y` branches;
  `v6.5.5` is not an ancestor of any 6.6 or 6.7 tag (merge base: 6.4.90).
  A merge therefore replays every cherry-picked stable fix of both lines.
- Why it matters: the first maintainer (or agent) who follows the
  documented "merge" faces 249 conflicts, mostly in translations and in
  backends Souk never touched, and may resolve them wrongly.
- Evidence (trial runs on a scratch worktree):
  - `git merge v6.6.7`: 249 conflicted files, 238 under `po/`, 11 outside
    (`CMakeLists.txt`, `kcm/updates.cpp`, `FlatpakBackend.cpp`,
    `RpmOstreeBackend.cpp`…), only 2 of them touched by Souk.
    `git merge v6.7.6`: 250 files, 3 touched by Souk.
  - `git rebase --onto v6.6.7 v6.5.5`: one conflict
    (`PackageKitBackend.cpp`, 3 lines). `--onto v6.7.6`: two
    (`PackageKitBackend.cpp`, `discover/CMakeLists.txt`).
  - `git merge v6.5.6` (same stable line) is clean.
- Suggested fix: document `git rebase --onto <new tag> <old tag>` on a new
  branch (a rebase rewrites published history, so a new branch per base),
  and say that a merge only works inside one `Plasma/x.y` line.

### REPO-03 (Medium): the upgrade procedure is incomplete

- Problem: step 2 asks to port the upstream changes of three files only
  (`DiscoverWindow.qml`, `ApplicationPage.qml`, `BrowsingPage.qml`). Souk
  also depends on, or copies from: `ApplicationsListPage.qml`
  (`SoukCategoryPage` inherits it and sets `listHeader`), 
  `GridApplicationDelegate.qml` (`SoukAppCard` copies its keyboard
  navigation), `DiscoverDrawer.qml` (`SoukHeader` copies its search logic,
  `SoukDrawerStub` mimics its API), and the upstream desktop and appdata
  files (translations, MIME types). The procedure also never says to check
  `QT_MIN_VERSION`/`KF6_MIN_VERSION` against Mageia, to re-check
  `KNOWN_WARNINGS` on the new pristine version, or to refresh
  `BUILD_REQUIRES` from the new `discover.spec`.
- Why it matters: copies drift silently. A port can pass `tools/check.sh`
  while losing upstream fixes, and a target can be unbuildable on Mageia.
- Evidence:
  - Share of lines identical to the upstream file (non-empty lines):
    `SoukWindow.qml` 406/445 (91 %), `SoukApplicationPage.qml` 688/785
    (87 %), `SoukBrowsingPage.qml` 107/252, `SoukAppCard.qml` 37/114.
  - Upstream changes `v6.5.5..v6.7.6`: `ApplicationPage.qml` 373 lines
    changed and split into three new files
    (`ApplicationPageFullComponent.qml`, `ApplicationPageStickyComponent.qml`,
    `ApplicationPageStickyHeader.qml`, commit `bf4d85f3c` "Move (un)install
    & launch to sticky page header"), `DiscoverDrawer.qml` 58,
    `ApplicationsListPage.qml` 52, `GridApplicationDelegate.qml` 66.
  - Up to 6.6.7, 12 upstream commits touch the copied files, several of them
    fixes (`e5d4a9223` window height binding, `3b1dfb250` refresh shortcut,
    `ba9e95005` hard-coded "Linux" in web search).
  - Minimums: 6.6.7 needs Qt 6.10 / KF 6.22 (Mageia 10 has both); 6.7.6
    needs KF 6.26 (`git show v6.7.6:CMakeLists.txt`), not buildable on
    Mageia 10.
  - Positive control: rebased onto 6.6.7 with a 3-line resolution, Souk
    builds in `mageia:10` and passes `tools/check.sh`
    (`SOUK_UPSTREAM_BASE=v6.6.7`), with none of the 12 upstream fixes
    ported.
- Suggested fix: keep in STATE a table "Souk file, upstream source file,
  tag it was synced with", and add the version and warning checks as steps.

### REPO-04 (Medium): `KNOWN_WARNINGS` hides messages from Souk's own files

- Problem: the patterns are not anchored to upstream or Kirigami paths.
  `'QML [A-Za-z]+Page: Created graphical object was not placed…'` matches
  any page, including `SoukBrowsingPage` and `SoukApplicationPage`. The
  binding-loop pattern matches a `Dialog`, `OverlaySheet`, `ReviewsPage` or
  `AddonsView` declared in any file.
- Why it matters: a new layout bug in a Souk page or a new dialog in Souk
  QML would pass the check. The comment above the list says these warnings
  "come from Kirigami itself or from the sandbox, not from the Souk QML",
  which the filter does not enforce.
- Evidence:
  - The exact filter of `check.sh` (patterns and `grep -v -E -f`) applied to
    test lines: `SoukBrowsingPage.qml:30:1: QML SoukBrowsingPage: Created
    graphical object…` is MASKED; `SoukApplicationPage.qml:610:9: QML Dialog:
    Binding loop detected for property "implicitHeight"` is MASKED.
  - Real run (`check.sh --no-build --screenshots` in `mageia:10`): masked
    lines located in Souk files: `SoukWindow.qml` Dialog binding loop (9),
    `SoukApplicationPage.qml` ReviewsPage/AddonsView binding loops (16) and
    "QML SoukApplicationPage: Created graphical object…" (2).
  - Counter-check: for the headless runs, pristine 6.5.5 prints the same
    set at the matching upstream locations (`DiscoverWindow.qml` Dialog loop,
    `UpdatesPage.qml` OverlaySheet loop), so the claim of STATE:270 holds
    there. The screenshot run has no pristine counterpart.
- Suggested fix: anchor each pattern to an upstream or Kirigami file path,
  and list the Souk locations that are accepted one by one with the
  upstream line they mirror.

### REPO-05 (Medium): the qmllint gate cannot catch the usual mistakes

- Problem: `import`, `unqualified`, `unresolved-type`, `missing-property`,
  `missing-type` and `unresolved-alias` are demoted to `info`. These are
  the categories that report a misspelt property, a wrong id or a wrong
  type. What remains mostly catches syntax errors and deprecations.
- Why it matters: a typo in a property name in Souk QML gives one more
  `Info:` line among hundreds, and the step still prints "qmllint OK".
- Evidence: real run: "qmllint OK: 15 files, 442 informational notes";
  by category: unqualified 191, unresolved-type 98, missing-property 69,
  import 26, missing-type 7, unused-imports 1. Example notes on Souk files:
  `SoukApplicationPage.qml:183:62 Member "isActive" not found on type
  "Discover.TransactionListener"`, `SoukBrowsingPage.qml:245:21 Could not
  find property "filteredCategoryName"`. Nobody can tell from the log which
  of the 69 are real.
- Suggested fix: commit a baseline of the current notes and fail on any new
  note in a Souk file, or give qmllint the types (`.qmltypes`,
  `--context-properties`) so the categories can be errors again.

### REPO-06 (Medium): no automated gate

- Problem: nothing runs `tools/check.sh` except the agent that remembers to.
  The repository has no GitHub Actions workflow, no branch protection, no
  ruleset, no git hook and no pull request (all 12 commits were pushed
  directly). `.gitlab-ci.yml` and `.kde-ci.yml` are KDE's and do nothing on
  GitHub.
- Why it matters: every guarantee in STATE ("passes tools/check.sh") holds
  only for the commit the agent ran it on (STATE:180 admits that), and only
  in the agent's container. The KDE CI files suggest a CI that does not
  exist.
- Evidence: `gh api repos/VertOurs/souk/actions/workflows` returns
  `total_count: 0`; `gh api …/branches` shows every branch
  `protected=false`; `gh api …/rulesets` returns `0`; `gh api
  …/pulls?state=all` returns `0`.
- Suggested fix: one GitHub Actions job running `tools/check.sh` in a
  `mageia:10` container (with `breeze`, see REPO-17) on every push, made
  required on the integration branch.

### REPO-07 (Medium): a guess became a fact in STATE

- Problem: after the first test, STATE said: "'Up to date' on the test
  machine most likely meant that the machine was up to date; this could
  not be verified from here." Commit `de6a1f7c0` replaced it with "Updates
  says 'Up to date' (the machine is up to date; updating was not
  exercised)". No new evidence was added.
- Why it matters: the tester's first report was that Installed and Updates
  "stay empty, as if they were not connected". Installed was indeed
  broken. Updates was declared fine without ever being seen with a pending
  update on the real machine, so a broken Updates tab would go unnoticed.
- Evidence: `git log -p v6.5.5..HEAD -- docs/internal/STATE.md`: line
  "most likely … could not be verified" added in `2a3c34a56`, then the
  parenthesis "(the machine is up to date…)" added in `de6a1f7c0`
  (current `STATE.md:100-101`).
- Suggested fix: restore the hypothesis wording and add to
  `docs/TESTING.md` a check with a known pending update (e.g. install an
  older package first).

### REPO-08 (Medium): the CHANGELOG understates the C++ changes

- Problem: "Unchanged: `libdiscover/`, the backends and all C++ logic,
  except one line of `DiscoverObject.cpp` … and the catalog fallback". The
  diff also changes `discover/main.cpp` (identity), `discover/CMakeLists.txt`
  (program name, desktop files), `ResourcesUpdatesModel.cpp` (reads
  `discoverrc`), `AppStreamConcurrentPool.cpp` (mutex in `reset`) and the
  search of `PackageKitBackend.cpp`. The search change
  (`component.packageNames().isEmpty()` filter) is not limited to the
  fallback: it applies on every system, against the claim "Nothing changes
  on a system that has a catalog" (commit `89aa31dbf`).
- Why it matters: a packager or upstream reviewer reading the CHANGELOG
  underestimates what to review and what can conflict.
- Evidence: `git diff --name-status v6.5.5...HEAD` lists 11 modified
  upstream files; `CHANGELOG.md:62-66`;
  `PackageKitBackend.cpp` hunk at `@@ -802,7 +845,10 @@`.
- Suggested fix: replace "Unchanged" with the list of modified upstream
  files (STATE already has it) and record the search change under
  "Changed".

### REPO-09 (Medium): translations of the launcher and metainfo are lost

- Problem: the upstream desktop file is kept but no longer installed; Souk
  installs a new file with English and French only, although its Comment
  ("Install and remove apps and add-ons"), GenericName ("Software Center")
  and the "See Available Updates" action are the upstream strings.
- Why it matters: on a German, Spanish or Portuguese Mageia, the menu entry
  and the KRunner search of Souk are in English where Discover's are
  translated. Upstream's translation sync updates
  `org.kde.discover.desktop.cmake` and will never update Souk's copy.
- Evidence: upstream vs Souk: Comment 34 vs 1 translations, GenericName 58
  vs 1, Keywords 38 vs 1, Name 107 vs 1 (including the action name);
  metainfo `xml:lang` entries 289 vs 3.
- Suggested fix: copy the translated lines of the upstream desktop file for
  the identical strings, and add a step to the upgrade procedure to resync
  them.

### REPO-10 (Medium): licence metadata of derived QML is wrong

- Problem:
  - `SoukHeader.qml` declares `LGPL-2.0-or-later` and the copyright of
    "2015 Aleix Pol Gonzalez", but its search field copies code and a
    verbatim comment from `DiscoverDrawer.qml` ("Give the search field
    keyboard focus by default…", and its own comment line 86: "Same
    behavior as the search field of DiscoverDrawer"), which is
    `GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL`. GPL-only
    code cannot be relabelled LGPL.
  - `SoukWindow.qml` is 91 % `DiscoverWindow.qml`, which has no licence
    header upstream. Souk asserts `LGPL-2.0-or-later` and "2012 Aleix Pol
    Gonzalez" only; the upstream file was created in 2015 and has commits
    from about ten authors (Aleix Pol 126, Nate Graham 23, ivan tkachenko
    9, Devin Lin 5…).
- Why it matters: anyone reusing these files under the declared licence
  could breach the original one, and the copyright lines do not name the
  real authors.
- Evidence: `git show v6.5.5:discover/qml/DiscoverDrawer.qml | head` vs
  `SoukHeader.qml:1-5,76-88`; `git show v6.5.5:discover/qml/DiscoverWindow.qml
  | head` (no SPDX); `git log --format=%an v6.5.5 --
  discover/qml/DiscoverWindow.qml | sort | uniq -c`.
- Suggested fix: give `SoukHeader.qml` the licence of `DiscoverDrawer.qml`;
  for `SoukWindow.qml`, keep the upstream situation (or ask upstream) and
  list the real copyright holders.

### REPO-11 (Medium): Souk uses KDE Discover's icon

- Problem: the desktop file, the window and the About page use
  `plasmadiscover`, and the build installs Discover's icon files into
  Souk's own prefix.
- Why it matters: on a Mageia Plasma desktop, the menu shows two entries
  with the same icon (Discover and Souk). Shipping another project's
  logo as the logo of a differently named application may also conflict
  with KDE's trademark policy (not checked: hypothesis).
- Evidence: `io.github.vertours.Souk.desktop.cmake:9`, `main.cpp:123`;
  install manifest of `tools/build-mageia.sh build` contains
  `share/icons/hicolor/{16,22,32,48,128}x…/apps/plasmadiscover.png` and
  `scalable/apps/plasmadiscover.svg`.
- Suggested fix: a Souk icon, installed under its application id.

### REPO-12 (Medium): no real RPM is possible yet

- Problem: Souk can only live in a private prefix. Installed into `/usr`,
  almost every file collides with Mageia's `discover` package. There is no
  `.spec`, and Souk has no version of its own (`PROJECT_VERSION "6.5.5"`,
  no `<releases>` in the metainfo). The build also installs files Souk does
  not use (notifier plugins and the translations of the KCM and notifier).
- Why it matters: Mageia users can only get Souk by building it; a naive
  package would break the `discover` package (file conflicts) or replace
  its libraries with modified ones.
- Evidence (install manifest mapped to `/usr`, compared with
  `rpm -ql discover` in `mageia:10`): 254 of 266 files share a path,
  260 with the 6 plugins once in `%_qt6_plugindir/discover*`. They include
  `libDiscoverCommon.so`, `libDiscoverNotifiers.so`,
  `org.kde.discover.packagekit.appdata.xml`, `…flatpak.appdata.xml`,
  `discover.categories`, `discoverabstractnotifier.notifyrc`,
  `kxmlgui5/plasmadiscover/plasmadiscoverui.rc`, the hicolor icons and
  238 `.mo` files (`plasma-discover`, `libdiscover`, `kcm_updates`,
  `plasma-discover-notifier`). Mageia's `discover.spec` has no patch and
  splits nothing. `appstreamcli validate --pedantic` on Souk's metainfo:
  `releases-info-missing`, `cid-contains-uppercase-letter`.
- Suggested fix: decide the target first (see Questions); the cheapest
  stable route is a `souk` package installing into a private prefix
  (e.g. `%{_libdir}/souk`) with a wrapper and an own version.

### REPO-13 (Medium): the featured list is shared with Discover

- Problem: `FeaturedModel` reads its vendor configuration from the hard-coded
  path `/usr/share/discover/featuredurlrc`. README and STATE (lead 2) point
  to that file to customise the Explore banner for Mageia.
- Why it matters: Souk "shares nothing with the Discover installed next to
  it" (STATE:198), except this: a Mageia list for Souk would also change
  Discover, and a `souk` package shipping it would conflict with any file
  a `discover` package ships there.
- Evidence: `discover/FeaturedModel.cpp:30`
  `QStringLiteral("/usr/share/discover/featuredurlrc")`.
- Suggested fix: look it up with `QStandardPaths` under Souk's own data
  directory first, and record it in the Identity table.

### REPO-14 (Medium): no durable rules for agents, no integration branch

- Problem: all Souk code was written by agents across sessions, but the
  repository has no `CLAUDE.md`, no `.claude/settings.json` and no hook.
  Continuity rests on the "Reprise" block of STATE, which must name a
  branch that changes with every session. The previous branch
  `claude/discover-gnome-kde-interface-1nclwu` is fully merged but still
  published; four review branches now sit next to it.
- Why it matters: each session has to work out which branch is current
  (this review needed a heuristic and a check that the other branches were
  reviews), and the errors of REPO-07, REPO-19 and the wrong branch name
  below were not caught by any rule.
- Evidence: `ls -a` (no `CLAUDE.md`, no `.claude/`); `gh api
  …/branches`; `git merge-base --is-ancestor
  origin/claude/discover-gnome-kde-interface-1nclwu
  origin/claude/elegant-faraday-nlmvyz` is true. Commit `97f4df4de` wrote
  "Never work on `main`" while the upstream branch is `master` (fixed in
  `2a3c34a56`).
- Suggested fix: a `CLAUDE.md` with the rules of section 6, one fixed
  integration branch (GitHub default), session branches merged into it,
  merged branches deleted.

### REPO-15 (Low): REUSE information missing on new files

- Problem: Souk adds 19 files without licence information: the 18
  screenshots and `io.github.vertours.Souk.desktop.cmake`. There is no
  `LICENSE`/`COPYING` at the root, so GitHub reports no licence.
- Why it matters: the screenshots contain third-party artwork (Breeze
  icons, KDE Store avatars); the licence of the repository is invisible to
  visitors. Upstream is not REUSE-compliant either (311/636 files with
  licence information), so Souk only adds to an existing gap.
- Evidence: `reuse lint` on `git archive v6.5.5` and on `HEAD`, difference
  of the "missing" lists: exactly these 19 files, none fixed.
- Suggested fix: a `REUSE.toml` entry for `docs/screenshots/**`, an SPDX
  comment in the desktop template, a root `COPYING` pointing to `LICENSES/`.

### REPO-16 (Low): no modification notices in modified upstream files

- Problem: GPLv2 §2(a) and LGPLv2 §2(c) ask modified files to carry
  prominent notices that they were changed, with a date. Several files have
  "Souk:" comments (`main.cpp`, `discover/CMakeLists.txt`,
  `ResourcesUpdatesModel.cpp`), others have none:
  `PackageKitBackend.cpp`, `PackageKitBackend.h`,
  `AppStreamConcurrentPool.cpp`, `DiscoverObject.cpp`, `Navigation.qml`.
  None has a date or a `SPDX-FileCopyrightText` for Souk.
- Why it matters: compliance once Souk is distributed as a tarball or RPM,
  where the git history is not shipped.
- Evidence: `git diff v6.5.5...HEAD -- <file> | grep '^+.*Souk'` per file.
- Suggested fix: add a `SPDX-FileCopyrightText: 2026 Souk contributors`
  line to each modified file; the CHANGELOG then carries the dates.

### REPO-17 (Low): the documented setup does not let `check.sh` run

- Problem: `tools/build-mageia.sh deps` says it installs qmllint "used by
  tools/check.sh", but not the Breeze colour schemes that `check.sh`
  requires.
- Why it matters: a contributor following `docs/TESTING.md` then running
  the check gets a failure unrelated to the code.
- Evidence: in a fresh `mageia:10`: `deps` exits 0 (all names resolve),
  `build` exits 0, then `tools/check.sh --no-build` stops with "FAILED:
  colour scheme BreezeLight not found (Mageia: urpmi breeze)". After
  `urpmi breeze`, `tools/check.sh --no-build --screenshots` passes.
- Suggested fix: add `breeze` to `TOOLS`.

### REPO-18 (Low): small doc drift

- Problem and evidence:
  - `CHANGELOG.md:17-18`: tabs at the top are a `Kirigami.NavigationTabBar`;
    the code uses a `Row` of `T.AbstractButton` (`SoukHeader.qml:112-121`),
    `NavigationTabBar` is only in the footer (`SoukFooter.qml:46`).
  - `docs/TESTING.md:81`: "the RPM media … are listed"; STATE:106-110
    explains they are dnf repositories, not urpmi media.
  - `STATE.md:246-247` and `tools/build-mageia.sh:44-47`: the icon "comes
    with the Discover of the distribution"; Souk installs its own copy.
- Why it matters: small, but each drift lowers trust in the rest.
- Suggested fix: correct the three sentences.

### REPO-19 (Low): commits created in bulk and never checked one by one

- Problem: the first six commits have author dates between 20:31:49 and
  20:32:03 on 2026-12-05 (split at the end of a session), and two more share
  14:35:53 on 2026-12-07. Only the tip was run through `check.sh`. The first
  commit `334d37fd8` adds `check.sh` with no QML change, so the script
  fails on it by design ("no QML file differs from v6.5.5",
  `tools/check.sh:108`).
- Why it matters: `git bisect` across Souk's history is unreliable; long
  uncommitted work in an ephemeral container risks loss.
- Evidence: `git log --format='%h %ad' --date=iso v6.5.5..HEAD`. A static
  check of each commit (every file of `resources.qrc` present, every
  `Souk*` type referenced exists) found no broken commit.
- Suggested fix: commit as you go; have CI build every pushed commit.

### REPO-20 (Low): test coverage of Souk's C++ changes

- Problem: `check.sh` runs one unit test (`repocatalogfallbacktest`). The
  search filter, the reload logic and the mutex added to
  `ConcurrentPool::reset` have no test. Four upstream tests pass offline in
  `mageia:10` and are not run: `headless-updates`, `CategoriesTest`,
  `listbackends`, `listmodes`. The metainfo and desktop files are not
  validated.
- Why it matters: those are the parts of Souk most likely to break at an
  upgrade (REPO-02).
- Evidence: `ctest -N` in `build-check`; same pass/fail list on pristine
  6.5.5 and on Souk (`dummytest`, `updatedummytest` fail and the UI tests
  time out on both, so they say nothing about Souk; see Upstream).
- Suggested fix: add the four tests to `SOUK_TESTS`, a test for the search
  filter, and `appstreamcli validate` plus `desktop-file-validate` steps.

## 3. Counter-review

The only High finding was re-examined. REPO-01 kept: the in-app bug
address is correct (`main.cpp:152`), but the documented homepage leads to
`master` and to the KDE README, which is a concrete misdirection path.
0 of 1 withdrawn.

Candidates dropped before writing (they did not survive a check):

- "The newer upstream tags are missing from the GitHub repository": false,
  `git ls-remote --tags origin` lists v6.5.6, v6.6.0-7 and v6.7.0-6 (my
  clone was shallow).
- "Souk breaks the upstream UI tests": the same tests time out on a
  pristine 6.5.5 build in the same container.
- "`KNOWN_WARNINGS` were never reproduced on pristine 6.5.5": they were,
  for the headless runs (REPO-04 keeps only the over-broad patterns).

## 4. Upstream

- `v6.5.6` (2026-03-10) fixes "a cancelled transaction is not done"
  (`cf456f31a`, `PackageKitUpdater.cpp` and `StandardBackendUpdater.cpp`).
  Mageia 10 ships 6.5.5 without patches (`discover-6.5.5-4.1.mga10`), so
  both Souk and Discover have the bug. `git merge v6.5.6` on Souk is
  clean (verified): Souk can take it for free.
- The libdnf5 of Mageia 10 is built without AppStream
  (`/usr/lib64/libdnf5.so.2` does not link libappstream, `appstreamcli
  status` reports `Catalog XML: 0`), so the Discover of Mageia shows no
  application. Souk works around it; the fix belongs to Mageia and is not
  reported yet (known, STATE:94-95).
- Upstream Discover is not REUSE-compliant (`reuse lint` on v6.5.5: 311
  of 636 files with licence information, licences LGPL-2.1-or-later,
  LGPL-3.0-or-later and MIT used without a text in `LICENSES/`).
- In `mageia:10`, `dummytest` and `updatedummytest` fail and the UI tests
  (`toplevels`, `wrongInput`…) time out on a pristine 6.5.5 build too.
- Mageia's notifier starts Discover, not Souk (known, STATE:255-256).

## 5. Seen outside my scope

- The search filter of `PackageKitBackend::search` now drops every
  component without a package name on all systems, not only with the
  fallback (code review).
- Updates was never seen with a pending update on the real machine
  (runtime review, see REPO-07).
- qmllint reports `Member "layoutDirection" not found on type
  "QQmlApplication"` at `SoukAppCard.qml:51-52`: probably a false positive,
  to confirm (code review).
- The fallback extracts about 1600 icons in the main thread (known,
  STATE:92-93; performance).
- Souk's desktop files claim `appstream://`, `flatpak+https://` and
  `snap://` (`snap` unconditionally) with `InitialPreference=4`; harmless in
  a private prefix, to decide for a system install (runtime).

## 6. Root causes

1. Docs are written as a session diary, not as checked statements
   (REPO-07, REPO-08, REPO-18, the `main`/`master` error). Rule for
   `CLAUDE.md`: "Every statement in STATE, CHANGELOG or DESIGN cites the
   command and its output, or says 'not verified'. Never turn a hypothesis
   into a fact without new evidence. Before writing a branch, file or tool
   name, check it (`git branch -r`, `ls`)."
2. Nothing enforces the checks (REPO-06, REPO-17, REPO-19, REPO-20). Rule:
   "Run `tools/check.sh` before every commit and commit as you go. CI runs
   it on every push; a red CI blocks the next task."
3. "Leave upstream files untouched" was applied to user-facing files too
   (REPO-01, REPO-09, REPO-13). Rule: "Any file a user or packager sees
   (README, desktop, metainfo, icons, paths under /usr/share) describes
   Souk; list each such file in STATE 'Identity'."
4. Upstream code is copied without recording its source (REPO-03,
   REPO-10). Rule: "When copying upstream code, keep its licence and
   copyright lines, write the source file and tag in the header, and add
   the file to the port table of 'Moving to a newer Discover'."
5. Procedures are documented without being run (REPO-02, REPO-03). Rule:
   "A procedure in the docs has been executed at least once; record the
   date and result next to it."
6. Session branches are the only branches (REPO-14). Rule: "Work on a
   session branch, merge into the integration branch named in CLAUDE.md,
   delete merged branches; STATE never names a session branch."

## 7. Questions for the owner

1. Default branch on GitHub: make Souk's integration branch the default and
   keep KDE's `master` and `Plasma/6.5` as reference, or remove them?
2. Upgrade method: rebase onto each new tag (clean diff, but a new branch
   each time because history is rewritten), a patch queue as distributions
   do, or merges that cost about 250 conflicts across stable lines?
3. Base version: stay on 6.5.x (Mageia 10's Discover; take 6.5.6), or move to
   6.6.7, which builds on Mageia 10 and passes the check after a 3-line
   rebase but brings 12 upstream QML changes to port? 6.7 is out of reach
   (KF 6.26).
4. Packaging target: a private-prefix `souk` RPM next to `discover`, or a
   package that replaces `discover` (Obsoletes/Conflicts)? The second needs
   renaming the internal libraries and plugins, which the fork avoided on
   purpose.
5. Version scheme for Souk (independent of 6.5.5) for the RPM and the
   metainfo releases.
6. Icon and branding: an own icon before any public package? Is the KDE
   Discover icon acceptable meanwhile?
7. Licence of new Souk files: new C++ uses
   `GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL` (KDE e.V.
   as licence proxy), new QML `LGPL-2.0-or-later`. Keep the KDE scheme
   (easier upstreaming) or choose one licence for Souk?
8. Copyright holder: all commits are authored by an AI agent and the files
   say "Souk contributors". Is that the attribution you want?
9. Upstream relations: report the libdnf5 AppStream issue to Mageia, and
   offer the catalog fallback or the identity changes to KDE?

## 8. Coverage

Examined:

- Full `git diff v6.5.5...HEAD` outside `po/` and screenshots; all 12
  commits (messages, dates, sizes); every branch of the remote.
- `tools/check.sh` and `tools/build-mageia.sh`: read, then run in
  `mageia:10` (`deps`, `build`, `check.sh` with and without
  `--screenshots`), pristine 6.5.5 built and run the same way.
- Upgrade: merges onto v6.5.6, v6.6.7, v6.7.6; rebases onto v6.6.7 and
  v6.7.6; build and `check.sh` of the 6.6.7 rebase.
- README, DESIGN, CHANGELOG, TESTING, STATE against the code and the
  history.
- Licences: SPDX headers of every new file, `reuse lint` on base and head,
  provenance of the derived QML files.
- Mageia: SRPM `discover-6.5.5-4.1.mga10` (spec, patches, files), install
  manifest vs `rpm -ql discover`, metainfo and desktop validation.
- GitHub: repository settings, workflows, branches, rulesets, pull
  requests through the REST API.

Not examined, and why:

- Building every intermediate commit (about 3 minutes each): only a static
  per-commit check was done.
- KDE's trademark policy text: not fetched; the trademark part of REPO-11
  stays a hypothesis.
- Flatpak, fwupd and KNewStuff at run time, and the upstream UI tests with
  network access: other axes, and the container has no network for them.
- A trial `rpmbuild`: there is no `.spec` to build.
- The other review branches were not read, to stay independent.

## 9. Keep

- New files are `Souk*.qml` next to upstream ones; upstream edits are few
  and mostly marked "Souk:". The window contract with the C++ side
  (`currentTopLevel`, `leftPage`, `describeSources`) is unchanged up to 6.7.6.
- Rebased onto 6.6.7 with a 3-line resolution, Souk builds on Mageia 10 and
  passes `tools/check.sh`.
- The identity separation is real and checked by `check.sh`; the
  `BUILD_REQUIRES` match Mageia's `discover.spec` exactly and `deps`
  resolves on a clean `mageia:10`.
- STATE's "Things that cost time" is a valuable hand-over, and its
  diagnosis of the empty catalog (libdnf5 without AppStream) is correct.
- Commit messages explain the why, not only the what.

## 10. Start here

1. REPO-01: Souk README, Souk branch as GitHub default, repository
   description.
2. REPO-06 and REPO-17: a GitHub Actions job running `tools/check.sh` in
   `mageia:10` with `breeze`, required on the integration branch.
3. REPO-04: anchor `KNOWN_WARNINGS` to upstream and Kirigami paths.
4. REPO-02 and REPO-03: rewrite "Moving to a newer Discover" (rebase
   `--onto`, port table of copied files, version and warning checks), then
   take v6.5.6.
5. REPO-14 with REPO-07: add `CLAUDE.md` with the rules of section 6, and
   restore the "not verified" wording in STATE.
