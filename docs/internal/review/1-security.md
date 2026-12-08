<!--
SPDX-FileCopyrightText: 2026 Souk contributors
SPDX-License-Identifier: CC0-1.0
-->

# External review 1/4: security and privacy

## 1. Header

- Axis: security and privacy (privileges, files, network, identity and
  coexistence, scripts and build chain, public repository).
- Branch examined: `claude/elegant-faraday-nlmvyz` (designated as active by
  the "Reprise" block of its `docs/internal/STATE.md`), commit
  `2b2646118cf31b94e3f6033295dbe515d53e0ad1`. Upstream base: tag `v6.5.5`.
  Scope: `git diff v6.5.5...HEAD` (57 files, 12 commits).
- Date: 2026-12-07.
- Method: code reading of everything Souk changed, plus runs of Souk and of
  pristine Discover 6.5.5 built from the same tree in a `mageia:10` container
  (real `packagekitd` with the dnf5 backend, polkit, Xvfb). Certainty levels:
  verified (executed or reproduced), read (seen in the code), hypothesis.
- Result: 0 Critical, 0 High, 5 Medium, 7 Low. See "Counter-check" at the end
  of section 3 for what was refuted or downgraded.

## 2. Table

| ID | Severity | Area | File:line | Title | Certainty | Effort | Already known |
|----|----------|------|-----------|-------|-----------|--------|---------------|
| SEC-01 | Medium | Catalog trust | `libdiscover/backends/PackageKitBackend/PackageKitBackend.cpp:329-338`, `RepoCatalogFallback.cpp:154-180` | The whole store content now comes from repository metadata that Mageia does not authenticate | read | M | no |
| SEC-02 | Medium | Privacy | `discover/qml/SoukWindow.qml:65-69`, `discover/qml/Feedback.qml:40-44`, `discover/main.cpp:149` | Souk sends KUserFeedback telemetry to telemetry.kde.org under a product id of its own, with prompts that speak for KDE | verified | S | no |
| SEC-03 | Medium | Files | `libdiscover/backends/PackageKitBackend/RepoCatalogFallback.cpp:51-63`, `:66-103` | The icon archive is extracted without any limit on size or number of entries, in memory, on the GUI thread | verified | S | no |
| SEC-04 | Medium | Catalog trust | `libdiscover/backends/PackageKitBackend/RepoCatalogFallback.cpp:169-178` | Catalogs of disabled or removed repositories keep being loaded | verified | S | no |
| SEC-05 | Medium | Coexistence | `notifier/DiscoverNotifier.cpp:183`, `:196` | The notifier does not see that Souk is running: its guards against notifying and against unattended updates no longer hold | read | M | partly (`STATE.md:255` only says the click opens Discover) |
| SEC-06 | Low | Catalog trust | `libdiscover/backends/PackageKitBackend/RepoCatalogFallback.cpp:129-132`, `:154-180` | PackageKit's cache is trusted without checking its owner or mode | verified (mechanism) | S | no |
| SEC-07 | Low | Files | `libdiscover/backends/PackageKitBackend/RepoCatalogFallback.cpp:106-126` | All repositories with the same origin share one icon directory; nothing is ever removed | verified | S | no |
| SEC-08 | Low | Identity | `discover/CMakeLists.txt:117-122` | Souk registers itself as handler of `snap:` links although it has no Snap backend | verified | S | no |
| SEC-09 | Low | Identity | `libdiscover/backends/FwupdBackend/FwupdBackend.cpp:47`, `libdiscover/resources/discoverabstractnotifier.notifyrc:3` | Souk still presents itself as Discover to LVFS and to the notification system | read | S | partly (`STATE.md:250-254`, strings only) |
| SEC-10 | Low | Privacy, docs | `README.md`, `docs/` | No document says which third-party servers Souk contacts | verified | S | no |
| SEC-11 | Low | Scripts | `tools/check.sh:216-225` | The "headless" check is not hermetic: every run contacts autoconfig.kde.org and odrs.gnome.org | verified | S | no |
| SEC-12 | Low | Public repository | commit messages of the 12 Souk commits | Every public commit carries a `Claude-Session:` URL | verified | S | no |

## 3. Details

### SEC-01 (Medium): the store content comes from unauthenticated repository metadata

- Problem: when the system has no AppStream catalog (always the case on
  Mageia 10), `PackageKitBackend::reloadPackageList()` gives AppStream the
  catalogs found in `/var/cache/PackageKit/<release>/metadata/*/repodata/`
  (`PackageKitBackend.cpp:329-338`, `RepoCatalogFallback.cpp:154-180`).
  Mageia's dnf repositories authenticate packages, not metadata.
- Why it matters: whoever controls a mirror, or the path to a mirror served
  over plain HTTP, controls every name, summary, description, homepage and
  donation link, screenshot URL and icon that Souk shows, and which package
  name each entry installs (limited to packages signed by Mageia). The same
  data is parsed in the user's session (libappstream, KTar, Qt image
  loaders). Attack in one sentence: a malicious mirror serves a modified
  `repomd.xml` and catalog so that Souk shows a well-known application with
  attacker-chosen links, text and target package. On Mageia, unmodified
  Discover never reads this data (it shows no application at all), so the
  exposure is brought by the fallback.
- Evidence (verified for the configuration, not for the attack):
  `mageia-repos-10-2.mga10`, `/etc/yum.repos.d/mageia-x86_64.repo`:
  `mirrorlist=https://www.mageia.org/mirrorlist/?...`, `gpgcheck=1`,
  the `metalink=` line is commented out, there is no `repo_gpgcheck`.
  With a mirrorlist the checksums of the catalog are only those of the
  `repomd.xml` the mirror itself serves. Whether the list contains HTTP
  mirrors could not be checked (host blocked here): hypothesis.
- Suggested fix: write the trust model down (who can write this data) and
  decide with Mageia: a signed `appstream-data` package, or `metalink`/
  `repo_gpgcheck`. Meanwhile apply SEC-03 and SEC-04, which bound the damage.

### SEC-02 (Medium): telemetry to KDE under Souk's own product id

- Problem: `SoukWindow.qml:65-69` still loads `Feedback.qml`, whose
  `UserFeedback.Provider` posts to `https://telemetry.kde.org/`
  (`Feedback.qml:40`) at the level of Plasma's global feedback setting
  (`Feedback.qml:44`, `DiscoverObject.cpp:113-114`). The provider has no
  explicit product id, so it derives one from the new identity
  (`main.cpp:130`, `:149`): `io.github.vertours.souk`.
- Why it matters: a user who agreed to send statistics about KDE software
  now also sends system information and usage statistics of a non-KDE
  program to KDE's server, every 7 days (`Feedback.qml:38`), under an id KDE
  never registered. The texts shown say "Sends anonymized usage information
  to KDE so we can better understand our users" and "You can help us
  improving this application" (`Feedback.qml:15`, `:58`): neither is true
  for Souk. Nothing in the repository mentions it.
- Evidence (verified): after a few runs,
  `~/.local/state/UserFeedback.io.github.vertours.souk` exists next to
  `UserFeedback.org.kde.discover`, and `~/.config/KDE/UserFeedback.conf` has
  a `LastEncouragement` entry. With `[Global] FeedbackLevel=64` in
  `~/.config/PlasmaUserFeedback` and
  `QT_LOGGING_RULES=org.kde.UserFeedback.debug=true`, the log of Souk says
  `org.kde.UserFeedback: failed to probe user feedback submission
  interface: "Proxy denied connection"` (telemetry.kde.org is blocked in the
  test environment), and the state file gains
  `StatisticsCollectionMode=DetailedUsageStatistics`. Default level is
  `NoTelemetry` (`discover/plasmauserfeedback.kcfg:5`): opt-in only.
- Suggested fix: do not load `Feedback.qml` in Souk (`active: false`, or
  build without KUserFeedback); `SourcesPage.qml:29` already falls back to
  `configureUpdatesAction`.

### SEC-03 (Medium): icon archive extracted without limits

- Problem: `extractIcons()` walks every entry of
  `*-appstream-icons.tar.gz` and `writeEntry()` reads each file completely
  into memory (`KArchiveFile::data()`, `RepoCatalogFallback.cpp:61`) before
  writing it under `~/.cache/souk/packagekit-swcatalog/icons/`. There is no
  cap on the size of an entry, on the total, or on the number of entries, and
  the call chain runs on the GUI thread at every start
  (`PackageKitBackend.cpp:334`). If extraction fails the stamp is not
  written (`RepoCatalogFallback.cpp:123`), so it is retried at each start.
- Why it matters: a 400 KB archive is enough to write hundreds of megabytes;
  a 100 MB one can exhaust the memory or fill the home partition. Attack in
  one sentence: a repository (see SEC-01, or any third-party repository the
  user enabled) publishes a compression bomb as icon archive, and Souk
  freezes or fills the disk at each start without the user installing
  anything from it.
- Evidence (verified): a 408 091 byte archive containing one 400 MB entry of
  zeros, placed as `0000evil-appstream-icons.tar.gz` in the `repodata`
  directory of the updates repository. Result after starting Souk:
  `64x64/big.png` of 419 430 400 bytes in the cache (`du`: 414M), peak
  memory `VmHWM: 598316 kB` against `291328 kB` for a normal start.
- Suggested fix: refuse entries above a small size (icons are a few
  kilobytes), cap the total and the count, stream instead of `data()`, and
  move the extraction off the GUI thread.

### SEC-04 (Medium): catalogs of disabled repositories are still loaded

- Problem: `RepoCatalogFallback::find()` takes every directory present in
  PackageKit's metadata cache (`RepoCatalogFallback.cpp:171-178`). It never
  asks which repositories are enabled, and PackageKit keeps the directory of
  a repository after it is disabled.
- Why it matters: a user who disables or removes a repository because they
  no longer trust it still gets its applications, links, icons and
  screenshot URLs in Souk, and Souk still fetches those screenshots.
  Entries of that repository look installable and are not.
- Evidence (verified): `enabled=0` set for `updates-x86_64`
  (`dnf repolist` then lists `mageia-x86_64` only), `packagekitd` and Souk
  restarted, F5 pressed, 45 s wait:
  `~/.cache/souk/packagekit-swcatalog/xml/updates-x86_64-4587b5222c8d8194.xml.gz`
  is still there and `install()` keeps it in `wanted`.
- Suggested fix: keep only the repositories PackageKit reports as enabled
  (`PackageKit::Daemon::getRepoList()`, already used by
  `PackageKitSourcesBackend`), matching on the repository id that prefixes
  the directory name.

### SEC-05 (Medium): the notifier does not know Souk

- Problem: the system tray notifier (the one of Mageia's `discover` package,
  same code as `notifier/` here) decides whether to notify, and whether to
  start an unattended update, by asking if the D-Bus name `org.kde.discover`
  is taken (`notifier/DiscoverNotifier.cpp:183`, `:196`). Souk owns
  `io.github.vertours.souk`.
- Why it matters: with "apply updates automatically" enabled in System
  Settings, the notifier can start `plasma-discover --headless-update` while
  the user is installing or removing something in Souk; update notifications
  are shown while Souk is open, and their button opens Discover
  (`DiscoverNotifier.cpp:122`, `:134-136`). The user ends up with two
  package managers acting at once and an update they did not start from the
  program they are using. PackageKit serialises transactions, so this is
  confusion and surprise, not corruption.
- Evidence (read): the two lines above; the D-Bus names owned by Souk listed
  on a live session (`io.github.vertours.souk` only). `STATE.md:255-256`
  documents only "starts Discover, not Souk, when its notification is
  clicked". Not reproduced: the notifier needs a full Plasma session.
- Suggested fix: document the unattended-update case now; later either ship
  a notifier that knows both names or propose upstream a list of names.

### SEC-06 (Low): PackageKit's cache trusted without checking who can write it

- Problem: the fallback reads catalogs and archives from
  `/var/cache/PackageKit` (`RepoCatalogFallback.cpp:129-132`) and links to
  them, assuming only root can write there. Nothing checks owner or mode.
- Why it matters: PackageKit's dnf5 backend creates these directories and
  files with the umask of the daemon. If the daemon ever runs with a
  permissive umask, any local user can plant a catalog and an icon archive
  that the Souk of another user loads (SEC-01 and SEC-03 without any
  network position).
- Evidence (verified for the mechanism): in the test container
  `packagekitd` was started by hand with umask 0000 and created
  `drwxrwxrwx root root /var/cache/PackageKit/10/metadata/...` and
  `-rw-rw-rw-` catalog files. Under systemd the default umask is 0022 and
  the tree should be 0755: not checked on a real machine (hypothesis).
- Suggested fix: skip any repository directory or file not owned by root or
  writable by group or others, and log it.

### SEC-07 (Low): one shared icon directory, never cleaned

- Problem: icons go to `icons/<origin>/` where `origin` is read from the
  catalog itself (`RepoCatalogFallback.cpp:34-43`, `:108-112`). Mageia's core
  and updates catalogs both say `origin="Mageia.Org"`, so both archives are
  extracted into the same directory, and a file is never removed.
- Why it matters: any repository can claim the origin of another one and
  replace its icons (icon spoofing of official applications); files of old
  or hostile archives stay forever (the 400 MB file of SEC-03 stayed after
  the archive was taken away).
- Evidence (verified): `icons/Mageia.Org/` contains
  `.mageia-x86_64-….stamp` and `.updates-x86_64-….stamp` side by side.
- Suggested fix: extract into a directory per repository and expose it to
  AppStream by a link named after the origin; delete the directory when the
  stamp changes.

### SEC-08 (Low): handler of `snap:` links without a Snap backend

- Problem: `discover/CMakeLists.txt:117-122` installs
  `io.github.vertours.Souk.snap.desktop` (`x-scheme-handler/snap`)
  unconditionally, as upstream does. Souk's scope is RPM and Flatpak.
- Why it matters: once Souk is installed system-wide, a `snap:` link on a
  web page opens Souk, which can do nothing with it. Each needless handler
  is one more way for a web page to start a program that talks to
  PackageKit. `InitialPreference=4` (5 for Discover) keeps Discover first
  when both are installed, which is the right choice.
- Evidence (verified): installed file list of the build; the desktop file
  contains `MimeType=x-scheme-handler/snap;` and `Exec=souk %U`.
- Suggested fix: install the Snap handler only when the Snap backend is
  built; the Debian branch (`:124-130`) can go too.

### SEC-09 (Low): Souk still introduces itself as Discover to third parties

- Problem: firmware metadata requests carry the user agent
  `plasma-discover/<version>` (`FwupdBackend.cpp:47`); notifications of the
  backends are filed under `DesktopEntry=org.kde.discover`
  (`discoverabstractnotifier.notifyrc:3`).
- Why it matters: LVFS statistics and the notification history attribute
  Souk's activity to Discover; notification settings of Discover silently
  apply to Souk.
- Evidence (read).
- Suggested fix: use the application name for the fwupd user agent; give
  the notifyrc a Souk desktop entry when Souk gets its own notifier story.

### SEC-10 (Low): no statement of what Souk sends where

- Problem: `README.md` is Discover's, unchanged; `DESIGN.md`, `CHANGELOG.md`
  and `docs/` never mention the network.
- Why it matters: at each start Souk contacts `autoconfig.kde.org`
  (featured list, `discover/FeaturedModel.cpp:35`, `:52`) and
  `odrs.gnome.org` (ratings); each application page sends a stable
  pseudonymous `user_hash` with the application id to ODRS and loads
  screenshots from hosts named by the catalog (134 of 2 026 over plain HTTP
  in Mageia's two catalogs); add-ons come from `store.kde.org`; telemetry is
  SEC-02. A user of a "Mageia" store has no way to know that KDE and GNOME
  servers see their activity.
- Evidence (verified): log lines
  `job URL = QUrl("https://autoconfig.kde.org/discover/featured-5.9.json")`
  and `QUrl("https://odrs.gnome.org/1.0/reviews/api/ratings")` on every run;
  `zcat …-appstream.xml.gz | grep -o '<image[^>]*>http://' | wc -l` gives
  131 + 3.
- Suggested fix: a short `docs/PRIVACY.md` listing each host, what is sent
  and how to turn it off; link it from the About page later.

### SEC-11 (Low): `tools/check.sh` talks to the network

- Problem: the headless runs (`tools/check.sh:216-225`, also the identity
  and screenshot steps) start the real program, which fetches the featured
  list and the ratings whatever the backend.
- Why it matters: a check described as headless and private (own HOME, own
  D-Bus session, dummy backend) still tells two third-party servers that a
  build machine ran Souk, and its result can depend on the network.
- Evidence (verified): `check-logs/run-browsing.log` of a run of
  `tools/check.sh` contains the two URLs quoted in SEC-10.
- Suggested fix: point the featured URL at a local file for the check, and
  make the ratings fetch skippable by an environment variable.

### SEC-12 (Low): session URLs in public commit messages

- Problem: the 12 Souk commits end with
  `Claude-Session: https://claude.ai/code/session_…` (two distinct ids).
- Why it matters: the links need the owner's account to open, so nothing
  leaks today, but they are permanent public identifiers of private working
  sessions.
- Evidence (verified): `git log v6.5.5..HEAD --format=%b | grep
  Claude-Session | sort | uniq -c`.
- Suggested fix: owner's decision (see section 7). The commit that adds this
  report carries one too.

### Counter-check of Critical and High

No finding is left at Critical or High. Three candidates were challenged:

- Removed (1): "world-writable PackageKit cache lets any local user inject a
  catalog" was drafted as Critical. The permissions came from the test
  harness (daemon started with umask 0000). What remains is SEC-06.
- Downgraded (2): SEC-01 was drafted as High. It needs control of a mirror
  or of the network path, packages stay signed, and whether HTTP mirrors are
  served is not verified: Medium. SEC-02 was drafted as High ("misleading").
  It only acts after an explicit opt-in in System Settings: Medium.
- Refuted before writing: path traversal in the icon extraction. A hostile
  archive (`../../…`, absolute path, `64x64/../../…`, symbolic link, hard
  link, link used as a directory, FIFO, setuid mode bits, forged stamp file)
  wrote nothing outside `icons/<origin>/`, no link and no special mode.

## 4. Upstream

Same behaviour in Discover 6.5.5; listed because Mageia or Souk's fallback
makes them reachable.

- Screenshots over plain HTTP: 134 `<image>` URLs of Mageia's catalogs start
  with `http://`. They are fetched when an application page opens; a network
  observer learns which page is viewed and can replace the picture. Only
  reachable on Mageia since Souk shows applications (verified count).
- ODRS: `user_hash` is a salted hash of login name and `/etc/machine-id`
  (`libdiscover/appstream/OdrsReviewsBackend.cpp:115-128`), sent with locale,
  distribution and application id for each page (`:148-161`). Read.
- Any program on the session bus can drive the window:
  `org.kde.KDBusService.CommandLine` on `/io/github/vertours/souk` accepts
  the full command line, including `--headless-update` and
  `--local-filename` (`discover/main.cpp:199-213`). Verified by
  introspection. On Mageia 10 polkit answers `yes` to
  `org.freedesktop.packagekit.system-update` and `trigger-offline-update`
  for an active local session (verified with `pkaction`), so an update
  started that way asks nothing. Install and remove ask for the
  administrator password (`auth_admin_keep`).
- `souk --test file.qml` loads any QML file (`discover/main.cpp:231-236`).
- The featured list is whatever `autoconfig.kde.org` serves, or the URL in
  `/usr/share/discover/featuredurlrc` (`discover/FeaturedModel.cpp:28-41`).
  Souk gives it the banner, the most visible place of the window.
- PackageKit's dnf5 backend creates its cache with the umask of the daemon
  (see SEC-06).

## 5. Seen outside my scope

- `README.md` still sends users to KDE's Bugzilla and KDE Discuss for
  problems with what is now Souk (docs).
- Searching from an application page opened from a list loses the query and
  shows an empty "Search" page (`discover/qml/SoukHeader.qml`, verified in a
  run; Discover finds the result).
- The rows of Explore stay as they were when the fallback catalog arrives
  later in the session (verified once).
- One catalog file anywhere in the system directories disables the whole
  fallback (`RepoCatalogFallback.cpp:146-152`): a single third-party package
  shipping one would empty Explore again.
- `find()` takes the alphabetically first `*-appstream*.gz` of a repository
  (`RepoCatalogFallback.cpp:45-49`): with two generations in the cache it
  may be the old one.
- The pool is now replaced at run time (`reloadIfRepoCatalogsChanged()`):
  lifetime of raw `AppStream::Pool` pointers deserves a look.
- Icon extraction and catalog preparation block the GUI thread at start.
- The About page says "Souk 6.5.5" and "© 2010-2025 Plasma Development
  Team".

## 6. Root causes

1. The identity was changed by renaming, without listing what the name
   feeds (SEC-02, SEC-05, SEC-08, SEC-09). Rule for `CLAUDE.md`: "Before
   changing a name, id or domain, grep every consumer of the old one
   (`org.kde.discover`, `plasma-discover`, application name, organisation
   domain) and write each outward effect (network, D-Bus, files, other
   programs) in STATE.md, with the decision taken for it."
2. A new source of data was wired in without saying who can write it
   (SEC-01, SEC-03, SEC-04, SEC-06, SEC-07). Rule: "Code that reads data
   coming from outside the process states in a comment who can write that
   data, bounds every size and count, and has a test with hostile input."
3. Upstream documents were kept as they are (SEC-10, README). Rule: "Every
   host the program contacts is listed in docs/PRIVACY.md; a new URL in the
   code comes with a line there."
4. "Verified" meant the happy path with the dummy backend (SEC-04, SEC-11).
   Rule: "A 'verified' in STATE.md names the command, the backend and the
   environment; a check that needs the network says so."

## 7. Questions for the owner

1. Should Souk send telemetry to KDE at all (SEC-02)?
2. Featured list and reviews: keep KDE's and GNOME's servers, use your own
   list, or none (SEC-10)?
3. Is a catalog taken from unsigned repository metadata acceptable, or do
   you want to ask Mageia for a signed catalog first (SEC-01)?
4. Is Souk meant to stay in a private prefix, or to be packaged into `/usr`
   one day? Handlers, notifier and file conflicts depend on it (SEC-05,
   SEC-08).
5. Who owns update notifications while Souk and Discover are both installed
   (SEC-05)?
6. Do you want the `Claude-Session:` trailers in public commits (SEC-12)?
7. To check, not verified here: a GNOME-world project also named "Souk"
   (a Flatpak store with a `souk` program) may exist; if so, is the name
   settled?

## 8. Coverage

Examined:

- Every C++, CMake, desktop, metainfo and script file of
  `git diff v6.5.5...HEAD`; the Souk QML for sinks (links opened, rich text,
  remote sources, calls that install or remove) and for dialogs or warnings
  dropped from the upstream pages (none found: `SoukWindow.qml` keeps the
  dialogs of `DiscoverWindow.qml`, the licence warning is kept and shows the
  worst licence type).
- `RepoCatalogFallback` with a hostile archive on the real code path
  (section 3, counter-check), with a disabled repository, and its unit test.
- Session D-Bus surface of a running Souk; polkit defaults of Mageia 10 for
  PackageKit; desktop files of Souk against those of Mageia's `discover`
  package; telemetry state files and a forced submission attempt.
- `tools/build-mageia.sh` and `tools/check.sh` line by line (quoting,
  `set -euo pipefail`, `su`/`sudo`, removals, what is executed); one full
  run of `tools/check.sh` (passes).
- The 12 Souk commits: authors, messages, added lines, deleted files, the 18
  screenshots and their PNG metadata. No secret, no personal path, no
  e-mail, no host name; screenshots show the dummy backend only.

Not examined, and why:

- Firmware updates, offline updates being applied, the notifier at work,
  Plasma add-ons (KNewStuff), Flatpak with a real remote, crash reporting
  (KCrash, DrKonqi): they need a real Plasma session, hardware, systemd or
  hosts blocked in the test environment (`dl.flathub.org`,
  `api.kde-look.org`, `cdn.fwupd.org`, `telemetry.kde.org`,
  `www.mageia.org`). SEC-05 is therefore "read".
- Permissions of `/var/cache/PackageKit` and the content of Mageia's
  mirrorlist on a real machine (SEC-01, SEC-06 keep a hypothesis part).
- Upstream code Souk did not touch, beyond what the findings needed.
- `po/fr/souk.po` (translations only) and the look of the pages.

Test environment: `mageia:10` container, `packagekitd` 1.3.5 and `polkitd`
started by hand, X server Xvfb, software rendering, one unprivileged user.
Nothing in the repository was modified; test files were placed in the
container only and moved away afterwards.

## 9. Keep

- Icon extraction refuses links and anything that is not a plain file name
  at two levels; the hostile archive wrote nothing outside its directory.
- Own D-Bus name, configuration and cache; `discoverrc` is only read, for
  the offline-update setting of System Settings.
- The QML rewrite adds no new place where a link or remote content from a
  catalog is opened, and keeps every confirmation dialog of Discover.
- Scripts: `set -euo pipefail`, quoted variables, private HOME, XDG
  directories and D-Bus session for the runs, no download piped to a shell,
  dependencies from signed distribution packages only.
- A clean public history: no secret or personal data in 12 commits.

## 10. Start here

1. SEC-02: stop loading `Feedback.qml` (one line), until question 1 is
   answered.
2. SEC-03: cap entry size, total size and entry count of the icon archive.
3. SEC-04: load only the catalogs of enabled repositories.
4. SEC-01: write the trust model of the catalog and raise it with Mageia;
   add the owner and mode check of SEC-06 at the same time.
5. SEC-05: document the unattended-update case in STATE.md and TESTING.md,
   then decide who notifies (question 5).
