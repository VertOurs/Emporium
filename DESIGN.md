<!--
SPDX-FileCopyrightText: 2026 Souk contributors
SPDX-License-Identifier: CC0-1.0
-->

# Souk: design

Souk is a fork of KDE Discover (base: tag `v6.5.5`) that only replaces the QML
interface. The layout follows GNOME Software; the look stays 100 % KDE
(Kirigami, Breeze, `Kirigami.Theme` and `Kirigami.Units` only, no hard-coded
colour or size). `libdiscover/`, the backends and the C++ are left alone,
with the few exceptions listed in `docs/internal/STATE.md` ("Moving to a
newer Discover").

## Pages

| Page | File | Notes |
|---|---|---|
| Window | `SoukWindow.qml` (new) | Header: search, tabs Explore / Installed / Updates, menu. Tabs move to the footer when the window is narrow. Tasks progress in the footer. |
| Explore | `SoukBrowsingPage.qml` (new) | Featured banner, category tiles, app rows, "Customize Plasma" tiles. |
| Application | `SoukApplicationPage.qml` (new) | Large header with Install, Launch and the source, info tiles, screenshots, description, what's new, reviews, links. |
| Category | `SoukCategoryPage.qml` (new) | Upstream `ApplicationsListPage.qml` plus sub-category chips. |
| Search | `ApplicationsListPage.qml` (upstream) | Reused as is. |
| Installed | `InstalledPage.qml` (upstream) | Reused as is. |
| Updates | `UpdatesPage.qml` (upstream) | Reused as is. Firmware (fwupd) updates show up here. |
| Sources and settings | `SourcesPage.qml` (upstream) | Reused as is, opened from the menu. |
| About | `AboutPage.qml` (upstream) | Reused as is, opened from the menu. |

## GNOME Software element to Kirigami equivalent

Every component below was checked in the Kirigami 6.22 `qmldir` shipped by
Mageia 10. The KDE HIG (develop.kde.org/hig, "Layout and navigation") asks for
a navigation tab bar for five destinations or fewer, above the content on a
wide window and below it on a narrow one, and for a hamburger menu
(`application-menu` icon) for global actions: this is what the window does.

| GNOME Software | Souk | Data source |
|---|---|---|
| View switcher in the header bar | `Kirigami.NavigationTabBar` | `ResourcesModel.updatesCount` |
| Search button | `Kirigami.SearchField` (upstream `SearchField.qml`), Ctrl+F and type-to-search kept | `Navigation.openApplicationList()` |
| Primary menu | `QQC2.ToolButton` + `QQC2.Menu` | upstream top-level actions |
| Featured carousel | `QQC2.SwipeView` + `QQC2.PageIndicator` in a `Kirigami.AbstractCard` | `FeaturedModel` |
| Category tiles | `Kirigami.AbstractCard` in a `Grid` (`SoukTileGrid.qml`) | `CategoryModel.rootCategories` |
| (sub-categories: sidebar in Discover) | `Kirigami.Chip` above the list | `Category.subcategories` |
| App rows | `Kirigami.Heading` + `Kirigami.CardsLayout` + upstream `GridApplicationDelegate` | `OdrsAppsModel`, `ResourcesProxyModel` |
| (none) | "Customize Plasma" tiles | sub-categories of the KNS root categories |
| App header | `Kirigami.Icon`, `Kirigami.Heading`, upstream `InstallApplicationButton`, `QQC2.Button` + `QQC2.Menu` for the source | `AbstractResource` |
| Screenshots | upstream `CarouselInlineView` | `ScreenshotsModel` |
| Info tiles | `Kirigami.AbstractCard` in a `GridLayout` | `sizeDescription`, `licenses`, `contentRatingMinimumAge`, `versionString` |
| Reviews | upstream `ReviewsStats`, `ReviewsPage` | `ReviewsModel` |
| Progress | upstream `ProgressView` in the window footer | `TransactionModel` |

Differences from the brief, imposed by the sources:

- `Kirigami.CardsGridView` does not exist in Kirigami 6; `CardsLayout` and
  `AbstractCard` are used instead (as upstream Discover does).
- Permissions are not a property of `AbstractResource`. The Flatpak backend
  provides them as a QML block (`bottomObjects`), shown below the tiles.
- Firmware has no page of its own in Discover: it is part of Updates.

## Rules that keep upstream merges cheap

- New files are named `Souk*.qml` and live next to the upstream ones.
- For the interface, only four upstream files are edited, a few lines each: `resources.qrc`,
  `qml/qmldir`, `DiscoverObject.cpp` (window type name) and
  `qml/Navigation.qml` (window type, application page URL).
- `SoukWindow.qml` keeps the contract the C++ side expects from
  `DiscoverWindow.qml`: `currentTopLevel`, the `top…Comp` properties (the
  `--mode` values), `leftPage`, `describeSources`, the ids used by upstream
  pages (`window`, `refreshAction`, `feedbackLoader`…) and a `globalDrawer`
  stub (`SoukDrawerStub.qml`).
- `SoukWindow.qml` and `SoukApplicationPage.qml` started from
  `DiscoverWindow.qml` and `ApplicationPage.qml`. When moving to a newer
  Discover, diff those two upstream files between the tags and port the changes.
- Strings: upstream strings are reused verbatim with `i18n()` so they stay
  translated. New strings use `i18nd("souk", …)`; the French catalogue is
  `po/fr/souk.po`.
