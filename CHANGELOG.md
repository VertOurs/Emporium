<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Changelog

Changes of Emporium compared to KDE Discover. Each line was checked by
`tools/check.sh` or by the run named in `docs/internal/STATE.md`. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

Base: KDE Discover `v6.5.6`.

### Added

- A sign of loading (lot 16, V1 audit). Explore: while nothing of the
  selection is found yet and the sources still search, a sign that turns
  and "Loading…" stand in the place of the selection, under its heading.
  Sources: the same sign under the cards that are there until PackageKit
  has listed the repositories of the distribution. `BrowsingPage.qml` of
  Discover shows `Kirigami.LoadingPlaceholder` in the middle of the page
  while its featured list is fetched; `SoukBrowsingPage.qml` had dropped it
  without a replacement: this sign is its replacement.
- An RPM package for Mageia 10, `emporium` (`packaging/rpm/emporium.spec`,
  built by `tools/build-rpm.sh` from the current commit). It installs
  Emporium in a directory of its own, `/usr/lib64/emporium`, next to the
  package `discover` of Mageia, which it requires and does not change: no
  file of the two packages has the same path, Discover keeps its plugins,
  its translations and the `appstream:` and `flatpak+https:` links. Four
  files are outside that directory: the launcher `/usr/bin/emporium`, its
  desktop file, the metainfo file and the icon. No package repository
  offers it yet.
- The installed program finds its own parts without any environment
  variable (`libdiscover/EmporiumPrefix.h`): its library by its RUNPATH, its
  plugins, its translation catalogues and its data files (categories,
  selection, applications known under two names) in the directories it was
  built for, ahead of the files of the same names of Discover. So nothing
  changes for the applications started from Emporium. Its plugins have an
  identifier of their own (`org.kde.discover.emporium.…`): it never loads a
  plugin of Discover, and Discover never loads one of Emporium.
- An optional package, `emporium-polkit-keep`, that nothing requires or
  recommends: polkit keeps the password for one hour instead of 5 minutes
  (the owner's choice of 15 Dec.). It writes nothing to `/etc`: at each
  start a link, `/run/polkit-1/polkitd.conf`, is made to its file; a file
  of the administrator wins and is never touched; `dnf remove
  emporium-polkit-keep` undoes it. `docs/POLKIT.md`, "Avec le paquet RPM".
- `emporium-polkit-keep`: installing or updating it makes polkit read the
  setting again without a restart, which made it forget the passwords kept
  in every session; its removal still restarts polkit, a reload would leave
  one hour (lot 17).
- `tools/check-rpm.sh`, and the job `rpm` of the continuous integration,
  which the required check `test` waits for: the package is built,
  installed with dnf next to `discover`, started under Xvfb on the real
  PackageKit next to Discover, and removed, in a throw-away `mageia:10`
  container. `tools/check.sh` fails when the version or the build
  dependencies of the `.spec` differ from `EmporiumVersion.cmake` and
  `tools/build-mageia.sh`.
- Page of an installed application whose publisher wrote no description in
  the language of the session (Firefox in French): the comment of its
  installed desktop file in that language ("Comment[fr]") is shown at the
  top of the description, and the text of the publisher stays under it, as
  it is. Emporium translates nothing itself. An application that is not
  installed, or whose desktop file has no such comment, is unchanged.
- Installed page: next to the sorting, "List" and "Tiles". The tiles have
  the style of the cards of Explore, with the badge of the source and the
  Remove button; the sections by type are in both views; the choice is
  kept (`emporiumrc`, `[Emporium] installedPageTiles`; a list by default).
  Keyboard: Tab, the arrows from tile to tile, Return, Space on the button.
- `docs/POLKIT.md` (in French): the owner's choice of 15 Dec., keep the
  authorisation for one hour, per machine and never by default; where
  polkit 127 reads the setting, how to apply it, check it
  (`pkcheck --list-temp`) and undo it. Nothing is installed.
- Sources page: "Add Source…" for Flatpak (an address or a `.flatpakrepo`
  file) is in the card of Flatpak, not only in the advanced settings
  (owner, 15 Dec.).
- Flatpak "for me only" or "for the whole computer": when Flathub is added,
  Emporium asks where its applications will be installed. "For me only", the
  default, uses the user's Flatpak installation: no password, for the
  remote and for every application installed from it.
- Advanced settings, Flatpak, "Add Source…": a dialog of its own, with the
  address or a `.flatpakrepo` file (a file chooser, or a path typed).
- `docs/POLKIT.md`: the password counts of the owner's acceptance test of
  12 Dec., why they are what they are (polkit's "imply" annotations in
  Mageia's files), and the options for "install then remove". No installed
  rule is changed.
- `emporium --test SCRIPT.qml --backends NAMES` runs a test script on real
  backends; `tools/tests/real/` has the scripts used in the `mageia:10`
  bench (they really install and remove packages; `tools/check.sh` never
  runs them).
- `ROADMAP.md` (in French): a proposal of scope for V1 and V2, to be
  validated by the owner.
- Emporium has its own version, 0.11.0, defined in `EmporiumVersion.cmake`
  and shown by the About page and `--version`. The credits say "Based on
  KDE Discover 6.5.6"; the author is "VertOurs".
- `tools/icon-compare.sh` renders two versions of the icon side by side.
- `docs/POLKIT.md` (in French): why the password comes back every five
  minutes, what other distributions ship, the options and their risks. Two
  optional files in `packaging/polkit/`, installed by nothing: a polkit rule
  for the group `wheel` and a `polkitd.conf` that keeps the password longer.
  Rule checked with polkitd 127 in an Ubuntu 26.04 container, not on Mageia.
- Mageia: when urpmi (Mageia's update applet) uses the Tainted or Nonfree
  repositories and dnf does not, Explore and Updates show a warning with an
  "Enable for Emporium" button, which enables the same repositories for dnf
  (password asked by polkit) and refreshes the lists. Without it, updates
  from Emporium replaced the .tainted builds of mesa on the owner's machine.
  Parser tested by `UrpmiMediaTest`. While it works, the message says so
  ("Enabling the repositories for Emporium (n of 4)…", then "Refreshing
  Cache…") and its icon turns. Used on the owner's machine on 8 Dec.
- New main window: Explore, Installed and Updates tabs at the top (pill
  buttons in the header), search field in the header, application menu
  with Settings and About. On a narrow window the tabs move to the
  bottom (`Kirigami.NavigationTabBar`).
- New Explore page: the selection of the distribution ("Mageia Selection"),
  then a grid of category tiles. The selection is a commented text file,
  `discover/data/selection-mageia.txt`, that a distribution can edit; each
  application is looked up in every enabled source.
- New Plasma tab: the add-ons for Plasma and for the applications
  (`--mode plasma`).
- New Installed page: one card per application with an "RPM" or "Flatpak"
  badge and a larger Remove button.
- "Show Reviews", in the menu and in the settings.
- Category page with sub-category chips.
- New application page layout: large header with the Install, Launch and
  source buttons, then tiles for version, size, license and age rating.
- French translation of the new strings (`po/fr/emporium.po`).
- `tools/check.sh`: build, unit tests, qmllint, headless start of every page, screenshots
  in Breeze light and dark (`docs/screenshots/`).
- `tools/build-mageia.sh`: build and run on Mageia 10 in a private prefix.
- `DESIGN.md`, `docs/TESTING.md`, `docs/internal/STATE.md`.
- `README.md` of Emporium, `docs/PRIVACY.md` (the servers Emporium contacts),
  `COPYING`, `REUSE.toml`, `CLAUDE.md`.
- Repository: `CONTRIBUTING.md`, `SECURITY.md`, issue and pull request
  templates, Dependabot, and a GitHub CI (`.github/workflows/ci.yml`) that
  runs `reuse lint-file` on the files Emporium adds, `shellcheck` on
  `tools/*.sh`, and `tools/check.sh` in a `mageia:10` container. First run
  green on pull request 8 (13 Dec.): build, 5 unit tests, 9 headless
  starts, 14 keyboard paths, in English, as an unprivileged user.
- `tools/check-real.sh` and a `real` job in the CI: the owner's acceptance
  test on the real PackageKit (dnf5) and the real Flatpak with Flathub, in a
  throw-away `mageia:10` container. 17 scenarios; each script of
  `tools/tests/real/` checks itself and ends with a non-zero code on a
  mismatch (`docs/TESTING.md`, "Scripts on the real backends"; run in the
  bench on 15 Dec.: 17 passed).
- `tools/vm-acceptance.sh`: the acceptance test of a version in the owner's
  Mageia 10 VM (VirtualBox), run on the computer that hosts the VM. It
  restores a snapshot, builds the commit in the VM, plays the scenarios of
  `tools/tests/vm/` in the real Plasma session with the real password window
  (VBoxManage types the password, or presses Escape), checks the system after
  each scenario and writes one HTML report in French with the pictures. It
  never takes, deletes or edits a snapshot, and powers the VM off at the
  end. `tools/tests/vm-acceptance-mock.sh`, run by `tools/check.sh`, plays it
  against a fake VBoxManage; `tools/check-real.sh --vm` plays the same
  scenarios on the bench, the password window replaced by a polkit rule
  that waits. A first run in the owner's VM (18 Dec.) stopped before the
  build: the uid of the user was misread; every value read in the VM now
  comes from one line in the expected form. The first full run (18 Dec.
  evening) is not valid: Plasma locked the screen 5 minutes after the
  start, and most pictures show the lock screen. The tool now keeps the
  screen on and unlocked, never types the password while the screen is
  locked, and makes a scenario KO when Emporium shows an error message. The
  second full run (19 Dec.) went to its end with the screen on; it found
  three defects of the tool: the scenario of the Updates page read the
  list of before the refresh and pressed "Refresh" for "Update All", a
  scenario left a repository of dnf on for the next ones, and a long line
  RESULT was not read. The tool now waits for the end of the refresh,
  finds "Update All" by what it is, puts the repositories of dnf of the
  start back after every scenario (and stops when it cannot), and keeps
  the line RESULT short. No valid full run in a VM yet.
- `tools/check.sh --sanitizers` and a `sanitizers` job in the CI: a build
  with the address and undefined behaviour sanitizers
  (`ECM_ENABLE_SANITIZERS`), on which the unit tests, the headless starts,
  the keyboard paths and the real scenarios run; a report fails the run.
  The detection of leaks is off for now.
- `tools/check-cpp.sh`, run by the `check` job of the CI, for the C++ files
  Emporium adds: clang-format with the KDE style, no compiler warning, no
  clang-tidy finding (`.clang-tidy`: bugprone, clang-analyzer, performance
  and some modernize checks). The files were formatted, and what the tools
  found was fixed: seven clang-tidy findings (conversions between integer
  types, a copy in a loop, a copy instead of a move, the size of an enum)
  and one warning of GCC about a lambda of `PackageAliases.h`. No change of
  behaviour.
- `tools/check.sh --coverage`, `tools/coverage.sh` and a `coverage` job in
  the CI: the line coverage of the C++ files Emporium adds (the tests
  themselves left out), measured with gcovr during the unit tests, the
  keyboard paths and the real scenarios, must not go below
  `tools/coverage-baseline.txt`, which only goes up. The QML is not
  measured.
- The CI renders the screenshots and `tools/screenshot-report.sh` writes a
  before and after report against the ones of `Main` (the pictures that
  changed only), kept as an artifact and linked in the summary of the job.
  The runs of `tools/check.sh` have no blinking cursor and, for the
  screenshots, a fixed hash seed, so that two runs give the same pictures;
  five pictures were rendered again for that (the cursor of the search
  field).
- The launcher and the metainfo file carry the translations of Discover for
  the texts they share (`tools/sync-upstream-l10n.py`).

### Fixed

- Installed page, as a list (lot 16, V1 audit): after the arrow keys chose a
  row, Tab went to the Remove button of another row, the first one the list
  had made, and Space removed that other application. Only the button of
  the current row is a Tab stop now; Shift+Tab goes back from it to the row.
  The tiles are unchanged.
- Privacy: the name, the summary, the author, the version and the licenses
  of an application, and the name of a source, are text of a catalogue or of
  a repository, written by whoever publishes there. Labels read them as
  rich text when they held a tag, and an image named by such a tag was
  fetched from the network without a click. They are now shown as they are
  written, on the cards, the lists, the page of an application and its
  dialogs, the Updates page and the Sources page (`SoukText.qml`). The long
  description keeps its list of allowed tags (`SoukDescription.qml`).
- Privacy: the list of changes of an update, on the Updates page and under
  "What's New" on the page of an application, is filtered like the long
  description (`SoukMarkup.qml`): an image its publisher names in it was
  fetched from the network when the line was opened (lot 17).
- About page in French: "les auteurs de KDE Discover" on the second copyright
  line, which stayed in English (lot 17).
- Removing an RPM that another installed package requires (Konsole, which
  `plasma-workspace` requires) asked the password, then failed with
  "Transaction failed:" and no reason: PackageKit 1.3.5 (dnf5) never removes
  the packages that depend on the one it is asked to remove. Emporium now
  asks PackageKit first which installed packages require the application;
  when there are some it starts nothing, asks no password and says "Konsole
  cannot be removed: plasma-workspace needs it. Nothing was removed." It
  never offers to remove those packages.
- Explore without Flathub showed cards named "firefox", "thunderbird",
  "gimp" and "krita": a package name in lower case, a grey icon, an English
  summary. An entry of the selection now only makes a card once a source
  describes it as an application; the cards come back, as "Firefox" and
  "Thunderbird", when Flathub is added.
- Sources without Flathub showed a line "-" with a greyed switch drawn as
  on: the placeholder the Flatpak backend lists while it has no repository.
  Rows without an identifier are no longer shown, on the simple page and in
  the advanced settings.
- Started without network, Emporium opened the window "Update Issue" for
  the refresh it forces at its start, which nobody had asked for, and the
  Updates page said "Up to date" although updates were known. That error is
  no longer shown in a window; the updates that were known stay listed; the
  Updates page says "Could not check for updates" instead of "Up to date"
  (above the list when there is one). A refresh that is asked for (F5,
  "Check for Updates") still shows its error.
- Page of the keyboard shortcuts: the arrow keys "move in a list or between
  the tiles of the Installed page" (it said "from tile to tile", which is
  not true on Explore); the line of F5 is translated ("Rafraîchir"; it
  stayed "Refresh"), and the key sequences are written in the language of
  the session ("Ctrl+Maj+," next to "Maj+Tab").
- French: a no-break space before ":" and ";" in the texts of Emporium, as
  in the catalogues of KDE (`tools/check-po.py` now refuses a plain one,
  and a string asked from a catalogue of KDE that does not have it).
- About page: in French its title is "À propos d'Emporium" and the label
  above the copyright lines "Droits d'auteur" (it said "Licence", twice on
  the page); the translators are listed again, as on the page of Kirigami
  Addons it replaces (in French, the French team of KDE; none in English);
  the first card, a text, is no longer a stop for the Tab key.
- Narrow window (480 pixels): in the Installed list a long name is cut
  instead of pushing the Remove button out of its row and of the window; on
  the page of an application the caption of a tile whose value takes two
  lines ("1,1 Mio (Plus 17 dépendances)") stays inside the tile.
- `tools/build-rpm.sh`: every build of a version had the same name and
  release, so `dnf install` of another build said "Nothing to do" and kept
  the one that was installed. A build of the tag `emporium-v<version>` has
  the release 1; any other build has `0.<date of the commit>.git<short
  sha>`, below 1 and growing from one commit to the next, so that `dnf
  install` of a newer build replaces an older one. To go back: `dnf
  downgrade` (or `dnf install`) with the file of the older build; the same
  build again: `dnf reinstall`.
- `tools/build-rpm.sh` no longer deletes `SOURCES` and `RPMS` of a
  directory it did not make (`EMPORIUM_RPM_DIR=~/rpmbuild`): it refuses a
  directory that is not empty and does not carry its marker.
- With Flathub Beta added after Flathub, the page of an application both
  have (GIMP) opened on Flathub Beta, and "Install" would have taken the
  beta (found in the acceptance test of 17 Dec.). A Flatpak remote named
  `<name>-beta` is now never placed before the remote named `<name>`
  (`FlatpakBetaOrder.h`): the page opens on Flathub, and Flathub Beta stays
  in the menu of the sources, chosen by hand only. An application installed
  from the beta is still shown from it; two remotes of different
  catalogues keep the order of the advanced settings.
- Sources page, the switch of a group of repositories ("Non-free software
  and codecs", the 32-bit switches, "Turn It Back On"): each repository now
  waits for the real end of its change, however long it lasts, instead of
  two minutes at most. Turning a repository on makes PackageKit download
  its lists, minutes on a slow network: the group stopped in the middle,
  the switch was left half on, and nothing said so. When a change really
  ends without going to its end (the password refused, the window closed,
  an error of PackageKit), the group stops there, its line says how far it
  went ("Stopped before the end: 1 of 4 repositories is on"), the switch
  shows the real state, and a new click goes on with the rest, in the same
  direction (a group stopped while turning off is turned off, no longer on).
  Seen in the CI (job `sanitizers`, 19 Dec.); scenarios `group-long-change`
  and `group-refused` of `tools/check-real.sh`, and a keyboard path.
- While the package lists are refreshed (the first start after more than an
  hour, F5, the hourly check, or a refresh another program started),
  Emporium no longer shows the window "Update Issue" with "Did not receive a
  reply", and the Installed page no longer says "Nothing found". PackageKit
  1.3.5 (dnf5), the version of Mageia 10, answers no call while it downloads
  the lists; the calls of Emporium now wait until it answers again, and
  what they bring shows then, without a gesture. At the start, the installed
  applications are read before the refresh begins, so the Installed page is
  filled at once. A gesture made during a refresh (Install, Remove, a page,
  a repository) waits for its end. The switch "Non-free software and codecs" no
  longer stops half way. A refresh that really fails (a repository that
  cannot be reached) is still shown. Seen in the owner's VM on 18 and 19
  Dec.; scenarios `first-launch`, `refresh-error`, `busy-at-start` and
  `group-slow` of `tools/check-real.sh`, with a repository served slowly.
- Firefox (an RPM of Mageia without AppStream metadata) is one entry, from
  Mageia and installed, right after Flathub is added: Emporium no longer
  has to be started again. The PackageKit backend compares the catalogs of
  the Flatpak remotes as soon as another backend says its contents
  changed.
- Updates page: opened while the backend was still adding applications
  (Explore loading its selection, a search), it said "Up to date" although
  an update was known, until "Refresh". The list is now read again when a
  backend says it has updates and the list has none of its own.
- One entry per application, from the preferred source, for every
  application (owner, 16 Dec.: Aisleriot, Solarus Launcher and 0 A.D. were
  listed from Mageia, or twice). Two causes. The identifiers an application
  provides (`<provides><id>`) were never read: Discover asks AppStream for
  the kind number 12, which is not "id" in AppStream 1.x; 55 applications
  that Mageia and Flathub name differently (FileZilla, Qt Creator,
  Hedgewars…) were listed twice. And a list only merged the entries its
  search found: a French word found the entry of Mageia alone; the list now
  asks the preferred source whether it has the same application.
- Page of an application: the button that says where the application comes
  from no longer hands the address of the logo of Flathub to the desktop
  style, which opened it as a file of the current directory ("qt.svg:
  Cannot open file '…/https:/dl.flathub.org/repo/logo.svg'", 24 times in
  the owner's log of 16 Dec.). It shows the icon of Flatpak; the entries of
  its menu keep the logo.
- Sources pages, "Add Source…" for Flatpak: as soon as the dialog closes, a
  line of the card says that the repository is being added, with a sign of
  work, until its own line comes. The line of a repository only comes once
  its catalog is downloaded, and nothing said so (owner, 16 Dec.: "it only
  shows after a restart" on the simple page; not reproduced on the bench,
  where the line came after 1 to 3 seconds).
- KColorChooser installed from Mageia showed the generic icon of a package
  (owner, 15 Dec.): the metainfo file of its RPM names no icon. An
  installed application whose metadata has no icon now shows the icon that
  its desktop file names. Scenario `installed-icon` of
  `tools/check-real.sh`, `DuplicateKeyTest`.
- The icon of Flathub, an address, was given as the name of an icon on the
  page of an application and looked for as a file of the current directory
  (owner's log, 15 Dec., dozens of lines). An address is now given as an
  address.
- A QML binding loop on the page of a plain package ("ColumnLayout: Binding
  loop detected for property "visible"", owner's log, 15 Dec.): the section
  of the links counted the buttons that were visible. From Discover.
- The question "Where to Install Flatpak Applications" always comes with
  "For me only (recommended)" chosen; it came back with the last answer
  (owner, 15 Dec.).
- The message about the settings and data a removed Flatpak left behind,
  and the other messages a source adds to the page of an application, are
  right under the header of the page, before the tiles; they were under the
  screenshots (owner, 15 Dec.).
- The rows of the search results, and of the list of a category, no longer
  stretch to the edge of a wide window: 50 grid units at most, centred
  (owner, 15 Dec.). The Installed page is not changed.
- Firefox had two pages (owner, Mageia 10, 15 Dec.): "Firefox" from Flathub,
  and "firefox", the bare package of Mageia, whose RPM has no AppStream
  metadata; the search did not say that it was installed. With Flathub
  added, the package of Mageia now takes the description of the
  application from the catalog of Flathub: one entry, marked as installed,
  one page with the choice of the source, Remove and Launch, as for
  KColorChooser. Same for the other lines "package:" of
  `emporium-same-applications.txt` (thunderbird, gimp, krita). Known
  limit: after Flathub is added, it takes a restart of Emporium.
  `DuplicateKeyTest`, `ForeignCatalogsTest`, and the scenario
  `installed-firefox` of `tools/check-real.sh`.
- Progress of an update of RPMs (owner, Mageia 10, 15 Dec.): the line of the
  tasks said "Tasks (0%)" from the start to the end. While PackageKit does
  not know the percentage (it says 101), the line now says "Tasks" and the
  bar moves without a value; a percentage is written once there is one. An
  installation no longer starts at a made-up 25 %: Discover showed 50 % for
  "not known". `ProgressPolicyTest`, and the scenario `rpm-update` of
  `tools/check-real.sh`, a real update of one package.
- Cancel while the password is asked (owner, Mageia 10, 15 Dec., twice): the
  password window stayed open, then packagekitd crashed. PackageKit 1.3.5
  ends a transaction that waits for polkit without withdrawing its
  question, and aborts when polkit answers. The Cancel button is now grey
  from the moment the request leaves until the password is given or
  refused: cancel in the password window instead. Same rule for the Cancel
  of the Updates page, which now also turns grey once dnf works, as the one
  of an application does since lot 12. `CancelPolicyTest`, and the scenario
  `rpm-cancel-password` of `tools/check-real.sh`, where polkit holds its
  answer for 8 seconds.
- Cancel during the removal or the installation of an RPM (owner, Mageia 10,
  12 Dec.): the click was accepted, rpm went on to the end, then the task was
  reported as cancelled. The dnf5 backend of PackageKit 1.3.5 ignores a
  cancel and never says that cancelling is no longer possible. The Cancel
  button is now off as soon as dnf works (it stays on during the first step,
  where stopping is real), and a task that PackageKit reports as cancelled
  although the packages were removed or installed is reported as done.
  From Discover: the Cancel button of an application did not follow the
  transaction at all (an assignment removed its binding); it does now, and
  it can be reached with the Tab key.
- The page of an application printed "Cannot read property 'isInstalled' of
  undefined" when one of its sources went away (after a Flatpak
  installation was cancelled).
- An application installed from a package that the AppStream catalog of the
  distribution does not list (kcolorchooser on Mageia 10) was not known as
  installed: only its Flatpak showed. The package that owns its metainfo
  file is now looked up with PackageKit, and the application appears as
  installed in the search, on its page and in Installed.
- When an application has two sources, lists now show the installed one,
  also when the preferred source is the other one.
- Explore: the cards of Firefox, Thunderbird, GIMP and Krita showed a
  package name and a generic icon when Flathub was added: the card took the
  bare package of the distribution instead of the application. A card now
  shows the application; a package without AppStream metadata gets the icon
  of the theme that has its name when there is one.
- Mageia: the comparison with urpmi's media did not see a Tainted or
  Nonfree medium written with its address instead of a mirror list. The
  media of the installation disc still do not count (urpmi never updates
  them), and the log now names them.
- Sources: the switch of a group of repositories ("Non-free software and
  codecs") moved before the work was over, in both directions. It now moves
  once, when the whole group has changed; a sign of work shows at the click,
  with the count ("2 of 4") next to the switch.
- Flatpak: a remote added, removed, enabled or disabled outside Emporium
  (`flatpak remote-add` in a terminal) was only seen at the next start. The
  remotes are now read again at every refresh and when Flatpak's
  installation changes on disk.
- From Discover: adding a Flatpak repository from a `.flatpakrepo` file on
  the disk did nothing (the answer was listened to after it had come); a
  repository added by the program was named by its comment ("Central
  repository of Flatpak applications") instead of its title ("Flathub")
  until the next start.
- From Discover: turning a Flatpak remote off and on again left Emporium
  without its applications until the next start (the two cases were
  swapped), and "Add Flathub" never came back once Flathub had been removed.
- `tools/check.sh` failed two keyboard paths in a French session (the
  category chips): the test looked for the English name of a category that
  is translated. It now compares with the translated name; all paths pass
  in French and in English.
- The page of an application did not know a package of the distribution
  that has no AppStream metadata: on Mageia 10 the page of Firefox only
  offered Flathub although the RPM was installed (owner, 10 Dec.).
  `emporium-same-applications.txt` can now name such a package
  (`org.mozilla.firefox = package:firefox`); the page then offers it and,
  when it is installed, says "Firefox is already installed from … (package
  firefox)" with a button to it. When another source that has its own
  metadata is the installed one, the page shows that source first. Checked
  with PackageKit's apt backend and a local Flatpak remote in an Ubuntu
  26.04 container; not on Mageia.
- A maximised window shrank when a dialog opened (for instance the question
  before a removal): `DiscoverObject::restore()` called `QWindow::show()`,
  which calls `showNormal()` on a desktop (qtbase v6.10.0, `qwindow.cpp`).
  Seen by the owner on Mageia 10 on 2026-12-08; the fix is not yet checked
  on that machine.
- Mageia 10: Explore said "Unable to load applications" and Installed stayed
  empty, in this program as in the Discover of Mageia. The cause is a missing
  package, `libdnf5-plugin-appstream`; `tools/build-mageia.sh deps` now
  installs it. The first attempt at a fix, a private copy of the catalogs
  (`RepoCatalogFallback`), was removed.
- First start: the applications appear as soon as PackageKit has downloaded
  the catalog, without restarting (the PackageKit backend loads the AppStream
  catalog again when it changes).
- Translated sessions: searching an installed application by name (for
  example "vlc" in French) found nothing. This change of the search of the
  PackageKit backend applies on every system.
- Updates published in the last 48 hours were not shown, while Mageia's
  applet (urpmi) showed them: PackageKit only downloads the package lists
  again when asked to force it. Emporium now forces the refresh at its start
  (at most once an hour) and when F5 or "Refresh" is used.
- From Discover 6.5.6: a cancelled transaction is no longer reported as done.
- An application available as a Mageia package and on Flathub was listed
  twice when the two catalogs name it differently (`org.gnome.Shotwell.desktop`
  and `org.gnome.Shotwell`, `pinta.desktop` and
  `com.github.PintaProject.Pinta`). It is now one entry, and its page offers
  both sources. The pairs that cannot be guessed are in
  `emporium-same-applications.txt`, a list distributions can edit.
- The preferred source is saved as soon as it is changed.
- A search typed from the page of an application opened from a list lost
  its text and showed "Nothing found".
- Emptying the search field after a global search goes back to Explore.
- A click on the tab of the current page (or its Alt shortcut) goes back to
  the top of that page; it did nothing while a category or an application
  was open.
- The Alt shortcuts of the tabs worked every other time.
- `--category` opens the same category page as the tiles, with its
  sub-category chips. The chips can be reached with the Tab key (they are
  after the list in the Tab order) and keep the current search.
- License tile: the licenses and the links to their texts are always
  reachable, with an explanation for the ones that are not free; a license
  whose kind the backend does not give is no longer shown as free.
- Tiles without details (age rating without OARS data) no longer open an
  empty dialog.
- The progress and the Cancel button of an installation are shown in the
  window footer once the header of the application page is scrolled away.
- The tabs no longer jump between header and footer when the label of the
  Updates tab changes.
- The featured banner can be opened from the keyboard.
- In every language Discover is translated into, the Installed and Updates
  tabs and the captions of the Version, Size and License tiles use the
  translations of Discover again; French keeps the wording of Emporium.

### Changed

- Licence (lot 16, V1 audit): the program as it is built, and its package,
  are announced under `GPL-3.0-only` (About page and `emporium --license`:
  "GPL v3"; `COPYING`, the `.spec`, the metainfo file, the README). They
  said "GPL v2" or `GPL-2.0-only OR GPL-3.0-only`, which does not hold for
  the binary: it contains `discover/PowerManagementInterface.cpp`
  (LGPL-3.0-or-later), which cannot be combined with code under version 2
  only. The source files keep their own licences.
- The About page and `emporium --help` say "A software center" (it was "An
  application explorer"), as the README, the metainfo file and the
  launcher; the copyright line names "the KDE Discover authors".
- Headers: `SoukUpdatesPage.qml`, `SoukSourcesPage.qml` and
  `SoukSourcesAdvancedPage.qml` name the authors of the files of Discover
  they are derived from and carry the licence of those files
  (GPL-2.0-or-later); `SoukInstalledDelegate.qml` and
  `SoukAddFlatpakRepoDialog.qml` name the authors of theirs;
  `SoukAboutPage.qml` names `AboutPage.qml` of Kirigami Addons 1.11.0 and
  its authors.
- README: real screenshots, taken in the owner's Mageia 10 VM by
  `tools/vm-acceptance.sh` and cropped on the window of Emporium
  (`docs/screenshots/readme/`), instead of the pictures of the test
  backend; the status and the features describe `Main` as it is.
  `tools/screenshot-report.sh` compares only the pictures at the top of
  `docs/screenshots/`, the ones `tools/check.sh` renders.
- The author shown is VertOurs, and only that name: the About page (author
  and copyright), the metainfo (`<developer>`), `COPYING`, `README.md`,
  `REUSE.toml`, the `Last-Translator` of `po/fr/emporium.po` and the
  copyright lines of the files written or changed for Emporium.
  `tools/check-copyright.sh`, run by `tools/check.sh`, checks it.
- Keyboard shortcuts: a page in the style of Preferences
  (`SoukShortcutsPage.qml`) instead of a small window: cards in the middle,
  one per group (tabs, search, window, lists and pages), the keys drawn as
  keys. Kept: the entry of the menu and Ctrl+Alt+,, every shortcut that was
  listed. Added: Ctrl+Q (Quit), which was never listed, and the keys that
  work in every list and page. Dropped: the dialog, with its Close button
  and Escape; `emporium --mode shortcuts` opens the page.
- Page of an application: a banner that stands out (the background tinted
  with the colour of the icon, as much as a text contrast of 4.5 to 1
  allows), the icon, the name and the author in the middle, and the Install
  or Remove button, Launch and the choice of the source at its right, one
  under the other, where Discover has them (under the name, over the width,
  on a narrow window); the content under it is in the middle, at most 50
  grid units wide. The description is formatted
  (`SoukDescription.qml`): room between paragraphs, items and lines, and
  the plain text of a package without metadata is put back into paragraphs
  and lists; pictures, tables and scripts in a description are left out.
  Kept: everything the page did.
- Installed page: the content is in the middle, at most 50 grid units wide
  (rows, section headers, tiles); on a narrow window it takes the width.
- Updates page (`SoukUpdatesPage.qml`, derived from `UpdatesPage.qml`): the
  content is in the middle, at most 50 grid units wide; the versions (old →
  new) are in a column at the right of the name, and under it on a narrow
  window; each row has the badge of its source, "RPM" or "Flatpak". Kept
  from `UpdatesPage.qml`: the sections, the tick boxes, "Update All" and
  "Update Selected", "Select All" and "Select None", the details of a row
  (change log, source, "More Information…"), the progress, Cancel, the
  error sheet, the states of the page. Dropped: nothing.
- The line of the tasks, at the bottom of the window: while the percentage
  is not known, a small sign turns next to "Tasks" and no bar is drawn; the
  bar comes with the first percentage. The bar without a value of Breeze
  (stripes over the whole width) read as a full bar (owner, 16 Dec.). Same
  in the list of tasks.
- Sources: Flathub is one switch (on: the remote is added, off: it is
  removed), with the Flatpak logo; the "Add Flathub" button is gone.
- Explore: the categories come first, the selection of the distribution
  after them (owner's request of 12 Dec.).
- About: "Based on KDE Discover 6.5.6" is shown at the top of the page,
  under the name of the program, and no longer only in the credits.
- The button that deletes the data left by a removed Flatpak application
  says "Delete" ("Supprimer") instead of "Delete settings and user data";
  the sentence above it says what is deleted.

- Sources page in plain words (owner, 10 Dec.). The main page has the
  Flatpak remotes with a "View Applications" button, "Mageia" as an
  information, one switch "Non-free software and codecs" (Nonfree, Tainted
  and their updates together), a "32-bit Software" section with two
  switches, one line "Hardware updates (firmware)" and "Advanced
  Settings…". A group that is partly on says so and one click aligns it;
  its repositories are changed one after the other. The names and
  descriptions are in one table, `SoukSourceLabels.qml`. The firmware card
  is titled "Hardware" instead of the name of the fwupd backend.
  From the first Sources page of Emporium (itself `SourcesPage.qml` of
  Discover):
  - kept: the messages of the backends, the confirmation dialogs, the
    actions of a backend ("Add Flathub"), one switch per source for a
    distribution the table does not know;
  - moved to "Advanced Settings…": one switch per repository, the buttons
    that change the priority of a source, "Add Source…", removing a source,
    the filter by the search field (typing on the main page now searches
    applications);
  - replaced: the "Show contents" arrow by the "View Applications" button,
    "Show all repositories" by "Advanced Settings…", the six named
    repositories of Mageia by the groups;
  - dropped: a repository that is on is no longer listed on the main page
    when it belongs to no group (the button of the advanced settings says
    how many such sources are on).
  Checked on the dummy backend and on the Flatpak and apt backends of an
  Ubuntu 26.04 container; not on the dnf5 backend of Mageia.
- Icon redrawn: the sign fills the square, without the bubbles, the post on
  the left edge and a larger panel (`docs/screenshots/icon-compare.png`).
- The links of the About page, the metainfo file and the README point to
  github.com/VertOurs/Emporium.
- The menu has "Preferences" (Ctrl+Shift+,: preferred source, reviews,
  updates), "Sources" (Flatpak remotes and repositories), "Keyboard
  Shortcuts" (Ctrl+Alt+,, a dialog listing them) and "About". They replace
  "Show Reviews" and "Settings", whose two tabs (General, Repositories)
  became the first two entries; the shortcut Ctrl+Shift+, now opens
  Preferences, and a search in Preferences no longer switches to the
  repositories. Owner's request, 8 Dec.
- The window title is "Emporium" alone, without the name of the page.
- Installed is in sections by type, as Updates: applications, add-ons
  (wallpapers, codecs…), application support (Flatpak runtimes), system
  software. Owner's request, 8 Dec.

- RPM progress never goes back within a transaction: the dnf5 backend
  reports 50 % then 0 at the start of a download (debug log of an install of
  KMines on the owner's machine).
- Flatpak: the progress bar is weighted by download size instead of giving
  each operation (runtime, extension, application) the same share. With the
  sizes of a real install of Pinta (8 operations), the bar now goes from 29
  to 78 % while the GNOME runtime downloads, instead of 75 to 87 %. Unit test
  `FlatpakProgressTest`; not yet seen on a real install.
- A running task always shows a sign of life: the frame of its bar from 0 %,
  a segment that slides while nothing is known, then a light that sweeps the
  filled part. On the Updates page the window footer now shows the overall
  progress ("Tasks"), whose bar moves (indeterminate) while nothing is known
  yet. The indicator is checked by `tools/tests/interactions.qml`; none of
  it was seen yet on the owner's machine.
- Compact header: when the window is too narrow for the search field and the
  tabs (the default size is), the search field folds into a button and the
  tabs stay at the top. Ctrl+F or the button shows the field in place of the
  tabs; Return, Escape, leaving the field or changing tab folds it again. The
  tabs move to the footer only under that. Keyboard path in
  `tools/tests/interactions.qml`; not yet seen on the owner's machine.
- Removing an RPM application no longer lists the libraries that go with it.
  The question comes only when other applications are removed too, names
  them (at most 10) and explains in plain words what happens to them. An
  installation that removes packages still asks the question of Discover.
  Unit test `RemovalConfirmationTest`; not yet seen on a real removal.
- New look of the Explore page: tiles and cards without outline, category
  tiles tinted with the colours of the colour scheme and symbolic icons,
  tabs as pills in the header. On a wide window the category tiles are
  spread over balanced rows and the application cards take the whole width,
  aligned with them.
- The application is Emporium (it was called Souk for a few days) and shares
  nothing with a Discover installed next to it: program `emporium`, desktop
  file, metainfo and icon `io.github.vertours.Emporium`, unique D-Bus name
  `io.github.vertours.emporium`, configuration in `emporiumrc`, cache in
  `~/.cache/emporium`. Both can run at the same time. The "apply updates at
  the next restart" setting of System Settings is still followed (read from
  `discoverrc`).
- Own About page: author, credits to KDE Discover, links to GitHub. The list
  of libraries and the avatars of the page of Kirigami Addons are gone.
- The settings module (`WITH_KCM`) and the notifier (`WITH_NOTIFIER`) are no
  longer built by default: the ones of the distribution stay in charge.
- The vendor file that sets the list of featured applications is looked up
  as `emporium/featuredurlrc` in the data directories, no longer as
  `/usr/share/discover/featuredurlrc`.

### Removed

- Sources page: the "View Applications" button of the line of Flathub
  (owner, 15 Dec.: useless). The other sources keep theirs.
- The Install button of the rows of search results and category lists: it
  installed from the preferred source without the choice of sources of the
  application page (owner's request, 2026-12-08). Return or a click on the
  row opens that page, as before; a running task still shows its progress
  in the row.
- From the home page of Discover: the featured banner, "Most Popular" (the
  most reviewed applications of the ODRS server), "Editor's Choice" (a list
  fetched from autoconfig.kde.org) and "Newly Published & Recently Updated".
  The selection replaces them. The two "Highest-Rated" rows are only shown
  while reviews are.
- Requests to autoconfig.kde.org: none any more.
- Usage statistics: the telemetry of Discover (KUserFeedback, sent to
  telemetry.kde.org) is never loaded.
- The handlers of `snap:` and `apt:` links: Emporium has no backend for them.
- The icons of Discover are no longer installed.

- Flatpak is the preferred source of a new installation: when an application
  exists as a Flatpak and as a Mageia package, the Flatpak is listed and
  installed by default. "Preferred Source", at the top of the settings,
  changes it.
- New settings page: the preferred source, then one switch per source
  (Flatpak remotes first, then the repositories of Mageia). Kept from the
  page of Discover: the messages of the backends, adding and removing a
  source, its priority, "Show contents", "Configure Updates…", the filter
  by the search field, the confirmation dialogs. Replaced: "Make Default" and
  "Default Source" by the preferred source. Dropped: the "Missing Backends"
  list (it offers the backend packages of Discover).
- Reviews and ratings are off by default: no stars, no reviews section, and
  no request to odrs.gnome.org until "Show Reviews" is turned on. The
  ratings then load at the next start.
- The settings have two tabs, "General" and "Repositories"; the main
  repositories of Mageia have a name and a description in plain words, the
  others are behind "Show all repositories".
- Application page: larger header, name and Install button.
- Application page on a narrow window: the Install, Launch and source
  buttons go under the name and take the width of the page; they were cut
  off at the right edge (seen on `docs/screenshots/application-narrow-*.png`).
- The menu has no "Refresh" entry: it was the same action as the "Refresh"
  button of the Updates page. F5 still refreshes from any page.
- The sidebar of Discover is gone: its search field is in the header, its
  categories are tiles on the Explore page, its other entries are tabs or
  menu items.
- Dropped with the sidebar: narrowing the results of a global search by
  category (Discover greyed the categories without results and filtered on a
  click). In Emporium, open the category first, then search in it; inside a
  category the sub-category chips keep the search. A category filter on the
  global results page may come later.
- The search field shows the search of the current page (for example after
  `--search`).

### Modified upstream files

Everything else in `libdiscover/`, the backends and the C++ of the
application is the code of Discover. The modified files, with the reason for
each, are listed in `docs/internal/STATE.md`, "Moving to a newer Discover",
table A; `tools/check.sh` fails when that table misses one.

### Unchanged

- The Installed, Settings (sources) and About pages, and the search
  results list (the Updates page: see "Changed", lot 14).
- Command line options, and the names of everything internal (plugins,
  libraries, QML modules).

[Unreleased]: https://github.com/VertOurs/Emporium/compare/v6.5.6...Main
