<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Privacy: which servers Emporium contacts

Emporium has no server of its own and no account. It sends no usage
statistics: the telemetry of KDE Discover (KUserFeedback, to
`telemetry.kde.org`) is never loaded (`feedbackLoader` in
`discover/qml/SoukWindow.qml` is inactive; `tools/check.sh` checks that no
`UserFeedback.*` file is created).

It does contact other servers, as KDE Discover does. Each one sees the IP
address of the machine. "Verified" below means the request was seen during a
real run; "read" means it was only read in the code.

**At every start**, before anything is clicked, Emporium asks: the mirrors of
Mageia (at most once an hour) and the Flatpak remotes, the servers of KDE for
the Plasma add-ons, and `cdn.fwupd.org` for the firmware. "Starting without
the add-ons and the firmware", below, avoids the last two.

| Server | When | What is sent | How to avoid it |
|---|---|---|---|
| The Mageia mirrors configured in `/etc/yum.repos.d` | By PackageKit (a system service), when the lists are refreshed (at the start of Emporium, at most once an hour, and on F5: about 31 MB) and when a package is downloaded | The files requested | Turn the repository off in Sources. The "Enable for Emporium" button, shown when urpmi uses Tainted or Nonfree and dnf does not, adds those repositories of the same mirrors |
| The address typed in "Add Source…" for Flatpak (Sources, and its Advanced Settings), if any | Once, when the repository is added: the `.flatpakrepo` file is downloaded from it | The address typed | Do not add a repository by address; a `.flatpakrepo` file chosen on the disk contacts nobody until the repository is used |
| The Flatpak remotes that are configured (Flathub: `dl.flathub.org`) | When the lists are refreshed, when an application is installed or updated; and for the logo of the remote (`https://dl.flathub.org/repo/logo.svg`), when a list or the page of an application shows which source an application comes from | The files requested | Remove the remote in Sources |
| `odrs.gnome.org` (Open Desktop Ratings Service, GNOME) | Only while "Show Reviews" is on (it is off by default). At every start: the file of all ratings. On the page of an application: its reviews | For the reviews of one application: its identifier, the language, the name of the distribution and a `user_hash`, a salted hash of the login name and of `/etc/machine-id` that is the same at every request (read: `libdiscover/appstream/OdrsReviewsBackend.cpp`). While it is off the log says "reviews are off, the ratings are not fetched" and no `ratings` file is written (seen in a `mageia:10` container on 2026-12-08; no network capture was made) | Leave "Show Reviews" off |
| The servers named by the catalogs for screenshots (for Mageia's catalog: many different hosts, 134 addresses of 2 026 in plain HTTP, counted by review 1) | When the page of an application is opened | The address of the picture: a network observer learns which page is looked at | Not possible |
| `autoconfig.kde.org`, `cdn.kde.org` (KDE) | **At every start**, whether the Plasma tab is opened or not: the plugin of the Plasma add-ons (KNewStuff, `kns-backend`) reads the list of its providers for each kind of add-on, `https://autoconfig.kde.org/ocs/providers.xml` for 8 of the 9 kinds of Mageia 10 and `https://cdn.kde.org/khotnewstuff/v1/fonts-providers.xml` for the fonts (verified on 22 Dec. 2026 on the installed package, with a DNS server that writes down the names it is asked; the addresses are in the `.knsrc` files of the system) | The files requested | Start without `kns-backend` (below) |
| `api.kde-look.org`, `store.kde.org` (KDE Store) | When Plasma add-ons are listed, installed or updated (read: KNewStuff backend) | The requests of KNewStuff | Do not open the Plasma tab, or start without `kns-backend` |
| `cdn.fwupd.org` (LVFS, firmware) | **At every start**, even on a machine that has no firmware to update: the plugin of the firmware (`fwupd-backend`) checks for updates as soon as it is loaded (verified on 22 Dec. 2026, the same run; `libdiscover/backends/FwupdBackend/FwupdBackend.cpp`) | The request, with the user agent `plasma-discover/<version>` | Start without `fwupd-backend` (below) |
| The site of a link: `github.com` for the About page, the site of its publisher for the page of an application or the changes of an update | Only when the link is clicked; the browser opens it | What a browser sends | Do not click |

Not contacted: `telemetry.kde.org` (see above); avatar servers (the About
page of Emporium shows no avatar).

## Starting without the add-ons and the firmware

```sh
emporium --backends packagekit,flatpak
```

Emporium then loads these two plugins and no other
(`libdiscover/DiscoverBackendsFactory.cpp`: only the names given are loaded;
seen in a `mageia:10` container on 23 Dec. 2026, in `/proc/<pid>/maps`: the two
plugins named, instead of four). The Plasma tab is empty and the firmware is
not checked. It holds for that start only: the entry of the application menu
loads every plugin.
Loading the add-ons only when their tab is opened is planned
(`ROADMAP.md`, V2).

## What stays on the machine

`~/.config/emporiumrc` (settings), `~/.local/state/emporiumstaterc` (window
size), `~/.cache/emporium` (pictures, and the ratings file while reviews are
on). Emporium reads, and never writes, `~/.config/discoverrc` (the "apply
updates at the next restart" setting of System Settings).

## The selection of the Explore page

It comes from a file installed with Emporium (`share/emporium/selection.txt`),
not from a server: Discover fetches its own list from `autoconfig.kde.org`,
Emporium does not (it still asks that server for the add-ons, above). A
distribution can point Emporium to a list on a server with
`emporium/featuredurlrc`; that server is then contacted at every start.

`tools/check.sh` starts the real program with the dummy backend: reviews
being off and the selection local, its runs only ask the web for the
screenshots the dummy applications name.
