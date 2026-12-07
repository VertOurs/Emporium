<!--
SPDX-FileCopyrightText: 2026 Souk contributors
SPDX-License-Identifier: CC0-1.0
-->

# Changelog

Changes of Souk compared to KDE Discover. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## Unreleased

Base: KDE Discover `v6.5.5`.

### Added

- New main window: Explore, Installed and Updates tabs at the top
  (`Kirigami.NavigationTabBar`), search field in the header, application menu
  with Refresh, Settings and About. On a narrow window the tabs move to the
  bottom.
- New Explore page: banner of featured applications, grid of category tiles,
  rows of applications, "Customize Plasma" tiles for the Plasma add-ons.
- Category page with sub-category chips.
- New application page layout: large header with the Install, Launch and
  source buttons, then tiles for version, size, license and age rating.
- French translation of the new strings (`po/fr/souk.po`).
- `tools/check.sh`: build, unit tests, qmllint, headless start of every page, screenshots
  in Breeze light and dark (`docs/screenshots/`).
- `tools/build-mageia.sh`: build and run on Mageia 10 in a private prefix.
- `DESIGN.md`, `docs/TESTING.md`, `docs/internal/STATE.md`.

### Fixed

- Mageia 10: Explore said "Unable to load applications" and Installed stayed
  empty, in Souk as in the Discover of Mageia. The system has no AppStream
  catalog there (it is downloaded but never installed), so the PackageKit
  backend knew no application. It now reads the catalogs from PackageKit's
  cache when the system has none (`RepoCatalogFallback`).
- Mageia 10, translated sessions: searching an installed application by name
  (for example "vlc" in French) found nothing.

### Changed

- New look of the Explore page: tiles and cards without outline, category
  tiles tinted with the colours of the colour scheme and symbolic icons,
  tabs as pills in the header. On a wide window the category tiles are
  spread over balanced rows and the application cards take the whole width,
  aligned with them.
- The application is now Souk and no longer shares anything with a Discover
  installed next to it: program `souk`, desktop file and metainfo
  `io.github.vertours.Souk`, unique D-Bus name `io.github.vertours.souk`,
  configuration in `soukrc`, cache in `~/.cache/souk`. Both can run at the
  same time. The "apply updates at the next restart" setting of System
  Settings is still followed (read from `discoverrc`).

- The sidebar of Discover is gone: its search field is in the header, its
  categories are tiles on the Explore page, its other entries are tabs or
  menu items.
- The search field shows the search of the current page (for example after
  `--search`).

### Unchanged

- `libdiscover/`, the backends and all C++ logic, except one line of
  `DiscoverObject.cpp` that names the new window type and the catalog
  fallback of the PackageKit backend described under "Fixed".
- The Installed, Updates, Settings (sources) and About pages, and the search
  results list.
- Command line options, and the names of everything internal (plugins,
  libraries, QML modules).
