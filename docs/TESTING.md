<!--
SPDX-FileCopyrightText: 2026 Raphaël Perrin
SPDX-License-Identifier: CC0-1.0
-->

# Manual tests on Mageia 10

The automatic check (`tools/check.sh`) proves that the interface loads
without QML errors on a fake catalogue, and runs the keyboard paths of
`tools/tests/interactions.qml` on it. Everything below needs a real Plasma
session and real backends, and has to be done by hand. Lines marked (s) were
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
- [ ] Mageia 10: Cancel is grey as soon as the download or the removal of an
      RPM has started (PackageKit's dnf5 backend cannot stop there), and the
      task ends as installed or removed, never as "cancelled".
- [ ] `dnf install kcolorchooser`, with Flathub added: a search for
      kcolorchooser gives one entry, marked as installed; its page says
      "From Mageia" and offers Remove; it is listed in Installed.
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
- [ ] "Update All" runs to the end; progress is visible on every tab.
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

`emporium --test SCRIPT.qml --backends NAMES` runs a script of
`tools/tests/real/` on the backends named. These scripts really install and
remove packages: run them in a throw-away `mageia:10` container (set up as
`docs/internal/STATE.md` says, with a polkit rule that answers yes), never on
a machine in use. Each one was run on 14 Dec. 2026 in that container.

- `tools/tests/real/installed-source.qml` with `--backends
  packagekit-backend,flatpak-backend` (kcolorchooser installed as an RPM,
  Flathub added; changes nothing): prints what a search for kcolorchooser
  lists and what its page shows. Expected: one entry, "from Mageia
  (installed)", and a page with Remove.
- `tools/tests/real/selection-cards.qml` with `--backends
  packagekit-backend,flatpak-backend`, then with `--backends
  packagekit-backend` (changes nothing): prints the name, the source and
  the icon of every card of the selection. Expected with Flathub: 20 cards,
  none with "applications-other".
- `tools/tests/real/group-switch.qml` with `--backends packagekit-backend`:
  clicks "Non-free software and codecs" twice and prints every change of
  the line. Expected: "BUSY (sign shown, count 1 of 4)" right after the
  click, the switch unchanged until the last repository, then "ON, idle";
  the same the other way; `dnf5 repolist` as before at the end.
- `tools/tests/real/flathub-switch.qml` with `--backends flatpak-backend`:
  clicks the switch of Flathub three times (remove, add, remove when
  Flathub was there). Compare with `flatpak remotes`.
- `tools/tests/real/flatpak-remotes-watch.qml` with `--backends
  flatpak-backend`: prints for 100 seconds what Emporium knows of the
  remotes while they are changed from a terminal.
- `tools/tests/real/install-flatpak.qml` with `--backends flatpak-backend`
  (Flathub added "for me only"): installs KColorChooser, or removes it when
  it is installed. Compare `flatpak list --user --app` and polkitd's log
  before and after: no password.
- `tools/tests/real/add-flatpak-repo.qml` with `--backends flatpak-backend`
  (first `curl -o /tmp/flathub-beta.flatpakrepo
  https://dl.flathub.org/beta-repo/flathub-beta.flatpakrepo`): adds Flathub
  Beta by its address, removes it, adds it from the file, and prints the
  remotes after each step.
- `tools/tests/real/cancel-flatpak.qml` with `--backends flatpak-backend`
  (Flathub added): starts the installation of KColorChooser and cancels the
  download. Expected: "END: installed: false" and no "TypeError" in the log.
- `tools/tests/real/cancel-late.qml` with `--backends packagekit-backend`:
  presses Install or Remove on the page of KMines and tries Cancel once the
  package manager is at work. Expected on Mageia 10: "Cancel is off: nothing
  to press", then "END: installed: …, reported as cancelled: false". With
  `EMPORIUM_TRUST_ALLOW_CANCEL=1` in the environment (the behaviour of
  Discover) the script presses Cancel, PackageKit answers "cancelled" after
  the work is done, and the end line still says "reported as cancelled:
  false".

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
