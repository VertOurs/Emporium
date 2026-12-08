<!--
SPDX-FileCopyrightText: 2026 Souk contributors
SPDX-License-Identifier: CC0-1.0
-->

# External review 3/4: code quality (C++, QML)

- Axis: code quality of what Souk changed (`git diff v6.5.5...HEAD`): QML,
  C++, tests, translations, accessibility.
- Branch examined: `claude/elegant-faraday-nlmvyz`, commit `2b26461`
  ("docs: record that the real machine confirms the fixes, the identity and
  the look"). Base: tag `v6.5.5` (`58ca605`). 12 commits, 57 files.
- Date: 2026-12-07.
- Environment: no Mageia mirror is reachable from the review sandbox (proxy
  refuses them), so Souk was built in an **Ubuntu 26.04 container with Qt
  6.10.2 and KF 6.24** (Mageia 10 has Qt 6.10 and KF 6.22). Everything marked
  "verified" ran there; nothing ran against PackageKit, dnf5 or a real
  Mageia catalog.

Commands run and their results:

| Command | Result |
|---|---|
| `tools/check.sh` (`SOUK_BUILD_DIR` outside the tree) | build OK, `repocatalogfallbacktest` passed (1/1). Failed at qmllint because the first `qmllint` in `PATH` was Qt 5's (CODE-36). |
| `PATH=/usr/lib/qt6/bin:$PATH tools/check.sh --no-build` | "All checks passed": qmllint OK "15 files, 387 informational notes", the six `--mode` runs OK, identity OK. |
| `qmllint` 6.10.2 with default settings on the same 15 files | 338 warnings: 162 unqualified, 77 unresolved-type, 64 missing-property, 29 import, 7 missing-type (CODE-20). |
| `souk --test` scripts (focus chain, every page, RTL with `-reverse`, widths in French) | see CODE-02, CODE-05, CODE-07, CODE-31 |
| `qmltestrunner` reproductions of two header patterns | CODE-04 confirmed, the "menu reopens" hypothesis refuted |
| `desktop-file-validate` on the 5 installed desktop files, `appstreamcli validate --pedantic` on the metainfo | all pass; metainfo: 2 pedantic notes |

## Findings

| ID | Severity | Area | File:line | Title | Certainty | Effort | Already known |
|---|---|---|---|---|---|---|---|
| CODE-01 | High | C++ catalog fallback | `RepoCatalogFallback.cpp:171` | Catalogs of every repository in PackageKit's cache are loaded, enabled or not | hypothesis | M | no |
| CODE-02 | Medium | Accessibility | `SoukFeaturedBanner.qml:80,158,176` | The featured banner cannot be opened from the keyboard | verified | S | no |
| CODE-03 | Medium | Translation | `SoukWindow.qml:97,111-112`, `SoukApplicationPage.qml:463-475` | Labels that Discover translates in 64 languages were re-declared in the `souk` domain: English in 63 of them | verified | S | no |
| CODE-04 | Medium | QML header | `SoukHeader.qml:144-147` | Alt shortcuts of the header tabs are registered twice: every other press is ignored | verified | S | no |
| CODE-05 | Medium | QML window | `SoukWindow.qml:203`, `SoukHeader.qml:33,170` | Tabs jump between header and footer when the Updates label changes | verified | M | no |
| CODE-06 | Medium | QML navigation | `TopLevelPageData.qml:23-27`, `SoukCategoryTile.qml:63` | Clicking the selected Explore tab does not go back to Explore | read | S | no |
| CODE-07 | Medium | QML navigation | `SoukWindow.qml:168-171`, `Navigation.qml:38-44` | `--category` opens the upstream list without chips; the "category" screenshots show that page | verified | S | no |
| CODE-08 | Medium | QML application page | `SoukApplicationPage.qml:397-410`, `SoukFooter.qml:27-30` | Install progress and Cancel disappear once the page is scrolled | read | S | no |
| CODE-09 | Medium | QML application page | `SoukInfoTile.qml:27-30`, `SoukApplicationPage.qml:498-499` | Tiles without details still react to clicks: empty "Content Rating" dialog | read | S | no |
| CODE-10 | Medium | QML application page | `SoukApplicationPage.qml:481-487` | License texts are unreachable as soon as one license is not free | read | M | no |
| CODE-11 | Medium | QML application page | `SoukApplicationPage.qml:141-149` | Licenses without a `licenseType` count as free and are shown in green | read | S | no |
| CODE-12 | Medium | C++ performance | `PackageKitBackend.cpp:330-338`, `RepoCatalogFallback.cpp:57-62` | Icon extraction and cache scans run on the main thread | read | M | yes |
| CODE-13 | Medium | C++ catalog fallback | `PackageKitBackend.cpp:360-363` | The end of a load carries on with a pool that is being replaced | read | S | no |
| CODE-14 | Medium | C++ catalog fallback | `PackageKitBackend.cpp:422,734,1248-1258` | Queries during a reload are not held back; Installed can stay incomplete | hypothesis | S | no |
| CODE-15 | Medium | C++ catalog fallback | `RepoCatalogFallback.cpp:81,98,102,123` | A partly extracted icon archive is recorded as done | read | S | no |
| CODE-16 | Medium | C++ catalog fallback | `PackageKitBackend.cpp:426-431`, `RepoCatalogFallback.cpp:134-152` | "The system has no catalog" is all or nothing, and silent | read | M | no |
| CODE-17 | Medium | C++ catalog fallback | `RepoCatalogFallback.cpp:24-25,36,174,196` | Only `.xml.gz` and `.tar.gz` are recognised; any other format fails silently | read | S | no |
| CODE-18 | Medium | C++ catalog fallback | `PackageKitBackend.cpp:361,641,1052` | The pool is not reloaded after a refresh or a repository change made outside Souk | read | S | no |
| CODE-19 | Medium | Tests | `tools/check.sh:168-180,216` | The automatic check never opens the application or category page, and its warning filters cover Souk pages | verified | M | no |
| CODE-20 | Medium | Tests | `tools/check.sh:114-118` | The qmllint step demotes 7 categories to information: it cannot catch a wrong property or id | verified | M | no |
| CODE-21 | Medium | Tests | `RepoCatalogFallbackTest.cpp:121,138` | The unit test only covers the pure functions; two assertions cannot fail | read | M | no |
| CODE-22 | Medium | Documentation | `CHANGELOG.md:17-18,62-66`, `DESIGN.md:57-58,95-99`, `STATE.md` | Several claims of the docs do not match the code | read | S | no |
| CODE-23 | Low | QML Explore | `SoukAppCard.qml:50-78` | Arrow keys stop at the edge of a group; the card relies on an id of the page that uses it | read | S | no |
| CODE-24 | Low | QML Explore | `SoukBrowsingPage.qml:50-68` | Add-on categories are recognised by their translated display name | read | S | no |
| CODE-25 | Low | QML Explore | `SoukCategoryTile.qml:41,87` | The symbolic icon is guessed from Breeze names; with another icon theme it becomes a flat silhouette | hypothesis | S | no |
| CODE-26 | Low | Accessibility | `SoukFeaturedBanner.qml:40-41` | The banner moves on its own with no pause control and ignores reduced animations | read | S | no |
| CODE-27 | Low | Accessibility | `SoukHeader.qml:121-137,190-207`, `SoukWindow.qml:514` | Pill tabs: no tab list, no arrow keys, focus sent back to the search field; menu button announced as "checked" | read | S | no |
| CODE-28 | Low | Accessibility, look | `SoukInfoTile.qml:30,42,74`, `SoukAppCard.qml:85,123` | Focus rings 2 px hard-coded; info tiles show focus as a press; secondary text dimmed by opacity | read | S | no |
| CODE-29 | Low | QML application page | `SoukApplicationPage.qml:277-282,393` | The header button column never collapses and its width is under-estimated | read | S | no |
| CODE-30 | Low | QML application page | `SoukApplicationPage.qml:50,461-464`, `SoukInfoTile.qml:63-64` | Lost tooltips, empty values give empty tiles, dead code | read | S | no |
| CODE-31 | Low | QML window | `SoukDrawerStub.qml:15-37`, `SoukWindow.qml:503-506` | The empty stub drawer moves `wideScreen` to about 28 grid units | verified | S | no |
| CODE-32 | Low | QML window | `SoukWindow.qml:149-152` | The Refresh menu entry shows no F5 hint | read | S | no |
| CODE-33 | Low | Translation | `Messages.sh` | No extraction step for the `souk` domain: `po/fr/souk.po` is kept by hand | read | S | no |
| CODE-34 | Low | C++ catalog fallback | `RepoCatalogFallback.cpp:88-93` and whole file | Housekeeping: `<size>/<size>` directory loop, cache never cleaned, missing include | read | S | no |
| CODE-35 | Low | C++ search | `PackageKitBackend.cpp:848-851` | The search fix is right, but its comment ties it to the fallback and it changes ranking in translated sessions | read | S | no |
| CODE-36 | Low | Tooling | `tools/check.sh:93` | The first `qmllint` in `PATH` is used without checking it is Qt 6's | verified | S | no |
| CODE-37 | Low | Build | `CMakeLists.txt:98,103`, `discover/CMakeLists.txt` | A plain CMake build still builds the settings module and the notifier, and installs apt and snap URL handlers | verified | S | no |
| CODE-38 | Low | Strings | `DiscoverObject.cpp:472-476` | The tray entry left when closing with running tasks still says Discover | read | S | yes |

### CODE-01: Catalogs of every repository in PackageKit's cache are loaded, enabled or not

- Problem:
  - `RepoCatalogFallback::find()` takes every directory under `<cache>/<release>/metadata/` (`RepoCatalogFallback.cpp:171`). Nothing compares them with the list of enabled repositories.
  - `install()` only removes a link when its cache directory has disappeared (`:212-217`).
- Why it matters: the application lists would contain applications that cannot be installed.
  - Scenario: the tester ticked Nonfree to find Steam (STATE.md, "Second round"), refreshed, then unticks it. If dnf5 keeps that repository's metadata, Steam and every other Nonfree application stay in Explore, in search and in categories.
  - Resources whose package cannot be resolved are still sent to the views: `PKResultsStream::sendResources` emits them (`PackageKitBackend.cpp:694-722`), and the default filter (`state = Broken`, `filterMinimumState = true`, `AbstractResourcesBackend.h:148,155`) does not hide them.
  - This contradicts STATE.md, "Limits of the fix": "only the enabled repositories PackageKit has refreshed are used".
- Evidence: read in the code. Hypothesis, not checked: libdnf5 and PackageKit keep the metadata directory of a disabled repository until a `clean`. That needs a Mageia machine: untick Nonfree, then `ls /var/cache/PackageKit/10/metadata/` and search "steam" in Souk.
- Suggested fix: filter `find()` by the repositories PackageKit reports as enabled (`getRepoList`, already used by `PackageKitSourcesBackend`), matching `<id>-<hash>`. Reload on `Daemon::repoListChanged`.

### CODE-02: The featured banner cannot be opened from the keyboard

- Problem:
  - The slide card uses `activeFocusOnTab: QQC2.SwipeView.isCurrentItem` (`SoukFeaturedBanner.qml:80`). The card is a child of the slide, not of the `SwipeView`, so the attached property is always false.
  - The arrows are visible only while hovered or focused (`:158`, `:176`), so they cannot be reached with Tab either.
  - Tab therefore stops on the `SwipeView` itself, which has no Return handler and no visible focus.
- Why it matters:
  - A keyboard user cannot open a featured application from the banner. The Return, Enter and arrow handlers of the card (`:87-90`) are dead code.
  - The timer that pauses on focus (`:40`) never sees focus inside the card.
- Evidence (verified):
  - A minimal `SwipeView > Item > Rectangle` printed `direct isCurrentItem = true`, but `nested card activeFocusOnTab = false` for every slide.
  - In the built application (`souk --test`, Explore page), walking `nextItemInFocusChain` from the header gave: `banner item in chain SwipeView`, `banner items reachable with Tab = 1`, and `card AbstractCard activeFocusOnTab false`.
- Suggested fix: bind to the slide, e.g. `activeFocusOnTab: slide.QQC2.SwipeView.isCurrentItem`. Show the arrows when the banner has active focus as well as on hover.

### CODE-03: Translated labels re-declared in the `souk` domain

- Problem:
  - `SoukWindow.qml:97` declares `i18ndc("souk", "@title:tab …", "&Installed")` and `:111` declares `"&Updates (%1)"`. Upstream had `i18n("&Installed")` and `i18n("&Updates (%1)")`, translated in 64 locales.
  - The same holds for the tile captions:
    - "Size" exists verbatim upstream;
    - "Version" and "License" exist as "Version:" and "License:";
    - the `", "` separator exists.
  - Only `po/fr/souk.po` exists.
- Why it matters:
  - In 63 of 64 languages, the main navigation and the application page now show English labels that Discover showed translated.
  - The tab even switches language: "(Fetching…)" is still an upstream string.
  - This contradicts the rule in DESIGN.md ("upstream strings are reused verbatim with `i18n()` so they stay translated").
  - STATE.md says new strings are English in other languages; it does not say that existing translations were lost.
- Evidence (verified): a script compared every msgid of `po/fr/souk.po` with the 64 `po/*/plasma-discover.po`. "&Installed", "&Updates (%1)", "Size", "%1: %2" and ", " are present verbatim in 64 locales; "Version:" and "License:" in 64.
- Suggested fix: use the upstream `i18n()` strings verbatim for "&Installed", "&Updates (%1)", "Size" and ", ". For "Version" and "License", either keep the upstream captions with their colon or accept English there. Keep the `souk` domain for strings with no upstream equivalent.

### CODE-04: Alt shortcuts of the header tabs registered twice

- Problem: the pill tab gets its text from an action containing "&". Qt's `AbstractButton` already registers the Alt mnemonic. `SoukHeader.qml:144-147` adds a second `Shortcut` with the same sequence, without the guard Kirigami's own `NavigationTabButton` uses. Separately, "&Explore" and "S&ettings" both claim Alt+E.
- Why it matters: Alt+I, Alt+U and Alt+E work only every other time, a broken keyboard path that looks random to the user.
- Evidence (verified): a `qmltestrunner` reproduction of the exact structure (`T.AbstractButton` with a `Kirigami.Action` "&Installed" and the same `Shortcut`, style `org.kde.desktop`) gave: "4 presses of Alt+I -> triggers: 2 ambiguous: 2".
- Suggested fix: remove the extra `Shortcut`, or copy Kirigami's `enabled: !(/\&[^\&]/.test(text))` guard. Give Explore and Settings different letters.

### CODE-05: Tabs jump between header and footer when the Updates label changes

- Problem: `tabsInHeader: window.width >= soukHeader.tabsMinimumWidth` (`SoukWindow.qml:203`). The threshold depends on the live text of the Updates tab (`SoukWindow.qml:108-112`) and on `font.bold: tab.checked` (`SoukHeader.qml:170`). There is no hysteresis.
- Why it matters: in French at the default window width, the tabs sit in the header, move to the footer while updates are being fetched, then come back. The layout jumps at every start and every refresh.
- Evidence (verified by measurement in the built application, French locale, `gridUnit` 18):
  - `tabsMinimumWidth` is 848 px with "Mises à jour (120)".
  - The label "Mises à jour (Recherche en cours...)" is 116 px wider. During a fetch the threshold is therefore about 964 px, above the default width of 52 grid units (936 px).
  - The fetching state itself could not be triggered with the dummy backend.
- Suggested fix: compute the threshold from the widest label (or a short label plus a busy indicator), reserve the bold width, and add hysteresis.

### CODE-06: Clicking the selected Explore tab does not go back to Explore

- Problem: category tiles, chips and "See More" push `SoukCategoryPage` on top of Explore (`SoukCategoryTile.qml:63`, `SoukCategoryPage.qml:52`, `SoukBrowsingPage.qml:301`). `TopLevelPageData.qml:23-27` only acts when the tab is not already the current one.
- Why it matters:
  - After Explore → category → sub-category → application, the Explore pill stays checked and does nothing; only Back, several times, returns.
  - Upstream cleared the stack when a category was opened, so Home really was left.
- Evidence: read.
- Suggested fix: when a checked tab is clicked, pop to the first page (`pageStack.pop(pageStack.get(0))`), in the header and in the footer.

### CODE-07: `--category` opens the upstream list; the "category" screenshots show it

- Problem: `onListCategoryInternal` calls `Navigation.openCategory` (`SoukWindow.qml:168-171`), which pushes `ApplicationsListPage.qml` (`Navigation.qml:38-44`). The tiles push `SoukCategoryPage.qml`. The `currentTopLevel` set at `:169` is reset at once by `clearStack`.
- Why it matters:
  - The same category looks different depending on how it was opened, and the command-line path has no sub-category chips. With the sidebar gone, sub-categories cannot be reached from that page.
  - `tools/screenshots.qml:33` uses this path, so `docs/screenshots/category-*.png` do not show `SoukCategoryPage` at all, contrary to the DESIGN.md table.
- Evidence (verified): a `souk --test` script calling `app.openCategory("dummy 3")` logged `page now ApplicationsListPage_QMLTYPE_190`.
- Suggested fix: make `Navigation.openCategory` push `SoukCategoryPage.qml` (that file is already edited), then retake the screenshots.

### CODE-08: Install progress and Cancel disappear once the page is scrolled

- Problem: Install and Launch moved from the fixed page toolbar (`v6.5.5:ApplicationPage.qml:127-133,201-210`) into the scrolling content (`SoukApplicationPage.qml:397-410`). `SoukFooter.qml:27-30` still hides the global progress when the current page is the application page.
- Why it matters: during an install, a user who scrolls to the screenshots or reviews sees no progress and has no Cancel button.
- Evidence: read.
- Suggested fix: count the page as "showing progress inline" only while the header is on screen, or drop it from that list.

### CODE-09: Tiles without details still react to clicks

- Problem: `hasDetails` only gates the look (`SoukInfoTile.qml:27-30`). The card still emits `clicked`.
- Why it matters:
  - The age rating tile opens an empty "Content Rating" dialog for every application without OARS data (`SoukApplicationPage.qml:498-499`).
  - A free license without a URL opens a sheet with no link. Upstream showed the button only when there was a description.
- Evidence: read (`AbstractResource.cpp:278-281` returns an empty description by default).
- Suggested fix: a `signal activated()` emitted only when `hasDetails`, used by the page instead of `onClicked`.

### CODE-10: License texts are unreachable as soon as one license is not free

- Problem: if `licenseType !== "free"` the tile only opens the explanation dialog (`SoukApplicationPage.qml:481-487`). The license URLs live in `allLicensesSheet`, which is then unreachable.
- Why it matters:
  - The non-free explanation tells the user to read the license text (`:88`, `:95`), and there is no way to open it.
  - For mixed lists (GPL plus unknown), the text says the application "does not indicate under which license it is distributed", which is false.
  - One colour applies to the whole list. Upstream had one link and one help button per license.
- Evidence: read.
- Suggested fix: open one dialog that lists every license with its link, followed by the explanation for the most restrictive type.

### CODE-11: Licenses without a `licenseType` count as free

- Problem: `licenseType` ends with `return types.length > 0 ? "free" : "unknown"` (`SoukApplicationPage.qml:141-149`), so `undefined` types fall through to "free". `hasDetails` (`:480`) is also true because `undefined !== ""`.
- Why it matters:
  - fwupd firmware (`FwupdResource.cpp:86`, often `LicenseRef-proprietary`) is shown in the "free" colour. Firmware is part of Souk's scope through Updates.
  - The dummy backend screenshot shows the same.
- Evidence: read.
- Suggested fix: `license.licenseType ?? "unknown"` and `(license.url ?? "") !== ""`.

### CODE-12: Icon extraction and cache scans on the main thread

- Problem:
  - `RepoCatalogFallback::install()` runs synchronously inside `reloadPackageList()` (`PackageKitBackend.cpp:330-338`), one `QSaveFile` per icon (`RepoCatalogFallback.cpp:57-62`).
  - `missingSystemCatalogReplacement()` scans 12 directories and the PackageKit cache at the end of every load, refresh and update check (`:361`, `:641`, `:1052`).
- Why it matters:
  - STATE.md measured "around half a second in the container" for about 1600 icons. On a real disk each `commit()` fsyncs (hypothesis), and the archive name changes with its checksum, so any catalog update extracts again.
  - The window freezes while this happens.
- Evidence: read. Already known: STATE.md, "Limits of the fix".
- Suggested fix: run `find()` and `install()` on `m_threadPool` with QtConcurrent, then `reset()` and `loadAsync()` in the continuation. Write the icons with `QFile` into a temporary directory that is renamed once.

### CODE-13: The end of a load carries on with a pool that is being replaced

- Problem: in the load-finished handler, `acquireFetching(false); reloadIfRepoCatalogsChanged();` is followed by `m_appdata->componentsById(...)` (`PackageKitBackend.cpp:360-363`).
- Why it matters:
  - If a reload starts there, the end-of-life check queries the new, still loading pool. It either blocks or logs a false "No distro component found" and skips the end-of-life banner.
  - Views notified by `acquireFetching(false)` query an empty pool in between.
- Evidence: read; what AppStream returns while loading is a hypothesis.
- Suggested fix: call `reloadIfRepoCatalogsChanged()` first in the handler and return if it reloaded.

### CODE-14: Queries during a reload are not held back

- Problem:
  - `deferredResultStream` waits only on `m_appstreamInitialized`, which is set once (`PackageKitBackend.cpp:734`).
  - `reloadIfRepoCatalogsChanged()` clears `m_allPackagesLoaded` before the new pool is loaded (`:422`).
  - A `loadAllPackages()` call in that window reads the unloaded pool and sets the flag again (`:1248-1258`).
- Why it matters: Installed can stay incomplete until the next restart after a catalog change at run time (first start, new repository).
- Evidence: read; hypothesis on what the unloaded pool returns.
- Suggested fix: make queries wait while `!m_appdataLoaded`, and clear `m_allPackagesLoaded` when the load ends.

### CODE-15: A partly extracted icon archive is recorded as done

- Problem: the result of `writeEntry()` is ignored (`RepoCatalogFallback.cpp:81`, `:98`), `extractIcons()` returns `true` (`:102`) and the stamp is written (`:123`). The stamp itself is written without `QSaveFile` and without a check.
- Why it matters: after a full disk or a truncated archive, icons stay missing until the archive name changes, with no message.
- Evidence: read.
- Suggested fix: return false on any failed write, count failures in a warning, and write the stamp atomically.

### CODE-16: "The system has no catalog" is all or nothing, and silent

- Problem: the fallback is off as soon as `hasCatalog()` finds any `*.xml*` or `*.yml*` file in one of 12 hard-coded directories (`PackageKitBackend.cpp:426-431`, `RepoCatalogFallback.cpp:134-152`). The decision is logged with `qCDebug` only (`PackageKitBackend.cpp:335`).
- Why it matters:
  - One unrelated catalog file, for example from a third-party package, turns Explore and Installed back into empty pages, with nothing in the log to explain it.
  - A partial system catalog is never completed.
- Evidence: read.
- Suggested fix: decide per repository, or always add the fallback and let AppStream merge. Log the decision with `qCInfo`.

### CODE-17: Only `.xml.gz` and `.tar.gz` are recognised

- Problem:
  - The suffixes are fixed (`RepoCatalogFallback.cpp:24-25`), the origin is read with a hard-coded GZip device and a regular expression on the first 4096 bytes (`:36-41`), and the link name always ends in `.xml.gz` (`:196`).
  - The first matching file by name is taken, not the newest (`:174`).
  - An empty origin silently skips the icons (`:109-111`).
- Why it matters: if Mageia's repositories move to zstd or add a per-size icon archive, the catalog or the icons disappear without a warning.
- Evidence: read.
- Suggested fix: accept `.xml.gz`, `.xml.zst` and `.xml.xz` and keep the extension in the link name, read the origin with `QXmlStreamReader`, and warn when it is empty.

### CODE-18: The pool is not reloaded after a refresh or a repository change made outside Souk

- Problem: the reload check runs only at `PackageKitBackend.cpp:361`, `:641` and `:1052`. It is not connected to `Daemon::updatesChanged` or `Daemon::repoListChanged`.
- Why it matters:
  - A refresh by Mageia's notifier or by Discover, or a repository enabled in another tool, is not picked up until Souk's own next refresh.
  - STATE.md says "the pool is loaded again when PackageKit downloads new metadata".
- Evidence: read.
- Suggested fix: connect both signals through a short single-shot timer, and correct STATE.md.

### CODE-19: The automatic check never opens the application or category page

- Problem:
  - Step 4 of `tools/check.sh` starts only `--mode browsing installed update sources about search` (`:216`). The application page (958 lines) and `SoukCategoryPage` are instantiated only with `--screenshots`, and even then the "category" step opens the upstream page (CODE-07).
  - The known-warning filters are broad: `QML [A-Za-z]+Page: Created graphical object was not placed…` and the binding loops of `ReviewsPage` and `AddonsView` (`:173-177`). They also match warnings raised from `SoukApplicationPage.qml` (`:26`, `:123`, `:863`).
  - No QML behaviour is tested: no click, no search, no keyboard path.
- Why it matters:
  - "All checks passed" says nothing about the two pages users spend most time on.
  - Every keyboard and click bug of this report (CODE-02, CODE-04, CODE-06, CODE-09) passes the check.
- Evidence (verified): with a script that opens every page, the only Souk-file warnings were the filtered ones above. The six `--mode` logs contain no line from the application page.
- Suggested fix:
  - Add `--application dummy://dummy.1` and a category run to step 4.
  - Anchor the filters to upstream file names.
  - Add a few `qmltestrunner` tests for the keyboard paths, the same way as the reproductions used here. That is a new test dependency, so the owner decides.

### CODE-20: The qmllint step cannot catch a wrong property or id

- Problem: `tools/check.sh:114-118` demotes import, unqualified, unresolved-type, missing-property, missing-type and unresolved-alias to information. Discover registers its types at run time, so most of these are noise. But with them demoted, the step only catches syntax errors and a few style categories.
- Why it matters: a misspelled property, a wrong id or a removed upstream property passes the gate. 387 notes are written to a log nobody reads.
- Evidence (verified): check.sh settings gave "qmllint OK: 15 files, 387 informational notes". Default settings gave 338 warnings, including unqualified accesses that are real context lookups, for example `SoukAppCard.qml:78` `page.ensureVisible(root)`.
- Suggested fix: keep the demotions, but fail when the number of notes per category grows (a baseline file). Or generate `.qmltypes` for the Discover modules so that the categories can be enabled again.

### CODE-21: The unit test only covers the pure functions; two assertions cannot fail

- Problem:
  - `RepoCatalogFallbackTest` tests `hasCatalog`, `find` and `install` well, against real AppStream. It does not cover:
    - the `PackageKitBackend` wiring (reload, single-shot connections, fetching counter);
    - the search fix;
    - the `discoverrc` read;
    - the pool lock.
  - Two assertions would still pass with a bug:
    - `:138` `!isSymLink()` would still pass if links in the archive were written as empty files. Assert that the file does not exist.
    - `:121` ("cauldron") only checks a non-empty result. The fixture makes "9" the newest release, so the "newest release" rule is untested.
  - The test functions depend on their order (`testUpdateAndRemoval` destroys the fixture).
  - `pool.load()` may write to the real `$XDG_CACHE_HOME/appstream` (hypothesis).
- Why it matters: CODE-13 to CODE-18 live in code no test executes.
- Evidence: read; the test passed in the container.
- Suggested fix: fix the two assertions, set `XDG_CACHE_HOME` to the temporary directory, and add a test of the search filter on a hand-made `ComponentBox`.

### CODE-22: Several claims of the docs do not match the code

- Problem:
  - CHANGELOG.md:17-18 says the top tabs are a `Kirigami.NavigationTabBar`. They are custom pills (`SoukHeader.qml:121`); the NavigationTabBar is only the narrow footer.
  - CHANGELOG.md:62-66 ("Unchanged: all C++ logic except one line of `DiscoverObject.cpp` and the catalog fallback") omits `main.cpp`, `ResourcesUpdatesModel.cpp`, `AppStreamConcurrentPool.cpp` and the search filter. STATE.md "Moving to a newer Discover" lists them correctly.
  - DESIGN.md:57-58 and STATE.md:244 say the permissions block is shown "below the tiles". It is at the very end of the page, after External Links (`SoukApplicationPage.qml:848-860`).
  - DESIGN.md:95-99:
    - the merge procedure diffs only `DiscoverWindow`, `ApplicationPage` and `BrowsingPage`, yet `SoukHeader`, `SoukFooter` and `SoukDrawerStub` port `DiscoverDrawer.qml`;
    - "upstream strings reused verbatim" is false (CODE-03).
  - STATE.md "Identity":
    - `AppStreamIntegration.cpp:56` also reads `discoverrc` (`[DistroUpgrade]`);
    - KDBusService does not lower-case anything, so the name is simply "souk".
  - STATE.md "Limits of the fix" and the reload claim: see CODE-01 and CODE-18.
- Why it matters: the next agent session starts from these documents and believes them.
- Evidence: read.
- Suggested fix: correct each statement, and add `DiscoverDrawer.qml`, `SearchField.qml`, `TopLevelPageData.qml` and `Navigation.qml` to the list of files to diff between tags.

### CODE-23: Arrow keys stop at the edge of a group

- Problem:
  - `SoukAppCard` moves only inside its own row (`SoukAppCard.qml:50-71`). Upstream `GridApplicationDelegate` crossed groups (`numberItemsOnPreviousLastRow`, `maxUp`, `maxDown`).
  - The card also calls `page.ensureVisible(root)` (`:78`) through the id of the page that happens to contain it. qmllint reports it as unqualified, and any other use of the card raises a ReferenceError.
- Why it matters: slower keyboard navigation on Explore, and a component that only works in one page.
- Evidence: read.
- Suggested fix: let Down on the last row move to the next focusable item. Pass the page in as a property.

### CODE-24: Add-on categories are recognised by their translated name

- Problem: `SoukBrowsingPage.qml:50-68` compares `category.name` with `i18nd("libdiscover", "Plasma Addons")`. The KNS backend builds that name with `i18n()` (`KNSBackend.cpp:304`).
- Why it matters: it works today because both sides use the same catalog. A change of wording or context upstream silently moves the add-ons into "Categories".
- Evidence: read.
- Suggested fix: match on a stable property (the backend or plugin of the category) or on the untranslated name, if libdiscover exposes it.

### CODE-25: The symbolic icon is guessed from Breeze names

- Problem: `symbolic` is true for names starting with `applications-` (`SoukCategoryTile.qml:41`). The icon then uses `fallback: iconName` and `isMask: true` (`:85-87`).
- Why it matters: with an icon theme that has no `-symbolic` variant, the full-colour fallback is painted as a single-colour blob.
- Evidence: read; the rendering is a hypothesis.
- Suggested fix: set `isMask` only when the symbolic name exists (`Kirigami.Icon.valid` on a hidden probe, or a C++ helper).

### CODE-26: The banner moves on its own with no pause control

- Problem: the timer advances every `humanMoment * 3` and pauses only on hover or focus (`SoukFeaturedBanner.qml:40-41`). Focus cannot reach the card (CODE-02). The Plasma "animation speed" setting is not taken into account.
- Why it matters: WCAG 2.2.2 asks for a way to pause moving content. Screen magnifier users lose the slide they were reading.
- Evidence: read.
- Suggested fix: stop the timer when `Kirigami.Units.longDuration` is 0, and pause it after any user interaction.

### CODE-27: Pill tabs: accessibility and focus

- Problem:
  - The pills have role `PageTab`, but the container has no `PageTabList` (`SoukHeader.qml:121-137`). There is no Left/Right navigation between tabs.
  - Every tab change sends focus back to the search field (`SoukWindow.qml:514` with `SoukHeader.qml:56-60`); upstream did this only on wide windows.
  - The menu button is `checkable` (`:196`), so screen readers announce a "checked" state. The menu is left-aligned on a button at the right edge.
- Why it matters: screen reader users do not hear a tab list, and keyboard users lose their place after each tab change.
- Evidence: read. The "menu reopens when its button is clicked again" hypothesis was refuted with the desktop style (see Counter-check).
- Suggested fix: add a `PageTabList` row with arrow keys, set `Accessible.selected`, refocus the search field only at start, use `down:` instead of `checkable`, and align the menu right.

### CODE-28: Focus rings and dimmed text

- Problem:
  - Focus rings are `border.width: … ? 2 : 0` in five components (`SoukAppCard.qml:85`, `SoukCategoryTile.qml:68`, `SoukFeaturedBanner.qml:99`, `SoukHeader.qml:154`), while DESIGN.md promises no hard-coded size.
  - `SoukInfoTile` shows focus through `highlighted` (`:30`), the same look as a press, with no `focusColor` ring.
  - Its `Keys.onSpacePressed` (`:42`) fires on autorepeat.
  - Secondary text uses `opacity: 0.7` (`SoukAppCard.qml:123`, `SoukInfoTile.qml:74`).
- Why it matters: focus is hard to see on tiles. Contrast depends on the opacity rather than on the colour scheme.
- Evidence: read.
- Suggested fix: one shared focus-ring component, and `Kirigami.Theme.disabledTextColor` for secondary text.

### CODE-29: The header button column never collapses

- Problem:
  - `hasMetadata` is always true (`SoukApplicationPage.qml:277`).
  - The Loader of a hidden button keeps its height.
  - `Layout.minimumWidth: gridUnit * 12` (`:393`) is not part of `implicitWidth`, so `stackedMode` (`:279-282`) switches too late.
- Why it matters: gaps and overlap on narrow windows; the visual result was not checked.
- Evidence: read; the rendering is a hypothesis.
- Suggested fix: bind the column's `visible` to its children, and use `Math.max(implicitWidth, Layout.minimumWidth)`.

### CODE-30: Lost tooltips, empty tiles, dead code

- Problem:
  - The upstream tooltips "What does this mean?" and "See details" are gone. Values cut to two lines (`SoukInfoTile.qml:63-64`) have no tooltip.
  - An empty `versionString` gives an empty tile, announced as "Version: ".
  - `smallButtonSize` (`SoukApplicationPage.qml:50`) is unused, and `licenses` is re-tokenised about five times per change.
- Why it matters: polish, and accessible names with no value.
- Evidence: read.
- Suggested fix: a `ToolTip` with the full value, hide empty tiles, cache `licenses` in one property.

### CODE-31: The empty stub drawer moves `wideScreen`

- Problem: Kirigami counts `globalDrawer.width` in `wideScreen`. The disabled stub still has its minimum width.
- Why it matters:
  - Three different "narrow" thresholds now coexist: `wideScreen` at about 28 grid units, the tabs at about 47, and the upstream pages' own.
  - `ApplicationsListPage` keeps large rows longer, and `--mode search` shows a second search field below 28 grid units.
- Evidence (verified): in the built application, `drawerWidth=144`. `wideScreen` was `true` at 520 px and `false` at 480 px, while `tabsInHeader` switched between 936 and 800 px.
- Suggested fix: override `wideScreen` in `SoukWindow` (for example `wideScreen: tabsInHeader`), or give the stub a zero width.

### CODE-32: The Refresh menu entry shows no F5 hint

- Problem: `refreshAction.shortcut` holds a `Shortcut` object (`SoukWindow.qml:149-152`). The desktop menu item expects a key sequence there.
- Why it matters: Settings and About show their shortcut; Refresh does not.
- Evidence: read.
- Suggested fix: `shortcut: StandardKey.Refresh` on the action, and keep the separate `Shortcut` only if it is still needed.

### CODE-33: No extraction step for the `souk` domain

- Problem: `Messages.sh` has no `souk.pot` target, so `po/fr/souk.po` is written by hand. Today it matches the code exactly: all 17 strings are present, and the only extra entry is the one used by `main.cpp`.
- Why it matters: the next new string will be forgotten in the catalogue.
- Evidence: read; the match was checked with a script.
- Suggested fix: add `$XGETTEXT` for the `Souk*.qml` files and `main.cpp` to `souk.pot`, and a `msgmerge --check` step to `tools/check.sh`.

### CODE-34: Housekeeping of the fallback

- Problem:
  - The `<size>/<size> -> .` link (`RepoCatalogFallback.cpp:88-93`) is a directory loop for `find -L`, `du -L` and backup tools.
  - The cache is never cleaned: old archives, icons of removed repositories, and `packagekit-swcatalog` after a system catalog appears.
  - Repositories with the same origin overwrite each other's icons.
  - `std::any_of` and `std::find_if` are used without `#include <algorithm>`.
- Why it matters: slow disk growth, and loops in user tools.
- Evidence: read.
- Suggested fix: create `<size>/<size>/` as a real directory with one link per file, clean up in `install()`, and add the include.

### CODE-35: The search fix: right, but documented as fallback-only

- Problem:
  - `component.packageNames().isEmpty()` (`PackageKitBackend.cpp:848-851`) changes search on every distribution, and its comment ties it to the fallback.
  - `resultsByComponents()` (`:925-940`) already dropped components without a package, so no valid result is lost.
  - In translated sessions, the kept catalog entry has the lower, untranslated score, so it ranks lower.
- Why it matters: a reviewer may think this change is specific to Mageia; it is a real upstream bug.
- Evidence: read.
- Suggested fix: reword the comment and send the fix upstream.

### CODE-36: The first `qmllint` in `PATH` is used without checking its version

- Problem: `tools/check.sh:93` tries `qmllint-qt6 qmllint6 qmllint` before the Qt 6 paths.
- Why it matters: on a system with qtchooser or Qt 5 tools first in `PATH`, the check fails with "could not exec '/usr/lib/qt5/bin/qmllint'".
- Evidence (verified): the first run in the container failed exactly this way; it passed with `/usr/lib/qt6/bin` first.
- Suggested fix: try the Qt 6 paths first, or check that `qmllint --version` reports 6.

### CODE-37: A plain CMake build installs more than Souk

- Problem:
  - `WITH_KCM` and `WITH_NOTIFIER` default to ON (`CMakeLists.txt:98,103`). Only the two scripts turn them off.
  - The apt and snap URL handlers are installed too: the built prefix contains `io.github.vertours.Souk.apt.urlhandler.desktop` and `….snap.desktop`.
- Why it matters: STATE.md says "the notifier is not built by Souk", which is only true through the scripts. The notifier would start `plasma-discover`.
- Evidence: verified on the installed prefix.
- Suggested fix: default both options to OFF in the fork, and install only the desktop files of the backends that are built.

### CODE-38: The tray entry still says Discover

- Problem: `DiscoverObject.cpp:472-476` uses the title "Discover" and the tooltip "Discover was closed…".
- Why it matters: minor; it is documented as kept on purpose (STATE.md, "Known limits").
- Evidence: read. Already known.
- Suggested fix: none unless the translations can be kept.

## Upstream

Defects present in Discover v6.5.5 that Souk makes more visible or that Mageia triggers:

- The PackageKit backend knows only applications in the system AppStream catalog. Mageia 10 does not install that catalog (libdnf5 built without AppStream), which is what `RepoCatalogFallback` works around. STATE.md says this is not yet reported to Mageia.
- Search kept the first component per id before dropping those without a package, so a translated metainfo file hid the application. Fixed by Souk (CODE-35); worth sending upstream.
- `packageToApp[pkg] += id` (`PackageKitBackend.cpp:449`) appends a duplicate on every call. Each Souk reload calls `loadAllPackages` again.
- The backend assumes the pool is loaded once (`m_appstreamInitialized`, `:734`), and makes blocking `.result()` calls on the main thread (`:363`, `:614`, `:656-659`, `:1251`). Souk's reloads make these reachable while a pool is loading.
- "Everyone" is shown when there is no OARS data (default 0, `AbstractResource.cpp:283-286`). Souk's large tile makes it more visible.
- `application.rating ? …` is always true (`Rating` is a gadget), so "No ratings yet" never appears (`SoukApplicationPage.qml:380`, same upstream).
- The changelog is not fetched again after switching source (`SoukApplicationPage.qml:669-675`, same upstream).
- `Navigation.openHome` pushes a fresh Explore page with no tab checked, and the unchecked pills make this visible. `onListCategoryInternal` sets `currentTopLevel`, which `clearStack` resets at once.
- The messages sheet titles every passive message "Update Issue" with an install-failure text, including "Unable to find resource" (`SoukWindow.qml:365,376`).
- Hypothesis: `PackageKitResource.cpp:134-146` passes a compound RPM license ("GPLv2+ and LGPLv2+") to `AppStreamUtils::license()`, which may classify ordinary GPL packages as non-free. Worth checking on Mageia, because it would combine with CODE-10.

## Seen outside my scope

- Usage statistics: the `Feedback.qml` loader is still active (`SoukWindow.qml:64-69`). With the new identity KUserFeedback would report as `io.github.vertours.souk` to `telemetry.kde.org`, while the text still says "to KDE". This is for the security and privacy review.
- Licensing: `SoukHeader.qml:2-5` and `SoukFooter.qml:2-4` declare LGPL-2.0-or-later, but copy code from `DiscoverDrawer.qml` (GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL).
- Souk has no `CLAUDE.md` (no file at the root, no `.claude/`), although the code is written by agents across sessions. See "Root causes".
- `appiumtests/` still target the sidebar (already known).

## Root causes

1. **Upstream QML copied and then reshaped, without listing what the copy must keep.** CODE-06, CODE-07, CODE-08, CODE-23, CODE-27, CODE-30 and the parity losses all come from behaviours of `DiscoverDrawer`, `ApplicationPage` and `GridApplicationDelegate` that disappeared when their layout changed.
   - Rule to add to a Souk `CLAUDE.md`: "Before replacing an upstream QML file, list its behaviours (actions, shortcuts, focus paths, states), and check each one in the new file or record it as dropped in STATE.md."
2. **"Done" meant "no QML warning and a good screenshot".** Keyboard, clicks, scrolled states and the application page are never exercised (CODE-02, CODE-04, CODE-09, CODE-19, CODE-20).
   - Rule: "Every interactive change comes with a keyboard path checked by a test or a `souk --test` script, and `tools/check.sh` opens every Souk page."
3. **Strings written before searching the existing catalogues** (CODE-03, CODE-33).
   - Rule: "Before adding a string, grep `po/*/plasma-discover.po`. If the text exists, reuse it with `i18n()` verbatim."
4. **The catalog fallback was written for the path that was observed**: enabled repository, gzip, complete extraction, Souk's own refresh. The other paths fail silently (CODE-01, CODE-12 to CODE-18).
   - Rule: "System-facing code logs its decisions at info level and has a test for each failure path it handles."
5. **Documentation written as a record of intent and not re-checked against the code** (CODE-22, and the STATE.md claims in CODE-01 and CODE-18).
   - Rule: "Each factual claim in STATE.md, DESIGN.md or the CHANGELOG names the file or the command that proves it, and is re-checked when that file changes."

## Questions for the owner

1. Languages: should Souk ship only French and English for its own strings, or should every reused label keep the 64 upstream translations? This decides how strict CODE-03 is.
2. Should clicking the selected Explore tab return to the root of Explore, as GNOME Software does (CODE-06)?
3. A QML test dependency (`QtQuickTest` / `qmltestrunner`, part of Qt) for keyboard and click paths: acceptable in `tools/check.sh` (CODE-19)?
4. Catalog fallback: should it trust PackageKit's list of enabled repositories (CODE-01), and complete a partial system catalog instead of staying off (CODE-16)?
5. The banner and the "Editor's Choice" row show the same featured applications: keep both?
6. Usage statistics to KDE under a new product id: keep, or disable (privacy review)?
7. Create a Souk `CLAUDE.md` holding the rules of "Root causes"?

## Coverage

Examined:

- QML:
  - all 13 `Souk*.qml` files;
  - the edits to `Navigation.qml`, `qmldir`, `resources.qrc` and `DiscoverObject.cpp`;
  - the C++ contract of the window (`DiscoverObject.cpp`, `main.cpp`);
  - the references of the reused upstream pages to `window`, `applicationWindow()` and `globalDrawer`.
- Parity: against `DiscoverWindow.qml`, `DiscoverDrawer.qml`, `BrowsingPage.qml`, `ApplicationPage.qml` and `GridApplicationDelegate.qml` at v6.5.5.
- C++, tests and tooling:
  - every C++ and CMake change, the desktop and metainfo files;
  - `RepoCatalogFallbackTest`;
  - `tools/check.sh`, `tools/build-mageia.sh`, `tools/screenshots.qml`;
  - `po/fr/souk.po` against the code and against the 64 upstream catalogues.
- Docs: the claims of README, DESIGN.md, CHANGELOG.md, STATE.md and docs/TESTING.md that touch this axis.

Run (Ubuntu 26.04 container, Qt 6.10.2, KF 6.24):

- the build, the unit test and `tools/check.sh`;
- qmllint with default settings;
- `souk --test` scripts: focus chain, every page, RTL with `-reverse`, widths and text metrics in French;
- `qmltestrunner` reproductions;
- desktop and metainfo validation.

Three sub-agents reviewed the application page, the window, and the C++ in parallel. Their findings were merged and de-duplicated, and each High and every runtime claim was checked again.

Not examined, and why:

- **Anything against real PackageKit, dnf5 or a Mageia catalog:** the mirrors are refused by the sandbox proxy. CODE-01, CODE-12, CODE-13 and CODE-14 therefore stay "read" or "hypothesis". KF 6.22 itself was not available, so Kirigami behaviour was checked against 6.24 and the 6.22 sources.
- **Flatpak with a real remote, firmware, touch input, a screen reader (Orca), and the visual rendering:** rendering is for a human; the RTL screenshots only confirmed that the Explore page is mirrored.
- **The upstream pages reused as they are** (Installed, Updates, Sources, About, the search list) were checked only for their contract with the window.
- **`appiumtests/`:** upstream, and already known as not adapted.

## Counter-check

Each High was re-examined after the report was written:

- **CODE-01:** kept as High. The code path is certain: no enabled-repository filter, and unresolved resources are not hidden by the default filter. The trigger (dnf5 keeping a disabled repository's metadata) is a hypothesis, which is why the certainty says so.
- **Tab labels untranslated** (proposed as High by a sub-agent): lowered to Medium and merged into CODE-03. The labels still work and the target user is French; it is a translation regression, not a lost function.

Hypotheses withdrawn after running them (2):

- **TypeError at start-up through `SoukDrawerStub.searchHeader` with `--mode`:** the six `--mode` logs of `tools/check.sh` contain no `TypeError` and no `SoukDrawerStub` line.
- **"Clicking the menu button while the menu is open reopens it":** a `qmltestrunner` reproduction closes the menu with the `org.kde.desktop` style used on Plasma; it reopens only with Fusion.

## Keep

- The `souk --test` and headless approach of `tools/check.sh` is a good base, and it runs clean. The same scripts found three of the bugs above in minutes.
- `RepoCatalogFallback` is a pure, separately linked library with explicit directories, tested against real AppStream with a reproduction of the dnf5 cache layout. It refuses links and `..` in archives and writes atomically.
- The upstream edits are tiny (`DiscoverObject.cpp` 1 line, `Navigation.qml` 2, `qmldir` 1). Everything below the application page header and all the dialogs are byte-identical to upstream, which keeps merges cheap.
- Every upstream string kept with `i18n()` matches its translated msgid and context (checked against `po/fr/plasma-discover.po`). Colours come from `Kirigami.Theme` only, and the layout mirrors correctly in right-to-left.
- The search fix in the PackageKit backend is correct and loses no result; it is worth sending upstream.

## Start here

1. **CODE-03:** go back to the upstream `i18n()` strings for the tabs and tile captions (S; 63 languages recover their labels).
2. **CODE-02, CODE-04 and CODE-06:** banner reachable by keyboard, a single Alt shortcut per tab, and the selected tab returns to its root (S each; three broken interactions on the main screen).
3. **CODE-01:** limit the fallback to enabled repositories, after confirming on the Mageia machine that unticking Nonfree leaves its metadata (M).
4. **CODE-19 and CODE-20:** make `tools/check.sh` open the application and category pages and fail on new qmllint notes (M; it is what would have caught most of this report).
5. **CODE-12 and CODE-13:** move the icon extraction off the main thread and stop the load handler from carrying on with a pool that is being replaced (M).
