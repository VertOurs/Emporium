<!--
SPDX-FileCopyrightText: 2026 Raphaël Perrin
SPDX-License-Identifier: CC0-1.0
-->

# Manual tests on Mageia 10

The automatic check (`tools/check.sh`) only proves that the interface loads
without QML errors on a fake catalogue. Everything below needs a real Plasma
session and real backends, and has to be done by hand.

## Setup

```sh
tools/build-mageia.sh deps    # once, asks for the root password
tools/build-mageia.sh         # build, then start Emporium
```

Emporium is installed in `build-mageia/prefix`; the Discover of Mageia is left
untouched, and both can run at the same time. To see QML
warnings, start it from a terminal with `QT_FORCE_STDERR_LOGGING=1
tools/build-mageia.sh run`.

## Checklist

Do it once in Breeze and once in Breeze Dark (System Settings, Colors).

Window

- [ ] The title bar and the About page say Emporium; starting Emporium while Discover
      is open gives a second window, not the one of Discover.
- [ ] Three tabs at the top: Explore, Installed, Updates. No sidebar.
- [ ] Narrow the window: the tabs move to the bottom, the search field stays.
- [ ] Menu button (top right): Refresh, Settings, About all work.
- [ ] Ctrl+F focuses the search field; typing on a page starts a search.

Explore

- [ ] "Categories" tiles and rows of applications appear. If the page
      says "Unable to load applications", run `rpm -q libdnf5-plugin-appstream`
      (it must be installed, `tools/build-mageia.sh deps` does it) and
      `appstreamcli status`: `Catalog XML: 0` means the catalog is not there
      yet; `systemctl restart packagekit`, then press F5 and wait a minute.
- [ ] A click on a banner slide or a card opens the application page.
- [ ] A category tile opens the category; sub-category chips filter further.
- [ ] "Customize Plasma" shows the kinds of Plasma add-ons (see below).

Search

- [ ] Search "firefox" from Explore: results appear, the back button returns.
- [ ] Clear the search field: back to Explore.
- [ ] Search inside Installed only filters the installed applications.

Install, remove (pick a small application, e.g. `kcalc`)

- [ ] The application page shows the header, the Install button, the tiles
      (version, size, license, age rating), screenshots and reviews.
- [ ] Install: password prompt, progress shown, the button becomes Remove,
      Launch appears and starts the application.
- [ ] The application is listed in Installed, next to the RPM applications
      that were already there (the page must not be empty).
- [ ] Remove: the button comes back to Install.
- [ ] An application available as RPM and as Flatpak: the source button under
      Install lists both, and switching changes the page.
- [ ] License tile: a click explains the license. Age rating tile: same.

Updates

- [ ] The tab shows the number of updates; the page lists them.
- [ ] Untick one update, "Update Selected" only installs the others.
- [ ] "Update All" runs to the end; progress is visible on every tab.
- [ ] Firmware updates (if the machine has any) are listed here too.

Plasma add-ons (KNewStuff)

- [ ] Explore, "Customize Plasma": open "Plasma Widgets" (or another kind).
- [ ] Install one widget, check that it shows up in "Add Widgets…" on the
      desktop, then remove it from Emporium.

Sources

- [ ] Menu, Settings: the RPM media and the Flatpak remotes are listed.
- [ ] Untick then tick a source again; add Flathub if it is missing.

Command line (same options as Discover)

- [ ] `tools/build-mageia.sh run --mode update` opens Updates.
- [ ] `tools/build-mageia.sh run --search kate` opens the results.
- [ ] `tools/build-mageia.sh run --application appstream://org.kde.kate` opens the
      page of Kate.

Report each failure with the page, the steps and the terminal output.
