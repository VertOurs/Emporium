<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Manual tests on Mageia 10

The automatic check (`tools/check.sh`) proves that the interface loads
without QML errors on a fake catalogue, and runs the keyboard paths of
`tools/tests/interactions.qml` on it. `tools/check-real.sh` then plays the
owner's acceptance test on the real PackageKit and Flatpak, in a throw-away
container: see "Scripts on the real backends" and the table "Acceptance
test: what is automatic" at the end of this file. The checklist below needs
a real Plasma session and has to be done by hand. Lines marked (s) were
run by a script on the fake catalogue; the others were not run by the author
of this file and describe what is expected.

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
- [ ] Four tabs at the top: Explore, Installed, Updates, Plasma. No sidebar.
- [ ] (s) Narrow the window: the tabs move to the bottom, the search field stays.
- [ ] Menu button (top right): Settings and About both work.
- [ ] (s) Ctrl+F focuses the search field; typing on a page starts a search.

Explore

- [ ] (s) "Mageia Selection" shows well-known applications (20 with Flathub
      added) and a card opens its application.
- [ ] "Categories" tiles appear. If the page
      says "Unable to load applications", run `rpm -q libdnf5-plugin-appstream`
      (it must be installed, `tools/build-mageia.sh deps` does it) and
      `appstreamcli status`: `Catalog XML: 0` means the catalog is not there
      yet; `systemctl restart packagekit`, then press F5 and wait a minute.
- [ ] A category tile opens the category; sub-category chips filter further.
- [ ] (s) The Plasma tab shows the kinds of Plasma add-ons (see below).
- [ ] (s) Menu, "Show Reviews": off at first (no stars, no reviews on an
      application page); on, the reviews of an application appear, and the
      stars after the next start.

Search

- [ ] Search "firefox" from Explore: results appear. The results page has no
      back button; the Explore tab goes back.
- [ ] (s) Empty the search field and press Enter: back to Explore.
- [ ] (s) Open a result, type another search in the header: the new results
      appear (the text is not lost).
- [ ] (s) In a category, search, then click a sub-category chip: the search is
      kept in the sub-category.
- [ ] Search inside Installed only filters the installed applications.

Install, remove (pick a small application, e.g. `kcalc`)

- [ ] The application page shows the header, the Install button, the tiles
      (version, size, license, age rating), screenshots and reviews.
- [ ] Install: password prompt, progress shown, the button becomes Remove,
      Launch appears and starts the application.
- [ ] The application is listed in Installed, next to the RPM applications
      that were already there (the page must not be empty).
- [ ] Remove: the button comes back to Install.
- [ ] (s) While a task runs, Tab reaches Cancel (it takes the place and the
      keyboard focus of the Install or Remove button) and Space cancels.
- [ ] Mageia 10: Cancel is grey while the password window is open, and as
      soon as the download or the removal of an RPM has started
      (PackageKit's dnf5 backend cannot stop there); the task ends as
      installed or removed, never as "cancelled".
- [ ] `dnf install kcolorchooser`, with Flathub added: a search for
      kcolorchooser gives one entry, marked as installed; its page says
      "From Mageia" and offers Remove; it is listed in Installed.
- [ ] Firefox installed as an RPM, with Flathub added (start Emporium again
      after adding Flathub): a search for firefox gives one "Firefox",
      marked as installed; its page says "From Mageia", offers Remove and
      Launch, and its source button lists Flathub too.
- [ ] An application available as RPM and as Flatpak (Pinta, Shotwell, with
      Flathub added): one entry in the search results; on its page the source
      button under Install lists both, and switching changes the page.
- [ ] Menu, Settings, "Preferred Source": Flatpak is selected on a new
      installation; select Mageia, search the same application again: the
      entry is the Mageia one. `grep currentApplicationBackend
      ~/.config/emporiumrc` shows the choice.
- [ ] (s) License tile: a click lists the licenses with links to their texts,
      and explains the ones that are not free. Age rating tile: a click
      shows the details when there are some, and does nothing otherwise.

Updates

- [ ] The tab shows the number of updates; the page lists them.
- [ ] Untick one update, "Update Selected" only installs the others.
- [ ] "Update All" runs to the end; progress is visible on every tab. While
      the package manager gives no percentage, the line at the bottom says
      "Tasks" without a number and its bar moves without a value.
- [ ] Firmware updates (if the machine has any) are listed here too.
- [ ] (s) F5, or "Refresh" on the Updates page, downloads the lists again (there
      is no "Refresh" entry in the menu any more).

Plasma add-ons (KNewStuff)

- [ ] Plasma tab: open "Plasma Widgets" (or another kind).
- [ ] Install one widget, check that it shows up in "Add Widgets…" on the
      desktop, then remove it from Emporium.

Sources

- [ ] Menu, Settings: the dnf repositories of Mageia (not the urpmi media:
      they are configured separately) and the Flatpak remotes are listed.
- [ ] (s) Switch a source off then on again.
- [ ] (s) Flathub is one switch with the Flatpak logo: on adds the remote
      (a sign of work shows while the list of its applications is
      downloaded), off removes it, on adds it again. `flatpak remotes` in a
      terminal agrees each time.
- [ ] (s) Turning Flathub on asks "Where to Install Flatpak Applications":
      "For me only (recommended)" adds it without a password (`flatpak
      remotes --user`), and applications installed from it ask no password.
- [ ] (s) Advanced Settings, Flatpak, "Add Source…": an address ending in
      `.flatpakrepo`, or a file chosen with "Choose a File…", adds the
      repository.
- [ ] `flatpak remote-delete flathub`, then `flatpak remote-add flathub
      https://dl.flathub.org/repo/flathub.flatpakrepo` in a terminal while
      Emporium runs: the switch follows within a few seconds, and the
      applications of Flathub are found again without a restart.
- [ ] (s) "Non-free software and codecs": at the click a sign of work shows
      next to the switch with "1 of 4", then "2 of 4"…; the switch moves
      once, at the end, when turning on and when turning off.

Command line (same options as Discover)

- [ ] `tools/build-mageia.sh run --mode update` opens Updates.
- [ ] `tools/build-mageia.sh run --search kate` opens the results.
- [ ] `tools/build-mageia.sh run --application appstream://org.kde.kate.desktop`
      opens the page of Kate (the identifiers of Mageia's catalog end in
      `.desktop`).
- [ ] (s) `tools/build-mageia.sh run --category Games` opens Games with its
      sub-category chips, on top of Explore.

Report each failure with the page, the steps and the terminal output.

## Scripts on the real backends (test bench only)

`tools/check-real.sh` runs the scripts of `tools/tests/real/` on the real
backends: PackageKit with dnf5, and Flatpak with Flathub. It really installs
and removes packages, turns repositories on and off, and adds and removes
Flatpak remotes: it only runs as root in a throw-away `mageia:10` container
(it refuses anything else), never on a machine in use. The job `real` of the
continuous integration runs it on every pull request.

```sh
tools/check.sh                   # as an unprivileged user: the build
tools/check-real.sh              # as root: every scenario, about 30 minutes
tools/check-real.sh --list       # the names of the scenarios
tools/check-real.sh rpm-install  # one scenario; it prepares its own state
```

What it does (run on 15 Dec. 2026 in the bench of
`docs/internal/STATE.md`, "Bench of the quality lot": 17 scenarios passed;
on 19 Dec., "First-launch refresh lot": 32 scenarios passed in 29 minutes):

- The bench: the system bus, `polkitd` with a rule that logs every request
  and answers yes to the test user (a container has no session, so no
  password window can show), an unprivileged user with its own home.
- For each scenario, the starting state (a package installed or not with
  `dnf`, Flathub absent, added for the user or for the whole computer), then
  `emporium --test SCRIPT.qml --backends NAMES` as that user.
- Each script checks itself: every expectation below is one line "ok:" or
  "MISMATCH:" in its log, and it ends with "RESULT: PASS" and code 0, or
  "RESULT: FAIL" and code 1 (`tools/tests/real/Verdict.qml`).
- `tools/check-real.sh` adds what a script cannot see: what `rpm`, `dnf5
  repolist` and `flatpak` say afterwards, the lines of the log, the absence
  of QML errors, and the requests made to polkit. A request "needs a
  password" when the policy of its action does not say `yes` for an active
  session (`pkaction --verbose`); on a real session the answer can be kept
  for a while, so the number of password windows can be lower than the
  number of requests.

The scenarios, in order, and what each one expects:

| Scenario | Script, backends, starting state | Expected |
|---|---|---|
| `pages` | `pages.qml`, PackageKit and Flatpak, in French, no Flathub, `/etc/urpmi/urpmi.cfg` with the media of an installation disc (put back afterwards) | Explore shows category tiles and the selection, the categories above; About shows "Basé sur KDE Discover 6.5.6" in the upper half of the page; the log has "urpmi alignment: urpmi uses no online Tainted or Nonfree medium (left out: 1 medium/media of the installation disc, which urpmi never updates: Nonfree Release (Installer))" |
| `selection-without-flathub` | `selection-cards.qml`, PackageKit, firefox installed (RPM), Flathub removed | at least 13 cards, every one an application a catalogue describes, none with the generic icon; no card for firefox, thunderbird, gimp or krita, which Mageia packages without a description (lot 16) |
| `installed-icon` | `installed-icon.qml`, PackageKit, kcolorchooser installed as an RPM, Flathub removed | the page of KColorChooser is the installed one, from Mageia; the log says that its icon is the one its installed desktop file names ("InstalledDesktopIcon: the metadata of "kcolorchooser" has no icon - using "kcolorchooser" of "org.kde.kcolorchooser.desktop"") |
| `group-switch` | `group-switch.qml`, PackageKit, the non-free repositories off | two clicks on "Non-free software and codecs": each time the sign of work shows, the count goes from "1 of 4" to "4 of 4", the switch moves once, at the end; `dnf5 repolist` is the same before and after; 8 requests to polkit (`system-sources-configure`) |
| `rpm-install` | `cancel-late.qml`, PackageKit, kmines not installed | at 50 % Cancel is off; the task ends as done, not as cancelled; `rpm -q kmines`: installed; 1 request to polkit (`package-install`) |
| `rpm-remove` | the same, kmines installed | Cancel is off; done, not cancelled; kmines is not installed; 1 request to polkit (`package-remove`) |
| `rpm-remove-required` | `remove-required.qml`, PackageKit; konsole and yakuake installed (yakuake requires konsole; konsole-doc comes with konsole) | "Remove" on the page of Konsole: a dialog says "Konsole cannot be removed: Yakuake and konsole-doc need it. Nothing was removed.", in plain text; the task is over; both packages are still installed; 0 request to polkit (`package-remove`); the window "Update Issue" got nothing (lot 16) |
| `rpm-install-cancel-pressed` | `cancel-late-trusting.qml` with `EMPORIUM_TRUST_ALLOW_CANCEL=1` (Cancel follows PackageKit alone, as in Discover), kmines not installed | Cancel is on and pressed at 50 %; the task still ends as done, not as cancelled; the log says "it was done anyway: not reported as cancelled"; kmines is installed |
| `rpm-remove-cancel-pressed` | the same, kmines installed (the owner's case of 12 Dec.) | the same; kmines is not installed |
| `rpm-cancel-at-once` | `cancel-early.qml`, PackageKit, kmines not installed | Cancel pressed as soon as the task starts: reported as cancelled, kmines is not installed |
| `rpm-cancel-password` | `cancel-password.qml`, PackageKit, kmines not installed, polkit made to hold its answer to `package-install` for 8 seconds (a second rule, as a password window that stays open) | Cancel never stays on for 3 seconds in a row (the script would press it); once polkit answers, the installation goes to its end, not reported as cancelled; polkit held its answer once; kmines is installed |
| `rpm-update` | `update-rpm.qml`, PackageKit, Flathub removed, one update pending: rootcerts (a dnf override, `includepkgs=rootcerts` for `updates-x86_64`, removed afterwards; the package is put back to the version of the release when it is up to date) | the Updates page is opened while the backend adds the answers of a search, and must list the update by itself (lot 14); "Update All" (if the page says "Up to date" although the update is known, the script first presses "Refresh" and says so): the line of the tasks shows a percentage and its bar together, or neither and a sign that turns (lot 14: no bar while the percentage is not known); the update ends, the page has nothing left to update; `dnf5 check-upgrade rootcerts`: nothing pending |
| `flathub-for-me` | `flathub-switch.qml`, Flatpak, no Flathub | three clicks on the switch of Flathub (on, off, on): the page asks where to install (answer: "For me only"), the sign of work shows while Flathub is added, the switch moves once per click; then a search finds an application of Flathub; `flatpak remotes --user` lists flathub, `--system` does not; no request to polkit that needs a password |
| `installed-source` | `installed-source.qml`, PackageKit and Flatpak, kcolorchooser installed as an RPM, Flathub added | a search for kcolorchooser lists it once, "from Mageia (installed)"; both sources exist; Installed lists it once; its page is named "KColorChooser", shows Mageia and Remove, and can launch it |
| `installed-firefox` | `installed-firefox.qml` (the same script, `InstalledSource.qml`), PackageKit and Flatpak, firefox installed as an RPM (it has no AppStream metadata), Flathub added and its catalog downloaded | a search for firefox lists Firefox once, "from Mageia (installed)"; both sources exist; Installed lists it once; its page is named "Firefox", shows Mageia and Remove, and can launch it |
| `firefox-after-flathub` | `firefox-after-flathub.qml` (`InstalledSource.qml`), PackageKit and Flatpak, firefox installed as an RPM, no Flathub when the program starts | the script turns the switch of Flathub on (for me only); then, in the same run of the program, what `installed-firefox` expects: Firefox listed once, "from Mageia (installed)", both sources, its page shows Mageia and Remove and can launch it; `flatpak remotes --user` lists flathub |
| `french-comment` | `french-comment.qml`, PackageKit and Flatpak, firefox installed as an RPM, Flathub added for the user, in French (`fr_FR.UTF-8`) | the page of Firefox shows the installed source, Mageia; at the top of the description, a line that is the `Comment[fr]` of `/usr/share/applications/firefox.desktop` (the script of the scenario reads the file and compares); under it the description of the publisher, unchanged, in English |
| `source-button-logo` | `source-button-logo.qml`, PackageKit and Flatpak, KMines not installed (the catalogs of Mageia and of Flathub both have it), Flathub added and its catalog downloaded | the page of KMines shows the source Flathub, whose icon is the address of its logo; the button that says "From Flathub" gives its style a name of the theme, never an address; the button is drawn; no line "qt.svg: Cannot open file" in the log |
| `preferred-source` | `preferred-source.qml`, PackageKit and Flatpak, in French, Flathub added and its catalog downloaded, 0ad, aisleriot and solarus not installed | searches for "aisleriot", "solarus" and "jeu": Aisleriot, Solarus Launcher and 0 A.D., which Mageia and Flathub both have, are each listed once, from Flathub, the preferred source; Auralquiz, which only Mageia has, is listed from Mageia; a search for "de" makes a list of several hundred applications of Mageia, and the log says the list asked Flathub about 256 of them, not more |
| `selection-with-flathub` | `selection-cards.qml`, PackageKit and Flatpak, firefox installed (RPM), Flathub added and its catalog downloaded | 20 cards, none with the generic icon; Firefox, installed, is shown from Mageia; Thunderbird, GIMP and Krita are shown from Flathub |
| `flatpak-cancel` | `cancel-flatpak.qml`, Flatpak, Flathub added, KColorChooser not installed | Cancel is on during the download and pressed; nothing is installed; no "TypeError" in the log |
| `flatpak-install` | `install-flatpak.qml`, Flatpak, Flathub added for the user | the page says "Flathub (user)"; the task ends as done; `flatpak list --user --app` lists KColorChooser, `--system` does not; no request to polkit that needs a password |
| `flatpak-update-listed` | `update-flatpak-listed.qml`, PackageKit and Flatpak, KColorChooser installed from Flathub and put back to the commit before the last one (`flatpak update --commit=`) | the Updates page lists KColorChooser, from the Flatpak backend; its row has the badge "Flatpak" and shows its versions; nothing is updated |
| `flatpak-remove-data` | `remove-flatpak-data.qml`, Flatpak, in French, KColorChooser installed, `~/.var/app/org.kde.kcolorchooser` made by hand | the button says "Supprimer"; once removed, the page says "KColorChooser n'est plus installé, mais ses réglages et ses données sont encore sur cet ordinateur." above the tiles (Version, License), with one button, "Supprimer"; pressed, the message goes and the directory is deleted |
| `flatpak-add-repo` | `add-flatpak-repo.qml`, Flatpak, the file of Flathub Beta downloaded to `/tmp` | the address adds "Flathub Beta"; removed; the file adds it again; a path that does not exist adds nothing; no request to polkit that needs a password |
| `flatpak-add-repo-simple` | `add-repo-simple-page.qml`, PackageKit and Flatpak, Flathub added for the user, the file of Flathub Beta downloaded to `/tmp` | "Add Source…" of the card "Flatpak" of the simple Sources page, with the address, then with the file: as soon as the dialog closes a line says the repository is being added, with a sign of work; the line "Flathub Beta" then shows without a restart, between the switch of Flathub and "Add Source…", and the first line is gone; removed, it leaves the page; no request to polkit that needs a password |
| `source-menu-flathub-beta` | `add-flathub-beta-simple.qml`, then the program started again with `source-menu.qml`; PackageKit and Flatpak, firefox installed as an RPM, gimp not installed, no Flathub and no Flathub Beta at the start (the remotes are put back as they were found) | first run: the switch of Flathub of the simple Sources page, answered "For me only", then "Add Source…" with the address of Flathub Beta: both remotes are in `flatpak remotes --user`, none in `--system`; no request to polkit that needs a password. Second run: the menu of the sources of the pages of Firefox, GIMP and KMines has one entry per source that has the application, by what `flatpak remote-ls` and `dnf5 repoquery` say on the day (17 Dec.: Mageia, Flathub and Flathub Beta for Firefox and GIMP; Mageia and Flathub for KMines, and no entry of Flathub Beta); the page of GIMP, not installed, opens on Flathub and not on Flathub Beta, which was added after it (lot 15), and no page is shown from a beta source unless the application is installed from it |
| `flathub-for-all` | `flathub-switch-system.qml`, Flatpak, no Flathub | the answer "For the whole computer" puts Flathub in `flatpak remotes --system`; polkit is asked for `org.freedesktop.Flatpak.configure-remote`, which is a password on a real session; the second click removes it |
| `flathub-from-terminal` | `flatpak-remotes-watch.qml`, Flatpak, Flathub added for the whole computer | `flatpak remote-delete`, `remote-add`, `remote-modify --disable` and `--enable`, typed by `tools/check-real.sh` while Emporium runs: each time the row and the applications of Flathub follow (within 3 minutes at most), without a restart |
| `first-launch` | `first-launch.qml` (`RefreshPages.qml`), PackageKit; an extra repository on, served by `slow-repo.py` with a `repomd.xml` that lasts 60 s; no forced refresh of Emporium in its state file | Emporium forces a refresh at its start ("Refreshing the package lists, forced: true"), which downloads the slow `repomd.xml`; the Installed page lists applications and never says "Nothing found" (1 s of it fails); the page of KMines opens with its buttons; the Sources page shows "Non-free software and codecs"; the refresh ends; no error message at all |
| `refresh-offline` | `refresh-offline.qml`, PackageKit; one update pending (rootcerts) and listed by `pkgcli refresh`; no forced refresh of Emporium in its state file; then every download of dnf sent to a port nobody listens on (`proxy=http://127.0.0.1:9` in `dnf.conf`) | the refresh Emporium forces at its start fails and no error message is shown; the Updates page still lists rootcerts and says above the list that it could not check for updates; a refresh that is asked for (what F5 does) shows its error, which is not "Did not receive a reply"; the log has the four decisions of `RefreshOutcome` (lot 16; it replaces `refresh-error`, whose expectation, the error of the start shown, the owner reversed) |
| `busy-at-start` | `busy-at-start.qml`, PackageKit; kmines installed; the extra repository served in 60 s; Emporium's last forced refresh just now; `pkgcli refresh force` started first, packagekitd no longer answering when Emporium starts | the pages as in `first-launch`, then "Non-free software and codecs" on and off (the count from "1 of 4" to "4 of 4" each time, the switch moving once, the sources of the start at the end); no error message; Emporium does not force a refresh of its own; `pkgcli` succeeds; the files of `/etc/yum.repos.d` put back when they differ |
| `loading-explore`, `loading-sources` | `loading-explore.qml`, `loading-sources.qml` (`LoadingSign.qml`), PackageKit, Flathub removed; as `busy-at-start`, `pkgcli refresh force` started first on a repository served in 30 s, packagekitd no longer answering when Emporium starts | a sign of loading that turns, with "Loading…", shows before the cards of the selection (Explore) or the groups of repositories (Sources) come, and leaves when they come (lot 16) |
| `group-slow` | `group-slow.qml`, PackageKit; the four non-free repositories served by `slow-repo.py` (`/etc/dnf/repos.override.d`) in 35 s each, the extra repository on; Emporium's last forced refresh 10 minutes ago | the Sources page at once; "Non-free software and codecs" on (the count from 1 to 4), then the page refreshes the lists, forced, and 5 s into that refresh the switch off (the count from 1 to 4 again); the sources of the start at the end; no error message; `dnf5 repolist` the same before, after, and once packagekitd is idle |
| `group-long-change` | `group-long-change.qml` (`RefreshPages.qml`), PackageKit; the four non-free repositories served by `slow-repo.py`, at once except the first `repomd.xml` of `updates-x86_64-nonfree`, sent in 150 s (mode `once`); Emporium's last forced refresh just now | the Sources page at once; "Non-free software and codecs" on: turning `updates-x86_64-nonfree` on lasts 150 s, longer than the two minutes after which the page gave up before the group switch lot, and the group waits for it: the count from 1 to 4, the switch moves once; then off, the count from 1 to 4 again; the sources of the start at the end; no error message; `dnf5 repolist` the same before and after; the slow `repomd.xml` sent in 150 s at least |
| `group-refused` | `group-refused.qml`, PackageKit; the four non-free repositories served by `slow-repo.py` at once; a polkit rule says no to the 2nd and the 7th request of `system-sources-configure` | four clicks on "Non-free software and codecs": on stops after "1 of 4", the group mixed and its line "Stopped before the end: 1 of 4 repositories is on."; on again goes on with the rest, "2 of 4" to "4 of 4", the switch on; off stops after "1 of 4", "… is off."; off again goes on, off (not on); the sources of the start at the end; two messages, the refusals of PackageKit ("Failed to obtain authentication."); 10 requests to polkit, 2 refused; `dnf5 repolist` the same before and after |

## The RPM package

`tools/check-rpm.sh`, as root in a throw-away `mageia:10` container (it
installs and removes packages), and the job `rpm` of the continuous
integration. It is not part of `tools/check-real.sh`: it builds the
package itself (`tools/build-rpm.sh`, from the current commit) and runs the
program the package installed, with no variable of an install prefix.

| Step | Expected |
|---|---|
| The packages | `emporium` and `emporium-polkit-keep`, at the version of `EmporiumVersion.cmake`; `emporium` requires `discover`, `qt5compat6` and `libdnf5-plugin-appstream`, and nothing requires, recommends or suggests `emporium-polkit-keep`; it does not say it provides a library of Discover; rpmlint has no message but the ones kept with their reason in the script |
| `dnf install` of `emporium`, `discover` installed | no file conflict; `rpm -V discover` and `rpm -V emporium` say nothing; every file is under `/usr/lib64/emporium` but four (the launcher `/usr/bin/emporium`, its desktop file, its icon, its metainfo file); no file of the package is a file of `discover`; the plugins of the two programs have different identifiers; `xdg-mime query default` gives the same program as before for `appstream:` and `flatpak+https:` links and for RPM and Flatpak files |
| The versions | `/usr/bin/emporium --version` says `emporium` and the version; `plasma-discover --version` still answers |
| The installed program, under Xvfb, in French, on the real PackageKit (`tools/tests/real/installed-package.qml`) | Explore shows category tiles and at least 10 cards, all RPM applications of Mageia; "Explorer", "Installé(s)" and "Jeux" (one text of each of its three translation domains); its `/proc/<pid>/maps` has its own library, PackageKit plugin and French catalogues, and no file of `discover` |
| Discover next to it, started from its page in Emporium as "Launch" does | both run 20 s later; Discover maps its own library and plugin and no file of Emporium; its environment has no variable that names the prefix of Emporium, and no `XDG_DATA_DIRS`, `QT_PLUGIN_PATH`, `QML2_IMPORT_PATH` or `LD_LIBRARY_PATH` |
| `emporium-polkit-keep` | after `dnf install`, `/run/polkit-1/polkitd.conf` is a link to `/usr/share/emporium-polkit-keep/polkitd.conf`, which gives `ExpirationSeconds=3600` and which the user `polkitd` can read; nothing is created in `/etc`; `systemd-tmpfiles --create` makes the link again in an empty `/run`; after `dnf remove` the link is gone. A file of the administrator, in `/etc/polkit-1/` or at the place of the link, is the same before and after both |
| `dnf remove emporium` | `rpm -V discover` says nothing; Discover still answers and keeps its links and file types; `/usr/lib64/emporium` is gone; no file named after Emporium is left outside `/home`, and nothing in `/usr/share/applications` names it |

Not seen by it: the application menu, the real password window, and that
polkitd applies the hour ("Lot 15 acceptance test" in
`docs/internal/STATE.md`).

## Acceptance test: what is automatic

The points of the owner's acceptance tests of 12 and 15 Dec. 2026 ("Recette
du 15 déc." in `docs/internal/STATE.md`), and what covers each one. A
scenario is one of `tools/check-real.sh` (above); a keyboard path is one of
`tools/tests/interactions.qml`, run by `tools/check.sh` on the fake
catalogue. "Manual" comes with the reason a machine cannot do it.

| Point | Covered by | Still manual, and why |
|---|---|---|
| 1. Cancel while an RPM is installed or removed | scenarios `rpm-install`, `rpm-remove`, `rpm-install-cancel-pressed`, `rpm-remove-cancel-pressed` (never "cancelled", the work is done), `rpm-cancel-at-once` (Cancel works before the package manager does), `rpm-cancel-password` (Cancel is off while polkit is asked; lot 13); keyboard path "Cancel follows the transaction…" | the real password window: in the scenario a polkit rule that waits stands for it. The look of the grey button |
| 2. No QML error after a Flatpak installation is cancelled | scenario `flatpak-cancel` | nothing |
| 3. The switch of the non-free repositories | scenarios `group-switch`, `group-slow`, `group-long-change` and `group-refused`; keyboard paths "A switch for something slow…" and "Sources: a group waits for the end of each change…" | "one password when turning on": the scenario counts 8 requests to polkit; how many windows that makes depends on the session, which keeps the answer |
| 4. Flathub is one switch; it follows a terminal | scenarios `flathub-for-me`, `flathub-from-terminal`; keyboard path "Sources: Flathub is one switch…" | the Flatpak logo on the line (on the screenshots `sources-*.png`, not judged by a machine) |
| 5. kcolorchooser installed as an RPM | scenario `installed-source` | nothing |
| 6. Cards of the selection | scenarios `selection-with-flathub`, `selection-without-flathub` | what the icons look like |
| 7. Categories at the top of Explore | scenario `pages`; keyboard path "Explore: the categories are above the selection…" | nothing |
| 8. "Basé sur KDE Discover 6.5.6" in About | scenario `pages` (in French); keyboard path "About: "Based on KDE Discover"…" | nothing |
| 9. The message after a Flatpak that left data is removed | scenario `flatpak-remove-data` (in French) | starting the application once: the scenario makes its directory by hand, there is no display to start it on |
| 10. The line "urpmi alignment" of the log | scenario `pages`, with a `urpmi.cfg` written for the test; `UrpmiMediaTest` | the `urpmi.cfg` of a machine installed from the ISO: the scenario writes the two media in the format urpmi parses, it does not have the file of a real installation |
| 11. The password: choose an option of `docs/POLKIT.md` | the measure only: `rpm-install` and `rpm-remove` count one request each (`package-install`, then `package-remove`) | the choice is the owner's |
| 12. Flatpak for me only, or for the whole computer | scenarios `flathub-for-me`, `flatpak-install`, `flathub-for-all`; keyboard path "Sources: Flathub is one switch: Space asks where to install…" | the password window of "for the whole computer" |
| 13. Another Flatpak repository, from an address or a file | scenario `flatpak-add-repo`; keyboard path "Advanced settings: "Add Source" for Flatpak…" | the file chooser of "Choose a File…" and a file downloaded with a browser: the scenario types the path |

The points of lot 13, found in the acceptance test of 15 Dec. ("Lot 13" in
`docs/internal/STATE.md`):

| Point | Covered by | Still manual, and why |
|---|---|---|
| 1. Cancel while the password is asked | `CancelPolicyTest`; scenario `rpm-cancel-password` | the real password window: a polkit rule that waits stands for it |
| 2. "Tasks (0%)" during an update of RPMs | `ProgressPolicyTest`; scenario `rpm-update` | what the bar without a value looks like |
| 3. Firefox had two pages | `DuplicateKeyTest`, `ForeignCatalogsTest`; scenarios `installed-firefox`, `selection-with-flathub` | starting Firefox with "Launch": no display |
| 4. The Flatpak question always proposes "For me only" | keyboard path "Sources: Flathub is one switch…" | nothing |
| 5. The message of a removed Flatpak is under the header | keyboard path "Application page: the messages of the source…"; scenario `flatpak-remove-data` | nothing |
| 6. "Add Source…" on the simple Sources page | keyboard path "Sources: "Add Source" for Flatpak is on the simple page too…"; scenario `flatpak-add-repo` for the dialog itself | the file chooser |
| 7. Rows of a list of applications | keyboard path "Search: on a wide window the rows…"; pictures `search-*` and `search-narrow-*` | nothing |
| 8. The icon of an installed RPM application | `DuplicateKeyTest`; scenario `installed-icon` | which picture shows: a script reads the decision in the log |
| 9. Icon address, binding loop of the links | keyboard path "Application page: an icon given as an address…"; `tools/check.sh` fails on a new binding loop | the lines of the log on a real screen |
| 10. The password kept for one hour | nothing: documentation (`docs/POLKIT.md`) | everything: it needs a real session |

The points of lot 14, from the acceptance test of 16 Dec. and the finishing
list ("Lot 14" in `docs/internal/STATE.md`):

| Point | Covered by | Still manual, and why |
|---|---|---|
| 1. A Flatpak repository added from the simple Sources page | scenario `flatpak-add-repo-simple`; keyboard path "Sources: "Add Source" for Flatpak is on the simple page too…" | the owner's VM, where the list did not follow: not reproduced on the bench |
| 2. The logo of Flathub on the button of the source | scenario `source-button-logo`; keyboard path "Application page: an icon given as an address stays an address…" | the look of the button in a Plasma session |
| 3. "Flatpak first" for every application | `ProvidedIdsTest`, `DuplicateKeyTest`; scenario `preferred-source` | nothing |
| 4. The progress while the percentage is not known | keyboard path "The line of the tasks: while the percentage is not known…"; scenario `rpm-update`; pictures `tasks-unknown-*` and `tasks-progress-*` | the text and the bar during a real, large update of RPMs |
| 5. The Updates page said "Up to date" although an update was known | `UpdatesRecheckTest`; scenario `rpm-update` (the page is opened while the backend adds the answers of a search; "Refresh" must be pressed 0 times) | nothing |
| 6. Firefox is one entry right after Flathub is added | `ForeignCatalogsTest`; scenario `firefox-after-flathub` | nothing |
| 7. The Updates page | keyboard path "Updates: the rows are centred with a maximal width…"; scenario `flatpak-update-listed`; pictures `updates-*`, `updates-narrow-*`, `updates-details-*` | the look on a real screen, with real names and versions |
| 8. The Installed page, a list or tiles | keyboard path "Installed: the rows are centred with a maximal width; Tab and Space switch to tiles…"; pictures `installed-*`, `installed-tiles-*` | the choice after a restart; the look on a real screen |
| 9. The page of an application | keyboard path "Application page: the icon is in the middle of the banner and the buttons at its right…" (the buttons were at the bottom left until the fixes of 17 Dec.); pictures `application-*`, `application-narrow-*` | the look on a real screen, with real applications |
| 10. The page of the keyboard shortcuts | keyboard path "F5 refreshes from any page…; Ctrl+Alt+, opens the page of the shortcuts: groups, keys drawn as keys, and every shortcut the program declares is on it"; pictures `shortcuts-*` | the look on a real screen; Ctrl+Q |
| 11. A description in French when the publisher wrote none | `InstalledDesktopCommentTest`; keyboard path "Application page: the icon is in the middle of the banner…" (its checks of the description: `looksEnglish`); scenario `french-comment` | the look of the line on a real screen; an application installed as a Flatpak |

The fixes after the acceptance test of 17 Dec. ("Lot 14 fixes" in
`docs/internal/STATE.md`):

| Point | Covered by | Still manual, and why |
|---|---|---|
| 1. Flathub Beta in the menu of the sources of a page | scenario `source-menu-flathub-beta` | the owner's VM, where it was said to be gone: not reproduced on the bench |
| 2. The buttons of the application page at the right | keyboard path "Application page: the icon is in the middle of the banner and the buttons at its right, one under the other, at the right edge of the tiles…"; pictures `application-*`, `application-narrow-*`, `application-installed-*` | the look on a real screen, with real applications, window maximised then narrow |

Lot 15, the RPM package and Flathub before Flathub Beta ("Lot 15 (RPM)" in
`docs/internal/STATE.md`):

| Point | Covered by | Still manual, and why |
|---|---|---|
| The package installs next to Discover and changes nothing in it | `tools/check-rpm.sh` (below) | the application menu of Plasma, the two programs side by side on a real screen |
| The installed program runs its own parts, in French | `tools/check-rpm.sh`; `EmporiumPrefixTest` | nothing |
| The password kept for one hour, as an optional package | `tools/check-rpm.sh`: the link, its content, nothing in `/etc`, the removal; VM scenario `polkit-keep`: `pkcheck --list-temp`, then an installation more than 5 minutes after the password without a window | nothing |
| Flathub before Flathub Beta | `FlatpakBetaOrderTest`; scenario `source-menu-flathub-beta`; VM scenario `lot14-source-menu` | nothing |

Lot 17, the test gaps of the V1 audit ("Lot 17 (test gaps, VM scenarios in
the CI)" in `docs/internal/STATE.md`). `tools/check-real.sh --vm` plays the
VM scenarios on the bench, a polkit rule in place of the password window; the
job `vm` of the continuous integration runs it on every pull request:

| Point | Covered by | Still manual, and why |
|---|---|---|
| "Launch" asks the backend to start the application | keyboard path "Launch: on the page of an installed application…"; VM scenario `lot14-buttons` | nothing |
| Typing on a page starts a search | keyboard path "Typing on Explore, without Ctrl+F…" | nothing |
| One password window per click for the four non-free repositories, a second one only when the first password is more than 300 s old | VM scenario `group-nonfree`; on the bench `vm-group-nonfree-late` | nothing |
| The list of changes of an update: no image is asked from the network | keyboard path "The changelog of an update…" | nothing |

What no script sees, on any point: the real password window and how many
times it shows, the look on a real screen in the light and the dark theme,
and the other programs of a real session (Mageia's own update applet).
"Manual acceptance test of a version" in `docs/internal/STATE.md` is the
short list for that.

## When Mageia's applet shows updates and Emporium says "Up to date"

Mageia's applet starts MageiaUpdate, which uses urpmi. Emporium uses
PackageKit, whose backend on Mageia 10 is dnf5. They have separate lists of
repositories and separate caches, so they can disagree. The case below was
reproduced on 2026-12-08 in a `mageia:10` container with a local test
repository (a package installed in version 1, then version 2 published).

First press F5 in Emporium, or "Refresh" on the Updates page, and wait for
the end of "Fetching updates…". If the updates appear, the cause was the age
of the lists (see the last paragraph). If they do not, run these commands in
a terminal and keep their output for the bug report:

```sh
dnf5 repolist
su -c 'dnf5 check-upgrade --refresh'
pkgcli list-updates
```

Mageia 10 has no `pkcon`: `pkgcli` is the command line of PackageKit 1.3. On
a system that has `pkcon`, the third command is `pkcon get-updates`.

How to read them:

- `dnf5 repolist` lists the repositories dnf, and therefore Emporium, uses.
  It must contain `updates-x86_64` ("Mageia 10 - x86_64 - Updates"). If it
  is missing, the updates repository is enabled for urpmi only: tick
  "Mageia 10 - x86_64 - Updates" in the settings of Emporium, or run
  `su -c 'dnf5 config-manager setopt updates-x86_64.enabled=1'` (that command
  was not run here). Nonfree and Tainted have their own updates
  repositories (`updates-x86_64-nonfree`, `updates-x86_64-tainted`).
- `dnf5 check-upgrade --refresh` downloads the lists again and prints one
  line per pending update (name, new version, repository), or nothing when
  the system is up to date. If it prints updates, dnf sees them.
  If it prints nothing while MageiaUpdate lists updates, the mirror dnf uses
  is behind the one urpmi uses (dnf takes a mirror from Mageia's mirror
  list, urpmi has its own): wait, or compare with `urpmq --list-url`.
- `pkgcli list-updates` prints what PackageKit, and therefore Emporium,
  knows, without downloading anything. If `dnf5 check-upgrade --refresh`
  printed updates and this prints none, PackageKit's lists are old:
  `pkgcli refresh force`, then run it again.
- If `pkgcli list-updates` prints updates and Emporium still says "Up to
  date" after F5, it is a bug of Emporium: report it with the three outputs
  and the output of `QT_FORCE_STDERR_LOGGING=1 tools/build-mageia.sh run`.

Why the lists can be old: PackageKit only downloads the lists of a
repository again when they are older than dnf's `metadata_expire`, 48 hours
on Mageia 10 (`dnf5 --dump-repo-config=updates-x86_64 | grep
metadata_expire`), unless the refresh is forced. Discover never forces it.
Emporium forces it when it starts, at most once an hour, and when F5 or
"Refresh" is used, at most once every five minutes. A forced refresh
downloads about 31 MB for the core and updates repositories of Mageia 10.
