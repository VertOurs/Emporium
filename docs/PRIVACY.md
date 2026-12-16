<!--
SPDX-FileCopyrightText: 2026 Raphaël Perrin
SPDX-License-Identifier: CC0-1.0
-->

# Privacy: which servers Emporium contacts

Emporium has no server of its own and no account. It sends no usage
statistics: the telemetry of KDE Discover (KUserFeedback, to
`telemetry.kde.org`) is never loaded (`feedbackLoader` in
`discover/qml/SoukWindow.qml` is inactive; `tools/check.sh` checks that no
`UserFeedback.*` file is created).

It does contact other servers, as KDE Discover does. Each one sees the IP
address of the machine. "Verified" below means the request was seen in a log
of a real run; "read" means it was only read in the code.

| Server | When | What is sent | How to avoid it |
|---|---|---|---|
| The Mageia mirrors configured in `/etc/yum.repos.d` | By PackageKit (a system service), when the lists are refreshed (at the start of Emporium, at most once an hour, and on F5: about 31 MB) and when a package is downloaded | The files requested | Disable the repository in Settings. The "Enable for Emporium" button, shown when urpmi uses Tainted or Nonfree and dnf does not, adds those repositories of the same mirrors |
| The address typed in "Add Source…" for Flatpak (Sources, Advanced Settings), if any | Once, when the repository is added: the `.flatpakrepo` file is downloaded from it | The address typed | Do not add a repository by address; a `.flatpakrepo` file chosen on the disk contacts nobody until the repository is used |
| The Flatpak remotes that are configured (Flathub: `dl.flathub.org`) | When the lists are refreshed, when an application is installed or updated; and for the logo of the remote (`https://dl.flathub.org/repo/logo.svg`), when a list or the page of an application shows which source an application comes from | The files requested | Remove the remote in Settings |
| `odrs.gnome.org` (Open Desktop Ratings Service, GNOME) | Only while "Show Reviews" is on (it is off by default). At every start: the file of all ratings. On the page of an application: its reviews | For the reviews of one application: its identifier, the language, the name of the distribution and a `user_hash`, a salted hash of the login name and of `/etc/machine-id` that is the same at every request (read: `libdiscover/appstream/OdrsReviewsBackend.cpp`). While it is off the log says "reviews are off, the ratings are not fetched" and no `ratings` file is written (seen in a `mageia:10` container on 2026-12-08; no network capture was made) | Leave "Show Reviews" off |
| The servers named by the catalogs for screenshots (for Mageia's catalog: many different hosts, 134 addresses of 2 026 in plain HTTP, counted by review 1) | When the page of an application is opened | The address of the picture: a network observer learns which page is looked at | Not possible |
| `api.kde-look.org`, `store.kde.org` (KDE Store) | When Plasma add-ons are listed, installed or updated (read: KNewStuff backend) | The requests of KNewStuff | Do not open the add-ons |
| `cdn.fwupd.org` (LVFS, firmware) | When updates are checked, if the machine has updatable firmware (read: `libdiscover/backends/FwupdBackend/FwupdBackend.cpp`) | The request, with the user agent `plasma-discover/<version>` | Start with `--backends` without `fwupd-backend` |
| `github.com` | Only when a link of the About page is clicked | What a browser sends | Do not click |

Not contacted: `telemetry.kde.org` (see above); avatar servers (the About
page of Emporium shows no avatar).

What is stored on the machine: `~/.config/emporiumrc` (settings),
`~/.local/state/emporiumstaterc` (window size), `~/.cache/emporium`
(pictures, and the ratings file while reviews are on). Emporium reads, and never
writes, `~/.config/discoverrc` (the "apply updates at the next restart"
setting of System Settings).

Not contacted any more: `autoconfig.kde.org`. The applications the Explore
page shows first come from a file installed with Emporium
(`share/emporium/selection.txt`). A distribution can point Emporium to a
list on a server with `emporium/featuredurlrc`; that server is then
contacted at every start.

`tools/check.sh` starts the real program with the dummy backend: reviews
being off and the selection local, its runs only ask the web for the
screenshots the dummy applications name.
