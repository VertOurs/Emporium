<!--
SPDX-FileCopyrightText: 2026 Souk contributors
SPDX-License-Identifier: CC0-1.0
-->

# State of the project

## Reprise (resume here)

- Branch: `claude/discover-gnome-kde-interface-1nclwu`, based on the tag
  `v6.5.5` of KDE Discover. Never work on `main`.
- Status: milestones J0 to J5 done. The interface builds, passes
  `tools/check.sh --screenshots` in a Mageia 10 container (Qt 6.10, KF 6.22)
  and `tools/build-mageia.sh build` works there with the PackageKit, Flatpak,
  KNewStuff and fwupd backends.
- Not done: any test on a real Plasma session with real backends. Nothing
  has been installed, removed or updated through Souk yet.
- Next action: on the Mageia 10 machine, run `tools/build-mageia.sh deps`,
  then `tools/build-mageia.sh`, and go through `docs/TESTING.md`.
- To check a change: `tools/check.sh --screenshots`, then look at the files
  in `docs/screenshots/`.

## What exists

| Milestone | Content |
|---|---|
| J0 | `tools/check.sh`, `tools/screenshots.qml`, `DESIGN.md` |
| J1 | Window: `SoukWindow`, `SoukHeader`, `SoukFooter`, `SoukDrawerStub` |
| J2 | Explore: `SoukBrowsingPage`, `SoukFeaturedBanner`, `SoukTileGrid`, `SoukCategoryTile`, `SoukAppRow`, `SoukCategoryPage` |
| J3 | Application page: `SoukApplicationPage`, `SoukInfoTile` |
| J4 | French catalogue `po/fr/souk.po` |
| J5 | Screenshots, `tools/build-mageia.sh`, `docs/TESTING.md`, `CHANGELOG.md` |

Only the last commit of the branch was run through `tools/check.sh`; the
intermediate commits were not built one by one.

## Not tested

- Install, remove, update with PackageKit and Flatpak; firmware updates.
- Plasma add-ons: the "Customize Plasma" tiles rely on the root categories of
  the KNewStuff backend ("Plasma Addons", "Application Addons"). The names
  were read in the sources, but the section was never seen with real data.
- Explore with a real catalogue (many categories, long names, five banner
  slides), touch input, right-to-left languages, other colour schemes than
  Breeze and Breeze Dark, screen readers.
- Languages other than French and English: the new strings are English there.

## Known limits

- `appiumtests/` are the upstream tests; they look for the sidebar and were
  not adapted.
- `DiscoverWindow.qml`, `DiscoverDrawer.qml`, `BrowsingPage.qml` and
  `ApplicationPage.qml` are still shipped but no longer used. They are kept
  untouched so that upstream merges stay trivial.
- Flatpak permissions are not a tile: the backend provides them as a block,
  shown under the tiles as in Discover.
- The program is still called Discover (`plasma-discover`,
  `org.kde.discover`): renaming needs C++ and desktop files, out of scope.

## Things that cost time (do not rediscover)

- On Mageia, Qt logs to the journal when stderr is not a terminal:
  `QT_FORCE_STDERR_LOGGING=1` is required to see QML errors in a log.
- `plasma-discover --test file.qml` uses `~/.qttest/` instead of the XDG
  directories, and its exit code is the number of QML warnings.
- The desktop style sets a padding on each side of a `QQC2.Control`:
  `padding: 0` alone does not remove it.
- Binding `Layout.preferredWidth` of the children to the width of their
  `GridLayout` is unreliable; `SoukTileGrid` uses a `Grid` positioner.
- QML files are compiled into the binary (`resources.qrc`): rebuild after
  every QML change, and list every new file there.
- The warnings ignored by `tools/check.sh` (`KNOWN_WARNINGS`) were all
  reproduced on an unmodified Discover 6.5.5 before being listed.

## Moving to a newer Discover

1. Merge or rebase onto the new tag; conflicts can only come from
   `resources.qrc`, `qml/qmldir`, `qml/Navigation.qml`, `DiscoverObject.cpp`.
2. `git diff <old tag> <new tag> -- discover/qml/DiscoverWindow.qml
   discover/qml/ApplicationPage.qml discover/qml/BrowsingPage.qml` and port
   what changed to `SoukWindow.qml`, `SoukApplicationPage.qml`,
   `SoukBrowsingPage.qml`.
3. Set `SOUK_UPSTREAM_BASE` (default in `tools/check.sh`) to the new tag and
   run `tools/check.sh --screenshots`.
