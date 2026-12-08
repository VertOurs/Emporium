<!--
SPDX-FileCopyrightText: 2026 Souk contributors
SPDX-License-Identifier: CC0-1.0
-->

# External review 2/4: real runs and parity with Discover

## 1. Header

- Axis: real runs of Souk next to the original Discover 6.5.5, parity of
  functions, measurements.
- Branch examined: `claude/elegant-faraday-nlmvyz` (named active in
  `docs/internal/STATE.md`, "Reprise"), commit `3aaf10ff` (v6.5.5-11).
  Reference: tag `v6.5.5` (git worktree), plus Mageia's own
  `discover-6.5.5-4.1.mga10`.
- Date: 2026-12-07.
- Test bench: one `mageia:10` container (Qt 6.10, KF 6.22, PackageKit 1.3.5
  with the dnf5 backend, AppStream 1.1.1). Both programs built with the
  recipe of `tools/build-mageia.sh`, run as an unprivileged user under Xvfb +
  openbox, driven with xdotool, with a real system D-Bus, polkitd and
  packagekitd. Two data states: (a) Mageia as it is (no system AppStream
  catalog: Souk uses `RepoCatalogFallback`, Discover lists nothing) and
  (b) the same catalog installed in `/var/cache/swcatalog`, so that both
  programs see the same data. About 120 screenshots were taken; none is
  committed.
- Certainty words: **verified** = I ran it and saw it; **read** = seen in the
  source only; **hypothesis** = not proven.

## 2. Findings

| ID | Severity | Area | File:line | Title | Certainty | Effort | Already known |
|---|---|---|---|---|---|---|---|
| RUN-01 | High | Explore, first start | `discover/qml/SoukBrowsingPage.qml:46,111`; `libdiscover/backends/PackageKitBackend/PackageKitBackend.cpp:413-424` | First start with an empty PackageKit cache: Explore says "Unable to load applications" until Souk is restarted; Refresh does not help | verified (3 runs) | M | no (STATE.md:81-83 says the opposite) |
| RUN-02 | High | Search | `discover/qml/SoukHeader.qml:43-49,88-99` | A search typed from an application page opened from a list is lost: empty "Search / Nothing found" page | verified (5 runs) | S | no |
| RUN-03 | High | Search, parity | `discover/qml/SoukCategoryPage.qml:52`; `CHANGELOG.md:56-58` | Narrowing search results by category is gone and not documented; a chip drops the current search | verified | M | no |
| RUN-04 | Medium | Navigation | `discover/qml/TopLevelPageData.qml:23-27` | Clicking the Explore (or Installed) tab does nothing while a category or application page is open on it | verified | S | no |
| RUN-05 | Medium | Application page | `discover/qml/SoukApplicationPage.qml:481-487` | License links are unreachable as soon as one license of the application is not recognised as free | verified | S | no |
| RUN-06 | Medium | Documentation | `docs/TESTING.md:41-42,49,50,88`; `discover/qml/SoukHeader.qml:92-95` | Four statements of the manual checklist are false; the "back to Explore" code never runs | verified | S | no |
| RUN-07 | Low | CLI | `discover/qml/Navigation.qml:37-40` | `--category Games` opens the list without the sub-category chips | verified | S | no |
| RUN-08 | Low | Application page | `discover/qml/SoukApplicationPage.qml:498-499` | Age Rating tile opens an empty "Content Rating" dialog when there is no detail | verified | S | no |
| RUN-09 | Low | Window | `discover/qml/SoukWindow.qml:37` | Window title stays "Explore" inside a category (Discover shows "Games") | verified | S | no |
| RUN-10 | Low | CLI, narrow window | `discover/qml/SoukWindow.qml:31,91` | `--mode search` on a narrow window shows two search fields | verified | S | no |
| RUN-11 | Low | Narrow window | `discover/qml/SoukApplicationPage.qml` (header buttons) | At 480 px the Remove/Launch buttons of the application header are cut on the right | verified (French) | S | no |
| RUN-12 | Low | Menu | `discover/qml/SoukHeader.qml` (menu button) | "Menu" tooltip stays on screen after the menu closes; 2 "QML Shortcut: Only binding to one of multiple key bindings" warnings at each opening | verified | S | no |
| RUN-13 | Low | Documentation | `CHANGELOG.md:17-18` | CHANGELOG says the top tabs are `Kirigami.NavigationTabBar`; they are custom pills (DESIGN.md:39 is right) | verified | S | no |
| RUN-14 | Low | Updates tab, parity | `discover/qml/SoukWindow.qml:103-114` | The state icon of the Updates entry (refresh in progress, "important") has no equivalent | read + screenshots | S | no |
| RUN-15 | Low | Keyboard | `discover/qml/SoukTileGrid.qml`, `SoukAppRow.qml` | Arrow keys do not move between tiles or cards on Explore; only Tab does | verified | M | no |

Count: 3 High, 3 Medium, 9 Low. No Critical.

## 3. Detail

### RUN-01 (High) First start: Explore stays on "Unable to load applications"

- Problem: on Mageia as it is (no system catalog), with an empty
  `/var/cache/PackageKit` and a fresh home, Explore shows the placeholder
  "Unable to load applications / Please verify Internet connectivity" above
  the category tiles, and keeps it for the whole session. During the first
  seconds the explanation is "The PackageKit background service stopped
  unexpectedly.<nl/></nl/>Please <link url='https://bugs.mageia.org/'>…" with
  the raw markup (that part is upstream, see section 4). Menu → Refresh does
  not change it. Only quitting and starting Souk again shows the rows.
- Why it matters: this is the very first screen of a new user, the message
  blames the network while everything else works, and
  `docs/internal/STATE.md:81-83` states "same result when PackageKit's cache
  is empty at start" as checked. `docs/TESTING.md:41-42` offers "menu,
  Refresh" as the cure, which does not work.
- Evidence (verified, 3 runs):
  `pkill -x packagekitd; rm -rf /var/cache/PackageKit ~/.cache ~/.config ~/.local`,
  start `souk --backends packagekit-backend,flatpak-backend,kns-backend`.
  After 60 s, 75 s and 120 s: placeholder still shown, while the tab says
  "Updates (27)", Installed lists 46 items, `souk --category Games` lists 171
  items, and both `/var/cache/PackageKit/10/metadata/{mageia,updates}-x86_64-*`
  and `~/.cache/souk/packagekit-swcatalog/xml/*.xml.gz` exist. Explore →
  Installed → Explore, Games → Explore and menu → Refresh (+45 s) do not
  remove it. A restart on the same home shows "Highest-Rated Games" and
  "Highest-Rated Developer Tools".
- Cause (read): the placeholder is shown when no row model has a count
  (`SoukBrowsingPage.qml:46,111`). `reloadIfRepoCatalogsChanged()`
  (`PackageKitBackend.cpp:413-424`) reloads the backend once the catalogs
  arrive, but the `ResourcesProxyModel` of the rows created at start are not
  queried again (their triggers are `backendsChanged`, `backendDataChanged`:
  `ResourcesProxyModel.cpp:101-104`); a list created after the reload is
  correct.
- Limit of the proof: in this sandbox the hosts of the featured list and of
  the ratings are blocked, so the banner and "Most Popular" could not fill in
  either. On an open network one of them might fill in and hide the
  placeholder (hypothesis); the two category rows would still be missing.
- Suggested fix: after the reload triggered by the fallback, make the backend
  announce new content so that existing models search again (and test that
  case in `tools/check.sh` or by hand before writing "checked" in STATE.md).

### RUN-02 (High) Search from an application page loses the text

- Problem: open an application from a list (search results, a category or
  Installed), type a new search in the header field and press Enter: Souk
  shows a page titled "Search" with "Nothing found" and an empty field.
- Why it matters: searching again from the page of an application is the
  most common second step of a search; the user sees "Nothing found" for a
  word that has results. Discover keeps the text and searches.
- Evidence (verified): search "vlc" → open the result → type "kcalc" Enter →
  window title "Search", empty list, empty field (same with
  kcalc→vlc). Category Games → first application → "kcalc" Enter: same.
  Installed → first application → "kcalc" Enter: same. From an application
  opened from an Explore card the same search works ("Search: kcalc - 1
  item"). Discover 6.5.5 with the same catalog: the text is kept and the
  search runs.
- Cause (read): the handler calls `Navigation.clearStack()` then reads
  `currentSearchText` (`SoukHeader.qml:96-98`). While the stack empties, the
  list page under the application becomes the current page for an instant,
  `onSearchTargetChanged` (`SoukHeader.qml:43-49`) copies its search into the
  field and then, when the stack is empty, resets it to "".
- Suggested fix: copy `currentSearchText` into a local constant before
  `clearStack()`, or ignore `onSearchTargetChanged` while the stack is being
  cleared.

### RUN-03 (High) Narrowing a search by category is lost, and not documented

- Problem: in Discover, after a search, the sidebar greys the categories
  without results and a click on another one narrows the results. Souk has no
  equivalent on the results page of a global search. Inside a category, a
  click on a chip opens the sub-category and drops the search.
- Why it matters: lost function that `CHANGELOG.md:56-58` does not mention
  ("its categories are tiles on the Explore page"). Rated High by the rule of
  this review (function lost without the documentation saying so). A detour
  exists: open the category first, then search ("Search in 'Games'…").
- Evidence (verified): Discover, search "player": 106 items; click
  Multimedia in the sidebar: 37 items, the other categories greyed. Souk,
  same search: list only, no filter. Souk, Games → search "chess" (4 items)
  → chip "Board Games": title "Board Games - 19 items", field empty
  (`SoukCategoryPage.qml:52` pushes the page with the category only).
- Suggested fix: pass `search: page.search` when a chip is clicked and show
  the chips of the root categories on the global results page; or document
  the loss in CHANGELOG.md.

### RUN-04 (Medium) The current tab does nothing when a page is stacked on it

- Problem: with a category or an application open from Explore, the Explore
  tab is shown as current and clicking it does nothing. Same for Installed.
- Why it matters: a tab is expected to bring back its page; the only ways
  back are the arrow and Alt+Left. In Discover a category is not stacked on
  Home, so "Home" always leaves it; for an application opened from Home the
  same upstream code is a no-op too (read).
- Evidence (verified): Explore → Games tile → click on the Explore tab: still
  "Games - 171 items". `TopLevelPageData.qml:23-27` only acts when
  `currentTopLevel` differs.
- Suggested fix: when the tab is already current and the stack is deeper than
  one page, pop back to the first page.

### RUN-05 (Medium) License links unreachable for mixed licenses

- Problem: when one license of an application is not recognised as free, the
  License tile only opens the generic "License Information" text; the links
  to the license texts are no longer reachable.
- Why it matters: Discover shows each license as its own link. Function
  partly lost without notice.
- Evidence (verified): `souk --application appstream://org.kde.tellico.desktop`
  (license `GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL`):
  the tile is orange, a click opens "License Information" only. Discover
  6.5.5 on the same application: "Licenses: GPL-2.0 ↗, GPL-3.0-only ↗" as
  links. Cave 9 (all licenses recognised) opens the "All Licenses" sheet with
  links in Souk. Code: `SoukApplicationPage.qml:481-487`.
- Suggested fix: always open the list of licenses, and open the explanation
  from the non-free entries of that list.

### RUN-06 (Medium) False statements in docs/TESTING.md

- Problem and evidence (all verified):
  - line 49, "Search "firefox" from Explore: results appear, the back button
    returns": the results page of a global search has no back button (same in
    Discover).
  - line 50, "Clear the search field: back to Explore": Souk shows "Search /
    Nothing found" with no tab selected, with the X button and with the
    keyboard. Discover does the same (section 4, U4). The branch written for
    it (`SoukHeader.qml:92-95`, "Leaving the global search results: back to
    Explore") never runs.
  - line 88, `--application appstream://org.kde.kate`: Error page "could not
    be found"; on Mageia the id is `org.kde.kate.desktop`, which works.
  - lines 41-42, "needs one successful refresh (menu, Refresh)": see RUN-01,
    a restart is needed.
- Why it matters: this checklist is the acceptance test of the project; a
  tester following it reports four failures that the document calls normal
  behaviour.
- Suggested fix: correct the four lines after fixing RUN-01, and either fix
  or remove the dead branch.

### RUN-07 to RUN-15 (Low)

- RUN-07: `souk --category Games` shows "Games - 171 items" without chips;
  the Games tile shows ten chips. `Navigation.openCategory`
  (`Navigation.qml:37-40`) opens `ApplicationsListPage`, not
  `SoukCategoryPage`. Fix: open the same page as the tiles.
- RUN-08: Tellico, Age Rating "Everyone": the tile opens a dialog with the
  title only. `hasDetails` is false but `onClicked` opens the dialog anyway
  (`SoukApplicationPage.qml:498-499`). Fix: do nothing without details.
- RUN-09: `title: leftPage?.title` (`SoukWindow.qml:37`) follows the first
  page of the stack; Discover shows the category there because the category
  is its first page. Fix: use the title of the current list page.
- RUN-10: `souk --mode search` then a 480 px window: one field in the header,
  one in the page. Fix: hide the field of `SearchPage.qml` in Souk or map the
  mode to a focus of the header field.
- RUN-11: 480 px wide, French, installed application: "Supprimer" and
  "Lancer" run under the scrollbar. Fix: let the buttons shrink or wrap under
  the title.
- RUN-12: after opening the menu, the "Menu" tooltip remains drawn until the
  pointer moves; log: `desktop/MenuItem.qml:84:13: QML Shortcut: Only binding
  to one of multiple key bindings associated with 64/1` (twice per opening;
  not present in Discover's log). Fix: hide the tooltip while the menu is
  open; give the menu items a single key sequence.
- RUN-13: `CHANGELOG.md:17-18` against `SoukFooter.qml:46` (the only
  `NavigationTabBar`) and `CHANGELOG.md` "tabs as pills in the header".
- RUN-14: `DiscoverDrawer.qml:135` (v6.5.5) sets `stateIconName` to
  `view-refresh` while updates are fetched and `emblem-important` when there
  are some; the Souk tab only has the count. Seen on screenshots: orange "!"
  in Discover, nothing in Souk.
- RUN-15: Tab reaches every tab, tile and card and Enter opens them; focus
  comes back to the tile after Alt+Left. Left/Right/Down do nothing in the
  grids. Not compared with Discover's Home page.

## 4. Upstream

Present in Discover 6.5.5 too; listed because Mageia triggers them or Souk
documents them otherwise.

- U1 (verified, both): with PackageKit unreachable, Updates says "Up to date"
  and Installed "Nothing found"; only a generic "Update Issue" dialog tells
  something is wrong.
- U2 (verified, both): the PackageKit failure message is shown with raw
  markup: "…stopped unexpectedly.<nl/></nl/>Please <link url=…>".
- U3 (verified, both): a generic "Update Issue" dialog at each start when the
  fwupd metadata host cannot be reached (avoided in the runs with
  `--backends`).
- U4 (verified, both): clearing the search field after a global search leaves
  "Search / Nothing found" instead of going home.
- U5 (verified in Souk, read for Discover: same C++):
  `appstream://org.kde.kate` is not found because Mageia's catalog ids end in
  `.desktop`.
- U6 (verified in Souk, read for Discover): `--mode bogus` is ignored without
  a message; `--listmodes` prints nothing when an instance is already
  running (it prints the six modes otherwise, same list in both).
- U7 (verified): Discover logs `DiscoverDrawer.qml:195: TypeError: Passing
  incompatible arguments to C++ functions` (168 times in one tour). Gone in
  Souk with the drawer.
- U8 (verified, both): binding loops of `ReviewsPage` and `AddonsView` on the
  application page, and of Kirigami's `OverlaySheet`.
- U9 (verified, both): no confirmation before removing an RPM application.
- U10 (seen once, not reproduced): packagekitd crashed at its very first
  start in the container and was started again by D-Bus.
- U11 (known, CHANGELOG): without the fallback, Discover lists no application
  on Mageia 10 ("Unable to load applications").

## 5. Seen outside my scope

- `README.md` is still Discover's (KDE support and bug links).
- About page: "Souk 6.5.5", copyright of the Plasma Development Team only.
- KUserFeedback state is created under `UserFeedback.io.github.vertours.souk`.
- `--help` still says "Open Discover in a said mode" (known, STATE.md).
- `SoukBrowsingPage.qml:50-51` finds the add-on categories by translated
  name (read; translation-dependent).
- `discover/autotests/toplevels.qml` and the appium tests still target the
  sidebar (appium part known).
- `ki18n_install(po)` installs `kcm_updates.mo` and
  `plasma-discover-notifier.mo` in the private prefix although neither is
  built.

## 6. Root causes

- States that only exist over time (first start, catalog arriving later,
  stack being cleared) are not exercised: `tools/check.sh` runs on a fake,
  already loaded catalog. Rule: "a claim 'checked' in STATE.md names the
  command and the starting state; anything that depends on timing is checked
  on the real backend from an empty cache".
- The search field moved from a drawer that always acted on the first page to
  a header that follows the current page, without a list of the
  combinations (page under the application, category, tab). Rule: "when an
  upstream handler is rewritten, list its cases in a table (page type ×
  action) and try each one in Souk and in Discover before the commit".
- Parity was thought of as pages, not as functions of the sidebar. Rule:
  "every upstream element that is removed gets one line in CHANGELOG.md:
  kept (where), or dropped (why)".
- The manual checklist was written from the intent, not from a run. Rule:
  "a line enters docs/TESTING.md only after it was executed once; the commit
  says on which state".

## 7. Questions for the owner

- RUN-03: is narrowing a search by category wanted in Souk (chips on the
  results page), or is "category first, then search" the accepted model, to
  be written in the CHANGELOG?
- RUN-04: should a click on the current tab go back to the top of that tab?
- U4: when the search field is cleared, should Souk go back to Explore (what
  TESTING.md says) or keep Discover's behaviour?
- U9: is removing without confirmation acceptable for Souk?
- Should Souk's Explore page show something other than "verify Internet
  connectivity" when the catalog is simply not there yet?

## 8. Coverage

Examined (verified unless noted), Souk and Discover 6.5.5:

- Build of both from source in the same container (about 2 min each);
  `tools/check.sh --screenshots`: "All checks passed" (unit test, qmllint on
  15 files, 6 headless modes, identity, light and dark screenshots).
- Start, Explore, global search, search in a category, categories and chips,
  application page, Installed, Updates, Settings (sources), About, menu.
- RPM: remove and install `kcalc` from the page and from the list button,
  both programs; install of a local file (`--local-filename`, xkill) in Souk;
  update of one selected package (crypto-policies) in Souk. All confirmed
  with `rpm -q`.
- Flatpak: install and removal of a test application from a local remote,
  both programs, confirmed with `flatpak list`.
- Start without network (Souk works from its cache), with PackageKit
  stopped, without catalog (state a), with an empty PackageKit cache.
- Narrow window (480 and 320 px), Breeze Dark, French (`fr_FR.UTF-8`: the new
  strings are translated; "kcalc" found while installed), keyboard only.
- Souk and Mageia's Discover running in the same session: two windows, D-Bus
  names `io.github.vertours.souk` and `org.kde.discover`.
- CLI: `--mode` (6 values), `--search`, `--category`, `--mime`,
  `--application`, `--local-filename`, `--backends`, `--listbackends`,
  `--listmodes`, `--version`, `--help`.

Measurements (state b, same catalog, 5 runs each, 1280x800 window):

| | Souk | Discover 6.5.5 |
|---|---|---|
| Process start to first visible window | 0.53 to 0.68 s (mean 0.60) | 0.50 to 0.62 s (mean 0.57) |
| RSS after 20 s idle | 352 to 356 MiB | 355 to 357 MiB |
| PSS after 20 s idle | 296 to 301 MiB | 300 to 304 MiB |
| CPU time after 20 s | 2.9 to 3.3 s | 2.7 to 3.3 s |
| QML warnings at idle | 0 | 0 |
| QML warnings over a tour of all pages | none from a Souk file except the binding loops inherited from `ApplicationPage.qml` and RUN-12 | same binding loops, plus 168 TypeErrors of U7 |

Souk in state a (fallback catalog, 3 runs): window after 0.55 to 0.66 s, RSS
353 to 354 MiB, PSS 298 MiB. The tours were not strictly identical in both
programs, so the tour line compares kinds of warnings, not counts.

Not examined, and why:

- Featured banner, "Most Popular", ratings and writing a review: hosts
  `autoconfig.kde.org` and `odrs.gnome.org` refused by the sandbox proxy.
- Flathub, `.flatpakref` files, an application offered both as RPM and
  Flatpak (source selector): `dl.flathub.org` refused.
- Plasma add-ons (KNewStuff): `api.kde-look.org` refused; only the
  "Plasma Widgets" tile appeared and its list could not load.
- Firmware: no hardware and `cdn.fwupd.org` not resolvable.
- Launch: fails in both programs in the container ("applications.menu" not
  found): no desktop session.
- Password prompt: a polkit rule allowed everything for the test user.
- Offline updates (`UseOfflineUpdates` read from `discoverrc`): read only
  (`ResourcesUpdatesModel.cpp`); needs a reboot to be proven.
- `--headless-update` and "Update All" on the real backend, distribution
  upgrade, `--feedback`: not run (would rewrite the test system; no time).
- Notifier and KCM: not built by `tools/build-mageia.sh` (known).
- URL and file handlers registered by the desktop files: read only (the
  four desktop files are installed with the same MIME types as Discover's);
  a private prefix is not seen by the session.
- Wayland, a real Plasma session, HiDPI, screen reader, touch.

Parity table:

| Function | Discover 6.5.5 | Souk | How to reach it in Souk |
|---|---|---|---|
| Home page | sidebar "Home" | yes | Explore tab |
| Featured applications | Home | not testable here | banner on Explore |
| Categories | sidebar tree | yes | tiles on Explore |
| Sub-categories | sidebar, second level | yes | chips on the category page (not with `--category`, RUN-07) |
| Global search | field of the sidebar | yes | header field, Ctrl+F, typing on a page |
| Search inside a category | yes | yes | open the category, then type |
| Narrow search results by category | sidebar | **no** (RUN-03) | none |
| Search from an application page | yes | **broken** from pages opened from a list (RUN-02) | header field |
| Application page: install, remove, launch | page toolbar | yes | buttons in the page header |
| Source selector (RPM / Flatpak) | toolbar | present (read), not testable | button under Install |
| License links | header links | partly (RUN-05) | License tile |
| Age rating details | header | yes (empty dialog without details, RUN-08) | Age Rating tile |
| Screenshots, description, add-ons, links, permissions | yes | yes | same components |
| Reviews | yes | reading yes, writing not testable | same components |
| Share | toolbar | yes | page toolbar |
| Installed | sidebar | yes | Installed tab |
| Updates: list, select, update | sidebar | yes | Updates tab |
| Updates state icon | sidebar | no (RUN-14) | count in the tab label only |
| Refresh | Updates page | yes | menu, and Updates page |
| Offline updates | follows System Settings | read only | same setting, read from `discoverrc` |
| Firmware updates | Updates page | not testable | Updates tab |
| Plasma and application add-ons | sidebar categories | tiles present, lists not testable | "Customize Plasma" on Explore |
| Sources and settings | sidebar "Settings" | yes | menu → Settings (Ctrl+Shift+,) |
| About | sidebar "About" | yes | menu → About (F1) |
| Task progress and cancel | bottom of the sidebar | yes | footer, and the application page |
| Local package file | `--local-filename`, file manager | yes (CLI verified) | same |
| `appstream://` links | `--application`, URL handler | yes (CLI verified) | same |
| `flatpak+https://`, `snap://` handlers | desktop files | installed (read) | same |
| CLI options | 12 options | same list | same |
| Single instance, forwarding of arguments | `org.kde.discover` | yes, own name | `io.github.vertours.souk` |
| Narrow window | sidebar collapses | yes | tabs move to the footer |
| Notifier, System Settings module | yes | not built (known) | Mageia's ones, which open Discover |

Counter-check of the Critical and High candidates: five were examined again.
Two were removed: "the Install button does nothing" (my click missed the
button; install works) and "clearing the search is a Souk regression"
(Discover does the same: moved to U4 and RUN-06). Three remain. RUN-01 was
run three times, once with Refresh; RUN-02 was run in five variants, one of
which works; RUN-03 is kept at High by the rule of the review although a
detour exists.

Comparison with the goal of DESIGN.md: the layout goal is reached (header
with search, three tabs, menu; tiles; rows; application header and tiles;
footer tabs when narrow; light and dark; no Souk-specific QML error; same
start time and memory as Discover). "Search … Ctrl+F and type-to-search
kept" is true; "upstream pages reused as is" is true for Installed, Updates,
Settings and About. Not reached: the search behaviour around application
pages (RUN-02), the search and category combination (RUN-03), and the first
start on the very system the fallback was written for (RUN-01).

## 9. Keep

- The fallback catalog: on Mageia as it is, Souk lists and installs
  applications where Discover 6.5.5 lists nothing, including offline.
- Own identity: Souk and Discover run side by side without sharing state.
- Same start time and memory as Discover; no QML error of its own; the 168
  TypeErrors of the drawer are gone.
- Install, remove and update work for RPM and Flatpak, with progress and
  cancel, as in Discover.
- French, Breeze Dark and the narrow layout hold without visual breakage.

## 10. Start here

1. RUN-02: save the search text before `Navigation.clearStack()`.
2. RUN-01: make existing models search again after the fallback reload, then
   correct STATE.md:81-83.
3. RUN-03: keep the search when a chip is clicked, and decide (question 1)
   between chips on the results page and a CHANGELOG line.
4. RUN-06: correct the four lines of docs/TESTING.md.
5. RUN-04 and RUN-05: current tab pops to its first page; License tile always
   lists the licenses.
