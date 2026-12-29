<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# How Emporium is tested

Nothing is tested by a list of gestures done by hand. Four tools check the
program; a person only looks at the pictures of the last one.

| Tool | What it checks | Where it runs |
|---|---|---|
| `tools/check.sh` | the build, the unit tests, a start of every page, the keyboard paths of `tools/tests/interactions.qml`, the catalogues, the identity: on a fake catalogue (the dummy backend) | `mageia:10` container or a Mageia 10 machine, as an unprivileged user; every pull request |
| `tools/check-real.sh` | the scenarios of "Scripts on the real backends": the real PackageKit and the real Flatpak | throw-away `mageia:10` container, as root; every pull request |
| `tools/check-rpm.sh` | "The RPM package": built, installed next to Discover, started, removed | the same; every pull request |
| `tools/vm-acceptance.sh` | "The acceptance test in a VM": the gestures of a user in a real Plasma session, with the real password window | the computer of the owner, before a version |

## The acceptance test in a VM

`tools/vm-acceptance.sh` runs on the computer that hosts a Mageia 10 VM
(VirtualBox). It restores a snapshot, starts the VM, builds the commit in it,
plays the scenarios of `tools/tests/vm/` in the Plasma session, and types the
password in the real window of polkit, or closes that window, when a scenario
asks for it. After each scenario it checks the system (packages, repositories,
Flatpak remotes, crashes, number of password windows) and puts back what
changed. At the end it powers the VM off and writes one HTML report, in French,
with the pictures. It never takes, changes or deletes a snapshot.

```sh
bash tools/vm-acceptance.sh --branch Main --snapshot recette-base-4   # everything, about 45 minutes to 1 hour
bash tools/vm-acceptance.sh --list                                    # the names of the scenarios
bash tools/vm-acceptance.sh --branch Main --snapshot recette-base-4 pages-light pages-dark   # only these
```

What the snapshot needs, the file of the password and the other options are in
the header of the script (`--help`). The snapshot must be up to date: with
updates waiting in it, `updates-applet` fails by construction. Do not use the
keyboard or the mouse of the VM while it runs.

| Scenario | What it plays |
|---|---|
| `pages-light`, `pages-dark` | Explore, the page of KMines, Installed, Sources and About, one picture each, in Breeze and in Breeze Dark; then (lot 21) a page with "What's New", and Explore once the refresh of the start is over, with the warning about the repositories of urpmi if it is due |
| `updates-applet` | one update waiting (rootcerts): the panel of Plasma, the Updates page, F5, "Update All" |
| `password-install-remove` | KMines installed, then removed: 1 or 2 password windows |
| `password-cancel` | Cancel is grey while the password is asked; the window is closed: nothing is installed |
| `group-nonfree` | "Non-free software and codecs" on, then off: one password window per click at most |
| `maximized-remove` | a removal with the window maximised: it stays maximised |
| `lot14-buttons` | the buttons of the page of an application, on a wide then a narrow window; "Launch" starts it |
| `flathub-scope` | Flathub "for me only" without a password, then "for the whole computer" with one |
| `lot14-add-beta`, `lot14-source-menu` | Flathub and Flathub Beta added; the menu of the sources of GIMP, Firefox and KMines |
| `polkit-keep` | the password kept for one hour: two installations more than 5 minutes apart, one window; the setting taken away |

What a person still judges, on the pictures of the report:

- `pages-light` and `pages-dark`: every icon shows, no text is cut or overlaps
  another;
- picture "panel" of `updates-applet`: the update applet of Mageia shows the
  update that waits;
- picture "updates-progress" of the same scenario: no percentage before it is
  known;
- `lot14-buttons`: the three buttons at the right, then under the name.

What no tool sees: the file chooser of "Choose a File…", and a real click of
the mouse (the scenarios press the buttons from inside the program).

Last runs: full runs in the VM of the owner on 19, 22 and 23 Dec. 2026; on 23
Dec., run `20261223-130225` on `11de1eb`, scenario `polkit-keep` alone:
"RESULT: PASS (9 checks)" (`docs/internal/STATE.md`, "Lot 17, fix of
polkit-keep"). The same scenarios on the bench, a polkit rule in place of the
password window: `tools/check-real.sh --vm`, job `vm` of the continuous
integration, 14 passed, 0 failed on 23 Dec.

## Scripts on the real backends (test bench only)

`tools/check-real.sh` runs the scripts of `tools/tests/real/` on the real
backends: PackageKit with dnf5, and Flatpak with Flathub. It really installs
and removes packages, turns repositories on and off, and adds and removes
Flatpak remotes: it only runs as root in a throw-away `mageia:10` container
(it refuses anything else), never on a machine in use. The job `real` of the
continuous integration runs it on every pull request.

```sh
tools/check.sh                   # as an unprivileged user: the build
tools/check-real.sh              # as root: every scenario, about 45 minutes
tools/check-real.sh --list       # the names of the scenarios
tools/check-real.sh rpm-install  # one scenario; it prepares its own state
```

What it does (last full run in a bench written in `docs/internal/STATE.md`: 25
Dec. 2026, "Lot 20", 42 passed, 0 failed):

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
| `pages` | `pages.qml`, PackageKit and Flatpak, in French, no Flathub, `/etc/urpmi/urpmi.cfg` with the media of an installation disc (put back afterwards) | Explore shows category tiles and the selection, the categories above; About shows "Basé sur KDE Discover 6.6.7" in the upper half of the page; the log has "urpmi alignment: urpmi uses no online Tainted or Nonfree medium (left out: 1 medium/media of the installation disc, which urpmi never updates: Nonfree Release (Installer))" |
| `selection-without-flathub` | `selection-cards.qml`, PackageKit, firefox installed (RPM), Flathub removed | at least 13 cards, every one an application a catalogue describes, none with the generic icon; no card for firefox, thunderbird, gimp or krita, which Mageia packages without a description (lot 16) |
| `installed-icon` | `installed-icon.qml`, PackageKit, kcolorchooser installed as an RPM, Flathub removed | the page of KColorChooser is the installed one, from Mageia; the log says that its icon is the one its installed desktop file names ("InstalledDesktopIcon: the metadata of "kcolorchooser" has no icon - using "kcolorchooser" of "org.kde.kcolorchooser.desktop"") |
| `whats-new` | `whats-new.qml`, PackageKit, no Flathub; `whats-new-choice.py` takes in `/var/cache/swcatalog/xml` an application whose last release has a description, with a few words of it, and one without any (never written here: the catalogue changes) | the page of the first shows "What's New" with these words; the page of the second has no such section; on one page, one application then the other: the text follows, none of the other is left (lot 21) |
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
| `flatpak-add-repo` | `add-flatpak-repo.qml`, Flatpak, the file of Flathub Beta downloaded to `/tmp` | the address adds "Flathub Beta"; removed; the file adds it again; a path that does not exist is refused at once (the dialog says what to do), adds nothing, and the backend says nothing later (lot 22); no request to polkit that needs a password |
| `flatpak-add-repo-simple` | `add-repo-simple-page.qml`, PackageKit and Flatpak, Flathub added for the user, the file of Flathub Beta downloaded to `/tmp` | "Add Source…" of the card "Flatpak" of the simple Sources page, with the address, then with the file: as soon as the dialog closes a line says the repository is being added, with a sign of work; the line "Flathub Beta" then shows without a restart, between the switch of Flathub and "Add Source…", and the first line is gone; removed, it leaves the page. Lot 22: before all that, while the page settles, three texts the backend refuses, "abc", "/nowhere/a.flatpakrepo" and "~/a.flatpakrepo": one second after Return the dialog is still open with the text in its field and a sentence under it, nothing is being added and the backend says nothing; and at the end, an address that cannot be reached (`https://emporium-test.invalid/…`): the dialog closes, "Adding nowhere…" shows, the backend says "Could not add the source…" and the line goes with that message; no request to polkit that needs a password |
| `source-menu-flathub-beta` | `add-flathub-beta-simple.qml`, then the program started again with `source-menu.qml`; PackageKit and Flatpak, firefox installed as an RPM, gimp not installed, no Flathub and no Flathub Beta at the start (the remotes are put back as they were found) | first run: the switch of Flathub of the simple Sources page, answered "For me only", then "Add Source…" with the address of Flathub Beta: both remotes are in `flatpak remotes --user`, none in `--system`; no request to polkit that needs a password. Second run: the menu of the sources of the pages of Firefox, GIMP and KMines has one entry per source that has the application, by what `flatpak remote-ls` and `dnf5 repoquery` say on the day (17 Dec.: Mageia, Flathub and Flathub Beta for Firefox and GIMP; Mageia and Flathub for KMines, and no entry of Flathub Beta); the page of GIMP, not installed, opens on Flathub and not on Flathub Beta, which was added after it (lot 15), and no page is shown from a beta source unless the application is installed from it |
| `flathub-for-all` | `flathub-switch-system.qml`, Flatpak, no Flathub | the answer "For the whole computer" puts Flathub in `flatpak remotes --system`; polkit is asked for `org.freedesktop.Flatpak.configure-remote`, which is a password on a real session; the second click removes it |
| `flathub-from-terminal` | `flatpak-remotes-watch.qml`, Flatpak, Flathub added for the whole computer | `flatpak remote-delete`, `remote-add`, `remote-modify --disable` and `--enable`, typed by `tools/check-real.sh` while Emporium runs: each time the row and the applications of Flathub follow (within 3 minutes at most), without a restart |
| `first-launch` | `first-launch.qml` (`RefreshPages.qml`), PackageKit; an extra repository on, served by `slow-repo.py` with a `repomd.xml` that lasts 60 s; no forced refresh of Emporium in its state file | Emporium forces a refresh at its start ("Refreshing the package lists, forced: true"), which downloads the slow `repomd.xml`; the Installed page lists applications and never says "Nothing found" (1 s of it fails); the page of KMines opens with its buttons; the Sources page shows "Non-free software and codecs"; the refresh ends; no error message at all |
| `refresh-offline` | `refresh-offline.qml`, PackageKit; one update pending (rootcerts) and listed by `pkgcli refresh`; no forced refresh of Emporium in its state file; then every download of dnf sent to a port nobody listens on (`proxy=http://127.0.0.1:9` in `dnf.conf`) | the refresh Emporium forces at its start fails and no error message is shown; the Updates page still lists rootcerts and says above the list that it could not check for updates; a refresh that is asked for (what F5 does) shows its error, which is not "Did not receive a reply"; the log has the four decisions of `RefreshOutcome` (lot 16; it replaces `refresh-error`, whose expectation, the error of the start shown, the owner reversed); that refresh is forced too, although the one of the start was a moment ago: a refresh that failed does not count, and no date is left in the state file (lot 21) |
| `busy-at-start` | `busy-at-start.qml`, PackageKit; kmines installed; the extra repository served in 60 s; Emporium's last forced refresh just now; `pkgcli refresh force` started first, packagekitd no longer answering when Emporium starts | the pages as in `first-launch`, then "Non-free software and codecs" on and off (the count from "1 of 4" to "4 of 4" each time, the switch moving once, the sources of the start at the end); no error message; Emporium does not force a refresh of its own; `pkgcli` succeeds; the files of `/etc/yum.repos.d` put back when they differ |
| `loading-explore`, `loading-sources` | `loading-explore.qml`, `loading-sources.qml` (`LoadingSign.qml`), PackageKit, Flathub removed; as `busy-at-start`, `pkgcli refresh force` started first on a repository served in 30 s, packagekitd no longer answering when Emporium starts | a sign of loading that turns, with "Loading…", shows before the cards of the selection (Explore) or the groups of repositories (Sources) come, and leaves when they come (lot 16) |
| `updates-during-refresh`, `updates-at-start` | `updates-during-refresh.qml`, `updates-at-start.qml` (`UpdatesOpening.qml`), PackageKit, Flathub removed; the extra repository served in 40 s; no forced refresh of Emporium in its state file; a report of an offline update that failed in `/var/lib/PackageKit/offline-update-competed` | the Updates page opened once the search has run for 8 s without a stop (and left for Explore 3 s later, then opened again), or 1 s after the start: each click gives the hand back in less than 1 s; no gap of more than 5 s in a timer of 50 ms; from the click to the first list the page says "Fetching updates…" with a sign that turns, and nothing else; then the list of the updates or "Up to date", and no sign; no error message; the report of the failed offline update is cleared (lot 20) |
| `updates-busy` | `updates-busy.qml` (`UpdatesOpening.qml`), PackageKit, Flathub removed; as `busy-at-start`, `pkgcli refresh force` started first on a repository served in 40 s, packagekitd no longer answering when Emporium starts; a report of an offline update that succeeded | the Updates page opened 1 s after the start: the same, for 25 s at least; Emporium forces no refresh of its own; the report of the offline update that succeeded is kept (lot 20) |
| `updates-flatpak-alone` | `updates-flatpak-alone.qml` (`UpdatesOpening.qml`), Flatpak alone, no remote | the Updates page opened 1 s after the start says "Up to date" and does not search for ever (lot 20); at the end the progress of the search for updates is 100 (lot 22: it stayed at 0) |
| `urpmi-warning` | `urpmi-warning.qml`, PackageKit; an `urpmi.cfg` with a Nonfree and a Tainted medium of a mirror list, put back afterwards; the four non-free repositories off, on the local server at full speed; no forced refresh of Emporium in its state file; polkit refuses the second repository | the warning is on Explore and never moves, during and after the refresh of the start, then a check that is asked for; "Enable for Emporium", the second repository refused: the message of the work, then the warning, about Tainted only; the button again: the message of the work, then nothing; 3 requests to polkit, 1 refused; `dnf5 repolist`: the two repositories are on (put back afterwards) (lot 21) |
| `refresh-hangs` | `refresh-hangs.qml` (`SearchHangs.qml`), PackageKit; no forced refresh of Emporium in its state file; `EMPORIUM_SEARCH_LIMIT_S=10`; packagekitd stopped (SIGSTOP) once the refresh of the start downloads, until the script says that it may go on | the refresh is given up at 10 s: the Updates page lists the same updates, says that it could not check, nothing turns, "Refresh" can be pressed; the calls that waited are made; 27 s later no error message; packagekitd goes on: the refresh ends well after all, the updates are listed once and the message goes; a check asked for works (lot 21) |
| `updates-list-hangs` | `updates-list-hangs.qml` (`SearchHangs.qml`), PackageKit; Emporium's last forced refresh just now; the same limit; a check is asked for, and packagekitd stopped once it has answered the call `GetUpdates` | the same for the list of the updates; one error message, not more: the user asked for that check; another check is asked for while packagekitd is still silent: it waits, then runs, and the late end of the first search is not taken for its own (lot 21) |
| `group-slow` | `group-slow.qml`, PackageKit; the four non-free repositories served by `slow-repo.py` (`/etc/dnf/repos.override.d`) in 35 s each, the extra repository on; Emporium's last forced refresh 10 minutes ago | the Sources page at once; "Non-free software and codecs" on (the count from 1 to 4), then the page refreshes the lists, forced, and 5 s into that refresh the switch off (the count from 1 to 4 again); the sources of the start at the end; no error message; `dnf5 repolist` the same before, after, and once packagekitd is idle |
| `group-catalog` | `group-catalog.qml` (`RefreshPages.qml`), PackageKit; as `group-slow` with 15 s, polkit made to hold its answer to `system-sources-configure` for 8 s; a file added to `/var/cache/swcatalog/xml` during the forced refresh, then packagekitd stopped (`pkill -STOP`) for 38 s, 1.5 s after the first repository is turned off | the same as `group-slow`; and at the end the selection of Explore has the cards of the start, each with its name; no error message, in particular no "Did not receive a reply" (lot 20) |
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

Not seen by it: the application menu of Plasma and the real password window.
That polkitd applies the hour is checked by the VM scenario `polkit-keep`.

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
| 3. The switch of the non-free repositories | scenarios `group-switch`, `group-slow`, `group-catalog`, `group-long-change` and `group-refused`; keyboard paths "A switch for something slow…" and "Sources: a group waits for the end of each change…" | "one password when turning on": the scenario counts 8 requests to polkit; how many windows that makes depends on the session, which keeps the answer |
| 4. Flathub is one switch; it follows a terminal | scenarios `flathub-for-me`, `flathub-from-terminal`; keyboard path "Sources: Flathub is one switch…" | the Flatpak logo on the line (on the screenshots `sources-*.png`, not judged by a machine) |
| 5. kcolorchooser installed as an RPM | scenario `installed-source` | nothing |
| 6. Cards of the selection | scenarios `selection-with-flathub`, `selection-without-flathub` | what the icons look like |
| 7. Categories at the top of Explore | scenario `pages`; keyboard path "Explore: the categories are above the selection…" | nothing |
| 8. "Basé sur KDE Discover 6.6.7" in About | scenario `pages` (in French); keyboard path "About: "Based on KDE Discover"…" | nothing |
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
| 10. The password kept for one hour | VM scenario `polkit-keep` (lot 17) | nothing |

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
| The package installs next to Discover and changes nothing in it | `tools/check-rpm.sh` (above) | the application menu of Plasma, the two programs side by side on a real screen |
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

Lot 21, what shows and what blocks ("Lot 21 (what shows, what blocks)" in
`docs/internal/STATE.md`):

| Point | Covered by | Still manual, and why |
|---|---|---|
| "What's New" on the page of an application | keyboard paths "What's New: the notes of the application shown, and only those…" and "The changelog of an update…"; scenario `whats-new` | the look on a real screen (`pages-light`, `pages-dark`) |
| The warning about the repositories of urpmi stays | `InlineMessagesTest`, `UrpmiAlignmentTest`; scenario `urpmi-warning` | the look on a real screen (`pages-light`, `pages-dark`) |
| A search that packagekitd never ends | `RefreshOutcomeTest`, `PackageKitBusyTest`; scenarios `refresh-hangs`, `updates-list-hangs` | the real limit of 15 minutes: `EMPORIUM_SEARCH_LIMIT_S` (5 to 900 seconds, for a test bench only) shortens it |
| Of two calls that wait, the newest one is made | `PackageKitBusyTest`, `RefreshOutcomeTest` | nothing |
| A refresh that failed does not count as the last one | `ForcedRefreshTest`; scenario `refresh-offline` | nothing |

Lot 22, the keyboard and the finishing touches ("Lot 22 (the keyboard, and the
finishing touches)" in `docs/internal/STATE.md`):

| Point | Covered by | Still manual, and why |
|---|---|---|
| Return and Enter press the button of a dialog that has the focus; "Cancel" cancels | keyboard paths "Dialogs: Return and Enter press the button that has the focus…", "Sources: in the question about where to install…", "Sources: the dialog "Add Source"…", "The dialog "Update Issue"…" | a key that is really held down: the path gives the event to the function, no test can hold a key |
| The question "Proceed / Cancel" and the error sheets take the keyboard | keyboard paths "The question "Proceed / Cancel" of a task…", "The other sheets take the keyboard…", "Sources: a question of a backend is asked once…" | the question of a real removal that takes other packages away, with the frame of "Cancel" on a real screen |
| The focus goes back to what opened a dialog | keyboard paths "Application page: after the licenses and after the content rating…", "Sources: in the question about where to install…", "Sources: the dialog "Add Source"…" | nothing |
| An address that is refused keeps "Add Source…" open | `FlatpakRepoAddressTest`; keyboard path "Sources: the dialog "Add Source"…"; scenarios `flatpak-add-repo`, `flatpak-add-repo-simple` | a screen reader |
| No row is chosen nor tinted when a list opens after a click | keyboard path "Lists: opened with the mouse…" | the owner's VM, where it was seen |
| The Installed page is named as its tab; the text of the search field is not cut | keyboard path "Installed: the page is named as its tab…" | the French words on a real screen (`pages-light`) |
| One search field in the search mode; the button of the menu is a button | keyboard path "The page of the search mode has one search field on a narrow window…" | a screen reader |
| Texts that can be read, the kind of a license on an icon, a plate behind the icon of a font | keyboard path "Colours: every text of a card, of a row and of a tile of Installed…" (Breeze Light; the other cases are computed in `docs/internal/STATE.md`) | the plate on a real dark screen (`pages-dark`, with a font installed) |
| The progress of the search for updates reaches 100 without a Flatpak repository | scenario `updates-flatpak-alone` | nothing |

"Still manual" is what these two tools leave. The real password window, how
many times it shows, and the look on a real screen in the light and the dark
theme are for "The acceptance test in a VM", above.

## When Mageia's applet shows updates and Emporium says "Up to date"

Mageia's applet starts MageiaUpdate, which uses urpmi. Emporium uses
PackageKit, whose backend on Mageia 10 is dnf5. They have separate lists of
repositories and separate caches, so they can disagree. The case below was
reproduced on 2026-12-08 in a `mageia:10` container with a local test
repository (a package installed in version 1, then version 2 published).

First press F5 in Emporium, or "Refresh" on the Updates page, and wait for
the lists to be downloaded (up to a minute). If the updates appear, the cause was the age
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
  is missing, the updates repository is off for dnf: turn on "Updates"
  (`updates-x86_64`) in Emporium, menu "Sources", "Advanced Settings…", or run
  `pkgcli repo-enable updates-x86_64`. Nonfree and Tainted have their own
  updates repositories (`updates-x86_64-nonfree`, `updates-x86_64-tainted`),
  behind the switch "Non-free software and codecs" of the same page.
- `dnf5 check-upgrade --refresh` downloads the lists again and prints one
  line per pending update (name, new version, repository), or nothing when
  the system is up to date. If it prints updates, dnf sees them.
  If it prints nothing while MageiaUpdate lists updates, the mirror dnf uses
  is behind the one MageiaUpdate uses (dnf takes a mirror from Mageia's mirror
  list, MageiaUpdate has its own): wait, then run the command again.
- `pkgcli list-updates` prints what PackageKit, and therefore Emporium,
  knows, without downloading anything. If `dnf5 check-upgrade --refresh`
  printed updates and this prints none, PackageKit's lists are old:
  `pkgcli refresh force`, then run it again.
- If `pkgcli list-updates` prints updates and Emporium still says "Up to
  date" after F5, it is a bug of Emporium: report it with the three outputs
  and the output of `QT_FORCE_STDERR_LOGGING=1 emporium`.

Why the lists can be old: PackageKit only downloads the lists of a
repository again when they are older than dnf's `metadata_expire`, 48 hours
on Mageia 10 (`dnf5 --dump-repo-config=updates-x86_64 | grep
metadata_expire`), unless the refresh is forced. Discover never forces it.
Emporium forces it when it starts, at most once an hour, and when F5 or
"Refresh" is used, at most once every five minutes. A forced refresh
downloads about 31 MB for the core and updates repositories of Mageia 10.
