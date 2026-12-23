<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Emporium: design

Emporium is a software center: a fork of KDE Discover (base: tag `v6.5.6`)
with another QML interface. The layout follows GNOME Software; the look stays 100 % KDE
(Kirigami, Breeze, `Kirigami.Theme` and `Kirigami.Units` only, no hard-coded
colour or size). The engine (`libdiscover/`, the backends) and the C++ of the
application are the ones of Discover, changed where Mageia or the interface
needs it: every changed file is in `docs/internal/STATE.md` ("Moving to a
newer Discover", table A), with the reason. What Emporium adds to the engine is
in files of its own, called from one line in the file of KDE.

## Pages

| Page | File | Notes |
|---|---|---|
| Window | `SoukWindow.qml` (new) | Header: search, tabs Explore / Installed / Updates / Plasma, menu. On a window that is not wide enough for the search field and the tabs, the search field folds into a button (Ctrl+F or the button shows it in place of the tabs, Escape brings them back); the tabs move to the footer only when the window is narrow. Tasks progress in the footer. |
| Explore | `SoukBrowsingPage.qml` (new) | Category tiles, then the selection of the distribution (`SoukSelection.qml`, data in `discover/data/selection-mageia.txt`), and two rated rows while reviews are shown. |
| Plasma | `SoukPlasmaPage.qml` (new) | Tiles of the add-on categories (KNewStuff). |
| Application | `SoukApplicationPage.qml` (new) | A banner tinted with the colour of the icon: icon, name and author in the middle; Install or Remove, Launch and the source at the right (under the name on a narrow window). Then info tiles, screenshots, the formatted description (`SoukDescription.qml`), reviews while they are shown, links. "What's New" is in the page and never shows, as in Discover (`ROADMAP.md`, V1.x). |
| Category | `SoukCategoryPage.qml` (new) | `ApplicationsListPage.qml` plus sub-category chips. |
| Search | `ApplicationsListPage.qml` (upstream, modified) | Rows at most 50 grid units wide, in the middle; no Install button on a row (`ApplicationDelegate.qml`, modified). |
| Installed | `SoukInstalledPage.qml` (new) | `ApplicationsListPage.qml` in sections by type, as a list (`SoukInstalledDelegate.qml`) or as tiles (`SoukInstalledTile.qml`): badge RPM or Flatpak, Remove button. |
| Updates | `SoukUpdatesPage.qml` (new, from `UpdatesPage.qml`) | Rows in the middle, with the badge of the source and the versions in a column. Firmware (fwupd) updates show up here. |
| Preferences | `SoukPreferencesPage.qml` (new) | Preferred source, reviews, updates. Opened from the menu. |
| Keyboard Shortcuts | `SoukShortcutsPage.qml` (new) | Cards by group, the keys drawn as keys (`SoukKeys.qml`). Ctrl+Alt+, or the menu; `--mode shortcuts`. |
| Sources | `SoukSourcesPage.qml`, `SoukSourcesAdvancedPage.qml` (new) | See "Sources" below. Same models as the upstream `SourcesPage.qml`. Opened from the menu. |
| About | `SoukAboutPage.qml` (new) | The `KAboutData` of the application, without the list of libraries. Opened from the menu. |

## GNOME Software element to Kirigami equivalent

Every component below was checked in the Kirigami 6.22 `qmldir` shipped by
Mageia 10. The KDE HIG (develop.kde.org/hig, "Layout and navigation") asks for
a navigation tab bar for five destinations or fewer, above the content on a
wide window and below it on a narrow one, and for a hamburger menu
(`application-menu` icon) for global actions: this is what the window does.

| GNOME Software | Emporium | Data source |
|---|---|---|
| View switcher in the header bar | pill buttons in `SoukHeader.qml` on a wide window, `Kirigami.NavigationTabBar` in the footer on a narrow one | `ResourcesModel.updatesCount` |
| Search button | `Kirigami.SearchField` (upstream `SearchField.qml`), Ctrl+F and type-to-search kept | `Navigation.openApplicationList()` |
| Primary menu | `QQC2.ToolButton` + `QQC2.Menu` | upstream top-level actions |
| Featured carousel | none: a grid of cards, `SoukSelection.qml` | `FeaturedModel.selection`, one `ResourcesProxyModel` per application |
| Category tiles | `SoukCategoryTile.qml` in a `Grid` with balanced rows (`SoukTileGrid.qml`) | `CategoryModel.rootCategories` |
| (sub-categories: sidebar in Discover) | `Kirigami.Chip` above the list | `Category.subcategories` |
| App rows | `Kirigami.Heading` + a `Grid` of `SoukAppCard.qml` (`SoukAppRow.qml`) | `OdrsAppsModel`, `ResourcesProxyModel` |
| (none) | "Customize Plasma" tiles | sub-categories of the KNS root categories |
| App header | `Kirigami.Icon`, `Kirigami.Heading`, upstream `InstallApplicationButton`, `QQC2.Button` + `QQC2.Menu` for the source | `AbstractResource` |
| Screenshots | upstream `CarouselInlineView` | `ScreenshotsModel` |
| Info tiles | `Kirigami.AbstractCard` in a `GridLayout` | `sizeDescription`, `licenses`, `contentRatingMinimumAge`, `versionString` |
| Reviews | upstream `ReviewsStats`, `ReviewsPage` | `ReviewsModel` |
| Progress | upstream `ProgressView` in the window footer | `TransactionModel` |

Choices imposed by the sources:

- `Kirigami.CardsGridView` does not exist in Kirigami 6; `CardsLayout` and
  `AbstractCard` are used instead (as upstream Discover does).
- Text that comes from a catalogue or a repository is plain text
  (`SoukText.qml`); the long description and the list of changes keep a list of
  allowed tags (`SoukMarkup.qml`), without images.
- Permissions are not a property of `AbstractResource`. The Flatpak backend
  provides them as a QML block (`bottomObjects`), shown at the end of the
  page, after "External Links", as in Discover.
- Firmware has no page of its own in Discover: it is part of Updates.

## Sources

Rule: an ordinary user understands every line of the main page; everything
else is one click away, in "Advanced Settings…".

- The main page shows groups, not repositories. A group is a line of the
  table `SoukSourceLabels.qml` and gathers the sources whose identifiers
  match its pattern. A repository and its updates are always in the same
  group, and so are Nonfree and Tainted: the page offers no way to have one
  without the other.
- Three kinds of lines: an information (the distribution itself, always
  on), a switch for a group, and one switch per source for what has no
  group (Flatpak remotes; the repositories of a distribution the table does
  not know).
- The table is the only place where a source gets a name: no backend is
  changed, and a distribution adapts Emporium by editing one QML file.
- The advanced page is the list Discover had, with a name, a sentence and
  the technical name for each source.
- A group is applied one repository at a time, so that polkit asks once
  (`docs/POLKIT.md`).

- A group that stops before its end (password refused, an error of
  PackageKit) says how far it went on its own line, and the next click goes on.
- Flathub is one line of its own, a switch that adds or removes the remote;
  "Add Source…" adds any other Flatpak repository.

Left for later:

- a refresh of the lists after a group is turned off;
- names for the 32-bit repositories of other architectures;
- the table read from a data file at run time, as the selection and the
  list of applications known under two names are, instead of a QML file
  compiled into the program (`ROADMAP.md`, V2).

## Look

The surfaces of the Explore page have no outline and no shadow; they differ
from the page by their fill only, with corners of twice
`Kirigami.Units.cornerRadius`.

- Category tiles: the page background tinted with one of five colours of the
  colour scheme (highlight, positive, neutral, visited link, negative), in
  turn, and the symbolic Breeze icon of the category drawn in that colour.
- Application cards: the background of views (white in Breeze).
- The banner of the page of an application: the same background tinted with the
  main colour of the icon, as much as a text contrast of 4.5 to 1 allows.
- Hover and press strengthen the tint; keyboard focus draws a ring in
  `Kirigami.Theme.focusColor`.
- Grids take the whole content width. Category tiles are spread over
  balanced rows; application cards use the same number of columns in every
  group, so that the columns line up down the page, and only full rows are
  shown.
- The window header keeps the colour of toolbars: the pages made from upstream
  lists (Installed, Updates) draw their own toolbar right under it, in that
  colour.
- Lists and pages of text are in the middle, at most 50 grid units wide.

Every colour comes from `Kirigami.Theme`, mixed with
`Kirigami.ColorUtils.tintWithAlpha`: other colour schemes keep working.

## Rules that keep upstream merges cheap

- New files are named `Souk*.qml` and live next to the upstream ones.
- An upstream file is edited only when a new file cannot do it, a few lines
  each. In `discover/qml` nine of them are: `AddonsView.qml`,
  `ApplicationDelegate.qml`, `ApplicationsListPage.qml`,
  `DiscoverInlineMessage.qml`, `InstallApplicationButton.qml`,
  `Navigation.qml`, `ProgressView.qml`, `ReviewDialog.qml` and
  `TransactionProgressIndicator.qml` (`git diff --name-only --diff-filter=M
  v6.5.6 -- 'discover/qml/*.qml'`, 23 Dec. 2026).
- No new logic in a file of KDE under `libdiscover/`: it goes into a new file
  (rule 17 of `CLAUDE.md`).
- `SoukWindow.qml` keeps the contract the C++ side expects from
  `DiscoverWindow.qml`: `currentTopLevel`, the `top…Comp` properties (the
  `--mode` values), `leftPage`, `describeSources`, the ids used by upstream
  pages (`window`, `refreshAction`, `feedbackLoader`…) and a `globalDrawer`
  stub (`SoukDrawerStub.qml`).
- Several `Souk*.qml` files started from upstream files or copy parts of
  them. The list, and the procedure to follow when moving to a newer
  Discover, are in `docs/internal/STATE.md` ("Moving to a newer Discover").
- Strings: a string that exists in the catalogues of Discover is requested
  with `i18n()` and its exact upstream text, so that it stays translated in
  every language. A string of Emporium uses `i18nd("emporium", …)` and is
  translated in `po/fr/emporium.po` (French only). Five labels do both: the
  wording of Emporium where it is translated, the label of Discover
  elsewhere (`ownOrUpstream()` in `SoukWindow.qml`, `caption()` in
  `SoukApplicationPage.qml`).
