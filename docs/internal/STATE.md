<!--
SPDX-FileCopyrightText: 2026 Souk contributors
SPDX-License-Identifier: CC0-1.0
-->

# State of the project

## Reprise (resume here)

- Branch: `claude/elegant-faraday-nlmvyz`. It continues
  `claude/discover-gnome-kde-interface-1nclwu` (same commits, plus the ones
  made since) and is based on the tag `v6.5.5` of KDE Discover. Never work on
  `master`: it is the upstream development branch and needs a Qt that Mageia
  10 does not have.
- Scope: Souk manages RPM packages (through PackageKit) and Flatpak.
  AppImage comes later.
- Status: milestones J0 to J5 done, first test on a real Mageia 10 Plasma
  session done on 2026-12-07 (see below). The empty Explore and Installed
  pages found by that test are fixed and the fix was checked in a Mageia 10
  container with the real PackageKit backend, then on the real machine.
- Since then: search fix, own identity (the program is `souk`, see
  "Identity"), new look of the Explore page (lead 1 below). All of it was
  confirmed by the tester on the real Mageia 10 machine on 2026-12-07, see
  "Third round" below.
- Not done: installing, removing or updating anything through Souk; Flatpak
  with a real remote; an icon for Souk; the look of the pages reused from
  Discover.
- Next action: none pending. The next real test is to install, remove and
  update one application through Souk (`docs/TESTING.md`).
- To check a change: `tools/check.sh --screenshots`, then look at the files
  in `docs/screenshots/`.

## Test on a real Mageia 10 session (2026-12-07)

Feedback of the tester:

1. Souk starts and Explore shows software: the logic of GNOME Software
   (Explore, Installed, Updates) is there.
2. The Installed and Updates tabs stay empty, as if they were not connected
   to the backends.
3. The look is a bit dated (maybe Breeze).

What the screenshots of that test show, beyond the feedback: Explore says
"Unable to load applications" above the category tiles, "All Applications"
says "Nothing found", and the Plasma add-ons (KNewStuff) are listed
normally. So the network works and the tabs are wired; it is the PackageKit
backend that knows no application at all.

### Cause

Reproduced in a `mageia:10` container (packagekit 1.3.5, appstream 1.1.1,
libdnf5 5.4.0, discover 6.5.5):

- The PackageKit backend of Discover only knows the applications of the
  AppStream catalog of the system. Applications that merely ship a metainfo
  file are skipped, because nothing says which package they belong to.
- Mageia publishes that catalog in the metadata of its repositories
  (`appstream` and `appstream-icons` in `repomd.xml`) and PackageKit
  downloads it into `/var/cache/PackageKit/10/metadata/<repo>/repodata/`.
- Installing it into `/var/cache/swcatalog` is the job of libdnf5, and the
  libdnf5 of Mageia 10 is built without AppStream support. `appstreamcli
  status` reports `Catalog XML: 0`.
- Result: no application, so nothing in Explore and nothing in Installed.
  The Discover of Mageia (`/usr/bin/plasma-discover`) shows exactly the same
  empty Installed page: it is not a regression of Souk.
- Updates is not affected. In the container it listed the 5 pending RPM
  updates before and after the fix. "Up to date" on the test machine most
  likely meant that the machine was up to date; this could not be verified
  from here.

### Fix

`libdiscover/backends/PackageKitBackend/RepoCatalogFallback.{h,cpp}`: when
the system has no AppStream catalog at all, the PackageKit backend gives
AppStream the catalogs found in PackageKit's cache, through a private
directory (`~/.cache/souk/packagekit-swcatalog`: links to the XML files,
icons extracted once per archive). The pool is loaded again when PackageKit
downloads new metadata (first start, new repository). Nothing changes on a
system that has a catalog, so the day Mageia fixes libdnf5 the code simply
stops being used.

Checked in the container: Installed goes from "Nothing found" to 22 items,
Explore lists applications with their icons, Updates still lists 5 updates;
same result when PackageKit's cache is empty at start. Unit test:
`repocatalogfallbacktest`, run by `tools/check.sh`.

Limits of the fix:

- Mageia's catalog is small (about 1000 applications for `core`) and only
  the enabled repositories PackageKit has refreshed are used. An installed
  application that is not in the catalog is still not listed in Installed.
- The first start after a change of the `core` catalog extracts about 1600
  icons in the main thread: around half a second in the container.
- The real fix belongs to Mageia (libdnf5 built with AppStream). Not
  reported to them yet.

### Second round of feedback (same day, with the fix)

On the real machine: Explore shows the banner and the rows, Installed lists
75 applications, the sources are listed, Updates says "Up to date" (the
machine is up to date; updating was not exercised). Lead 1 below was chosen
for the look, and the tiles look badly arranged on a maximised window.

Questions raised, with the answers found:

- Nothing goes through urpmi: Souk talks to PackageKit, whose only backend
  on Mageia 10 is dnf5 (`libpk_backend_dnf5.so`). The sources listed in
  Souk are the dnf repositories (`/etc/yum.repos.d`), which are configured
  separately from the urpmi media: a medium enabled only in urpmi is not
  seen.
- Steam is not found: it is in the `nonfree` repository
  (`com.valvesoftware.Steam.desktop`, package `steam`). It appears once
  "Mageia 10 - x86_64 - Nonfree" is ticked in the settings and the list was
  refreshed. Checked on the mirror, then confirmed on the machine.
- Searching "vlc" found nothing although VLC is on the Explore page: fixed.
  An installed application is returned twice with the catalog fallback (the
  catalog entry, and its own metainfo file, which has no package); in a
  French session the translated metainfo scored higher, was kept and then
  dropped. Reproduced and fixed in the container with `LANG=fr_FR.UTF-8`.
  Kdenlive was found because it was not installed.

### Third round (same day): everything confirmed on the real machine

The tester went through a checklist on the Mageia 10 machine and reported
that every item passes:

- identity: title bar and About page say Souk, Souk and Discover run side by
  side in two windows, Souk starts with its own default settings;
- Explore: tinted tiles without outline, pill tabs, three rows of four
  categories and aligned application cards on a maximised window, tabs at
  the bottom on a narrow window, readable in a dark colour scheme;
- search: "vlc", "kdenlive" and another installed application are found;
- Steam is found once the Nonfree repository is ticked and the list
  refreshed;
- Installed still lists the applications, Updates shows no error, category
  tiles and application pages open.

### Leads for a more modern look (lead 1 done)

Why it looks dated: the tiles and cards are white boxes with a grey outline,
the category icons are the full-colour Breeze `applications-*` icons, all
the Plasma add-on tiles have the same icon, and the header is a grey toolbar
with boxed tabs.

1. Recommended: restyle Souk's own components only (`SoukCategoryTile`,
   `SoukAppRow`, `SoukHeader`, `SoukTileGrid`). Tiles without outline, larger
   radius, a tinted background per category with a symbolic icon, more
   spacing, a header that takes the colour of the page with pill-shaped
   tabs. Kirigami primitives and theme colours only, so light, dark and
   other colour schemes keep working. No C++, no new dependency.
   Done on the same day, see "Look" in `DESIGN.md`: `SoukCategoryTile`,
   `SoukTileGrid`, `SoukAppRow`, the new `SoukAppCard` (it replaces the
   upstream `GridApplicationDelegate` on the Explore page), the banner and
   the tabs of `SoukHeader`. The badly arranged tiles of a maximised window
   came from the application rows: narrow cards centred in the page, not
   aligned with the category tiles, with cut names. Checked on screenshots
   only (dummy data in light, dark and narrow; real catalog at 936 and 1920
   pixels wide in the container), then confirmed on the real machine. The header
   kept its colour, see `DESIGN.md`. The pages reused from Discover
   (Installed, Updates, search results, category list) still have the
   outlined cards of Discover.
2. Alternative: make Explore richer instead of restyling it: a list of
   featured applications chosen for Mageia (`featuredurlrc`, see
   `README.md`) so that the banner always shows, with screenshots in it.
   More visible, but a list to maintain; whether the default KDE list matches
   the identifiers of Mageia's catalog was not checked.

## What exists

| Milestone | Content |
|---|---|
| J0 | `tools/check.sh`, `tools/screenshots.qml`, `DESIGN.md` |
| J1 | Window: `SoukWindow`, `SoukHeader`, `SoukFooter`, `SoukDrawerStub` |
| J2 | Explore: `SoukBrowsingPage`, `SoukFeaturedBanner`, `SoukTileGrid`, `SoukCategoryTile`, `SoukAppRow`, `SoukCategoryPage` |
| J3 | Application page: `SoukApplicationPage`, `SoukInfoTile` |
| J4 | French catalogue `po/fr/souk.po` |
| J5 | Screenshots, `tools/build-mageia.sh`, `docs/TESTING.md`, `CHANGELOG.md` |
| J6 | Catalog fallback for Mageia (`RepoCatalogFallback`), own identity, look of the Explore page (`SoukAppCard`) |

Only the last commit of the branch was run through `tools/check.sh`; the
intermediate commits were not built one by one.

## Not tested

- Install, remove, update with PackageKit and Flatpak; firmware updates.
- Flatpak with a real remote and installed applications: the backend loads,
  but the container had no remote.
- Plasma add-ons: the "Customize Plasma" tiles rely on the root categories of
  the KNewStuff backend ("Plasma Addons", "Application Addons"). The names
  were read in the sources, but the section was never seen with real data.
- Explore with a real catalogue (many categories, long names, five banner
  slides), touch input, right-to-left languages, other colour schemes than
  Breeze and Breeze Dark, screen readers.
- Languages other than French and English: the new strings are English there.

## Identity

Souk shares nothing with the Discover installed next to it:

| | Souk | Discover |
|---|---|---|
| Program | `souk` | `plasma-discover` |
| Displayed name | Souk (window title, About) | Discover |
| Desktop file, Wayland application id, metainfo | `io.github.vertours.Souk` | `org.kde.discover` |
| Unique D-Bus name | `io.github.vertours.souk` | `org.kde.discover` |
| Configuration | `~/.config/soukrc`, `~/.local/state/soukstaterc` | `discoverrc`, `discoverstaterc` |
| Cache and data | `~/.cache/souk`, `~/.local/share/souk` | `~/.cache/discover`… |

How: three lines of `KAboutData` in `discover/main.cpp` (component name
`souk`, organisation domain `vertours.github.io`, desktop file name), the
`OUTPUT_NAME` of the program and the names of the installed desktop and
metainfo files in `discover/CMakeLists.txt`. KDBusService builds the D-Bus
name from the reversed domain and the lower-case component name, hence
`…souk` and not `…Souk`. `tools/check.sh` checks all of it (step
"Identity").

Kept on purpose, so that upstream merges stay simple: the names of the
CMake targets, the plugins, the libraries, the QML modules
(`org.kde.discover*`), the translation domain `plasma-discover` (it is what
keeps the upstream strings translated) and the D-Bus signal
`org.kde.discover.NotifyNotifier`, a broadcast that tells the system tray
notifier to refresh; no name is owned for it.

Update settings: the only one the application reads is `UseOfflineUpdates`
(apply the updates at the next restart), set in System Settings, Software
Update, which writes it to `discoverrc`. Souk reads it from `discoverrc`
explicitly (one line in `libdiscover/resources/ResourcesUpdatesModel.cpp`).
Simplest choice: there is one update policy per machine, System Settings and
the notifier of the distribution only know `discoverrc`, and Souk needs
neither a settings page of its own nor a copy to keep in sync. Souk never
writes to that file. Everything else Souk stores (sorting, default source,
Flatpak sources, accepted licences, window size) is in `soukrc`.

Files left behind by the versions that were still called Discover:
`~/.cache/discover/packagekit-swcatalog` can be removed.

## Known limits

- `appiumtests/` are the upstream tests; they look for the sidebar and were
  not adapted.
- `DiscoverWindow.qml`, `DiscoverDrawer.qml`, `BrowsingPage.qml` and
  `ApplicationPage.qml` are still shipped but no longer used. They are kept
  untouched so that upstream merges stay trivial.
- Flatpak permissions are not a tile: the backend provides them as a block,
  shown under the tiles as in Discover.
- Souk has no icon of its own: it uses `plasmadiscover`, which comes with the
  Discover of the distribution.
- Souk cannot be installed into `/usr` next to Discover yet: the internal
  files (libraries in `lib64/plasma-discover`, plugins in `plugins/discover`,
  `share/libdiscover`, the metainfo of the backends) keep their upstream
  names and paths on purpose. A private prefix, as `tools/build-mageia.sh`
  does, is required.
- Strings of Discover that name it ("Open Discover in a said mode…") are
  kept: changing them would lose their translations.
- The notifier of Mageia (system tray) starts Discover, not Souk, when its
  notification is clicked: the notifier is not built by Souk.

## Things that cost time (do not rediscover)

- On Mageia, Qt logs to the journal when stderr is not a terminal:
  `QT_FORCE_STDERR_LOGGING=1` is required to see QML errors in a log.
- `souk --test file.qml` uses `~/.qttest/` instead of the XDG
  directories, and its exit code is the number of QML warnings.
- The desktop style sets a padding on each side of a `QQC2.Control`:
  `padding: 0` alone does not remove it.
- Binding `Layout.preferredWidth` of the children to the width of their
  `GridLayout` is unreliable; `SoukTileGrid` uses a `Grid` positioner.
- QML files are compiled into the binary (`resources.qrc`): rebuild after
  every QML change, and list every new file there.
- The warnings ignored by `tools/check.sh` (`KNOWN_WARNINGS`) were all
  reproduced on an unmodified Discover 6.5.5 before being listed.
- The real PackageKit backend can be run without a Mageia machine: in a
  privileged `mageia:10` container, start `dbus-daemon --system --fork`,
  `/usr/lib/polkit-1/polkitd` and `/usr/libexec/packagekitd` by hand, then
  Souk under `Xvfb` with `QT_QPA_PLATFORM=xcb` and take the screenshot with
  ImageMagick's `import -window root`. There is no `pkcon` on Mageia.
- An empty Explore or Installed page says nothing about the interface:
  compare with `/usr/bin/plasma-discover` and run `appstreamcli status`
  first.
- Mageia's catalog is in the old appstream-builder format: its icons are
  named `64x64/name.png`, which AppStream 1.x looks up as
  `<origin>/64x64/64x64/name.png` and silently drops when missing.
  `RepoCatalogFallback` creates a `<size>/<size>` link for that.
- `tools/check.sh` needs the tag `v6.5.5` locally: `git fetch origin tag
  v6.5.5` in a shallow clone.
- `tools/check.sh --screenshots` rewrites every PNG even when nothing
  changed (fonts differ between machines): `git checkout docs/screenshots`
  unless the interface was changed on purpose.

## Moving to a newer Discover

1. Merge or rebase onto the new tag; conflicts can only come from
   `resources.qrc`, `qml/qmldir`, `qml/Navigation.qml`, `DiscoverObject.cpp`
   and, in C++ and CMake:
   - identity: `discover/main.cpp` (the `KAboutData` block),
     `discover/CMakeLists.txt` (`OUTPUT_NAME`, desktop and metainfo files);
   - update setting read from `discoverrc`:
     `libdiscover/resources/ResourcesUpdatesModel.cpp` (one line);
   - catalog fallback and search: `PackageKitBackend.{h,cpp}`, its
     `CMakeLists.txt` and `libdiscover/appstream/AppStreamConcurrentPool.cpp`.

   `discover/org.kde.discover.desktop.cmake` and
   `discover/org.kde.discover.appdata.xml` are no longer installed but kept
   untouched: upstream changes them at every translation sync.
2. `git diff <old tag> <new tag> -- discover/qml/DiscoverWindow.qml
   discover/qml/ApplicationPage.qml discover/qml/BrowsingPage.qml` and port
   what changed to `SoukWindow.qml`, `SoukApplicationPage.qml`,
   `SoukBrowsingPage.qml`.
3. Set `SOUK_UPSTREAM_BASE` (default in `tools/check.sh`) to the new tag and
   run `tools/check.sh --screenshots`.
