<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

<div align="center">

# Emporium

<img src="branding/emporium.svg" width="96" height="96" alt="Emporium icon">

**A software center for Mageia with Plasma, built on KDE Discover.**

[![CI](https://github.com/VertOurs/Emporium/actions/workflows/ci.yml/badge.svg?branch=Main)](https://github.com/VertOurs/Emporium/actions/workflows/ci.yml)
[![License: GPL-3.0-only](https://img.shields.io/badge/license-GPL--3.0--only-blue.svg)](COPYING)

</div>

> **Status: version 1.0.0, not announced, unofficial.** Emporium is not a
> KDE project and is not supported by KDE or by Mageia. The version is a tag
> of this repository, `emporium-v1.0.0`; there is no package repository, and
> the RPM package is built from the sources (see [Install](#install)). The
> project will be announced, and open to testers, at the end of its second
> version (see [`ROADMAP.md`](ROADMAP.md), in French). Every change is built
> and checked in a `mageia:10` container, and its owner tests it in a Mageia 10
> virtual machine with the automatic acceptance tool of the repository
> ([`docs/TESTING.md`](docs/TESTING.md)).

![Emporium on Mageia 10, in French: the Explore page, with the tabs Explore, Installed, Updates and Plasma in the header, twelve tiles of categories, then the Mageia Selection with the cards of Okular, Kate, KeePassXC, GIMP, Inkscape and digiKam](docs/screenshots/readme/explore-light.png)

<details>
<summary>More screenshots: an application, Installed, Sources, Updates, dark theme</summary>

The page of an application:

![The page of KMines, a game of KDE packaged by Mageia: a tinted banner with its icon, its name and its author, the button to install it from Mageia at the right, then four tiles (version, size with its dependencies, licence, age rating) and the top of its screenshot](docs/screenshots/readme/application-light.png)

The Installed page, as a list:

![The Installed page: 80 items, sorted by name, the choice between List and Tiles, and the first applications, each with its RPM badge, its version, its size and a Remove button](docs/screenshots/readme/installed-light.png)

The Sources page:

![The Sources page: in the Flatpak card, Flathub with one switch, off, and the line to add another source; in the Mageia 10 card, Mageia, always on, and one switch for the non-free software and codecs; then two switches for the 32-bit software, and the top of the line of the advanced settings](docs/screenshots/readme/sources-light.png)

The Updates page:

![The Updates page: one update of the system software, rootcerts, ticked, with its RPM badge, its version and its size; the buttons to update all and to refresh at the top, and the total size at the bottom](docs/screenshots/readme/updates-light.png)

The same pages in Breeze Dark:

![The Explore page in Breeze Dark: the same tiles of categories and the same Mageia Selection](docs/screenshots/readme/explore-dark.png)
![The page of KMines in Breeze Dark, with its banner in a dark tint](docs/screenshots/readme/application-dark.png)
![The Installed page in Breeze Dark, as a list, with the same first applications](docs/screenshots/readme/installed-dark.png)
![The Sources page in Breeze Dark, with the same cards and switches](docs/screenshots/readme/sources-dark.png)

</details>

The screenshots were taken on 23 December 2026 in a Mageia 10 virtual machine
(Plasma 6.5.5 on Wayland, in French, without Flathub) by
`tools/vm-acceptance.sh`, and cropped on the window of Emporium.

## What it is

Emporium is a software center for the Plasma desktop. It finds, installs,
updates and removes RPM packages (through PackageKit and dnf5) and Flatpak
applications, as well as Plasma add-ons and firmware.

It is based on [KDE Discover](https://apps.kde.org/discover/) 6.5.6
([source](https://invent.kde.org/plasma/discover)): the engine (backends,
transactions, updates) is the one of Discover, with a few changes for Mageia,
and the interface is new. The interface is organised like GNOME Software, with Explore,
Installed and Updates tabs, and keeps the Breeze look of Plasma. Thanks to
the authors of KDE Discover, whose work this is for the most part.

## Features

- **Three tabs** (Explore, Installed, Updates) at the top of the window, a
  Plasma tab for add-ons, and the search in the header.
- **Explore**: the categories as tiles, then a "Mageia Selection" of
  applications, read from a text file a distribution can edit.
- **One page per application**: an application available as a Mageia
  package and on Flathub is listed once, and the source button of its page
  has a menu to choose between them. Flatpak is the preferred source by
  default; Preferences change it.
- **The page of an application**: a banner tinted with the colour of its
  icon, with the Install or Remove, Launch and source buttons at its right,
  then tiles for the version, the size, the licence and the age rating, and
  a formatted description.
- **Installed**: a list or tiles, in sections by type, with an "RPM" or
  "Flatpak" badge on each application.
- **Updates**: each row has the badge of its source ("RPM" or "Flatpak")
  and the version of the update in a column of its own. The package lists
  are refreshed at start (at most once an hour) and with F5; while
  PackageKit refreshes them, Emporium waits for it instead of showing an
  error.
- **Sources in plain words**: Flathub is one switch, other Flatpak
  repositories are added with "Add Source…", and the repositories of
  Mageia are in groups described in plain words, one switch per group
  ("Non-free software and codecs", "32-bit", "32-bit non-free software and
  codecs"). "Advanced Settings…" has one switch per repository.
- **Flatpak for me only or for the whole computer**: when Flathub is added,
  Emporium asks where its applications go; "For me only", the default,
  needs no password.
- **The password for one hour, as an option**: polkit can keep the
  authorisation for an hour, so that the password is asked once to install
  and once to remove. It holds for every program, not only Emporium, and during
  that hour anyone at the open session installs and removes without a question.
  Nothing is installed for that by default: it is a
  package of its own, `emporium-polkit-keep`, which writes nothing to
  `/etc`. [`docs/POLKIT.md`](docs/POLKIT.md) (in French) says what it does
  and how to undo it.
- **Keyboard**: a page lists the keyboard shortcuts (Ctrl+Alt+,), and the
  keyboard paths of the pages are checked by `tools/check.sh`
  (`tools/tests/interactions.qml`).
- **Privacy**: no usage statistics, reviews off by default. Every server it
  contacts, some of them at each start, is listed in
  [`docs/PRIVACY.md`](docs/PRIVACY.md), with the way to avoid it.
- **Next to Discover**: its own program name, D-Bus name, configuration and
  cache, and a package that puts its files in a directory of its own,
  `/usr/lib64/emporium`: it is installed and runs beside the Discover of
  Mageia without touching it.
- **French translation** of its own strings.

The full list of differences with KDE Discover is in
[`CHANGELOG.md`](CHANGELOG.md).

## Install

No package repository offers Emporium: its RPM package is built from the
sources, on the machine, then installed with dnf. So nothing updates it by
itself: an update is a new build, by hand (below).

### Requirements

Mageia 10 (Plasma 6.5, Qt 6.10, KDE Frameworks 6.22) on x86_64 only. Other
architectures and other distributions are not tested.

One package matters more than the others: `libdnf5-plugin-appstream`. It is
what gives PackageKit the catalog of applications of Mageia's repositories.
A Plasma installation of Mageia 10 does not have it, and without it neither
Emporium nor Discover can list any RPM application. The package of Emporium
requires it, and `tools/build-mageia.sh deps` installs it.

### Build the package and install it

```sh
git clone https://github.com/VertOurs/Emporium.git
cd Emporium
git checkout emporium-v1.0.0  # the version 1.0.0; without this line: Main, the newest work
tools/build-mageia.sh deps    # once, asks for a password: the build dependencies
su -c 'dnf install rpm-build' # once: rpmbuild
tools/build-rpm.sh            # builds the packages; its last lines are their paths
su -c 'dnf install ./build-rpm/RPMS/x86_64/emporium-*.x86_64.rpm'
su -c 'systemctl restart packagekit'  # once, after the first installation
```

Emporium is then in the application menu, and `emporium` starts it from a
terminal.

The build of the tag makes `emporium-1.0.0-1.mga10.x86_64.rpm`. The build of
any other commit names it in its release,
`emporium-<version>-0.<date of the commit>.git<short sha>.mga10.x86_64.rpm`.

To update: `git switch Main && git pull` for the newest work, or `git fetch`
then `git checkout` of a newer tag, then `tools/build-rpm.sh` and the same `dnf
install`: the newer build replaces the older one. To go back to an older build,
use `dnf downgrade` with its file (dnf 5 also goes back when `dnf install` is
given the file of an older build); to install the same build again, `dnf
reinstall`.

To remove Emporium: `su -c 'dnf remove emporium'`. dnf also removes the packages
that came with it and that nothing else needs, and lists them before it asks.
`libdnf5-plugin-appstream` is one of them, unless you or
`tools/build-mageia.sh deps` installed it: without it, Discover no longer lists
the RPM applications. To keep it, first run
`su -c 'dnf mark user libdnf5-plugin-appstream'`.

The package installs next to the Discover of Mageia, which it requires and
leaves untouched. Everything is in `/usr/lib64/emporium`, but four files:
the launcher `/usr/bin/emporium`, its desktop file, its metainfo file and
its icon. No file of the two packages has the same path; Discover keeps
its own plugins and translations, and the links (`appstream:`,
`flatpak+https:`) still open Discover. Both can run at the same time:
Emporium has its own name on the session bus, its own configuration
(`~/.config/emporiumrc`) and its own cache (`~/.cache/emporium`).

### The password for one hour (optional)

`tools/build-rpm.sh` also builds `emporium-polkit-keep`, which nothing
installs unless you ask for it:

```sh
su -c 'dnf install ./build-rpm/RPMS/noarch/emporium-polkit-keep-*.noarch.rpm'
```

polkit then remembers the password for one hour instead of 5 minutes, for
every program that uses polkit: read [`docs/POLKIT.md`](docs/POLKIT.md) (in
French), "Avec le paquet RPM", before installing it. Nothing is written to `/etc`, and `su -c
'dnf remove emporium-polkit-keep'` undoes it.

### For development: build into a working prefix

Without a package, into `build-mageia/prefix` (nothing goes into `/usr`):

```sh
tools/build-mageia.sh deps    # once, asks for a password
systemctl restart packagekit  # once, as root, after the line above
tools/build-mageia.sh         # build, then start Emporium
```

To start it again later: `tools/build-mageia.sh run`.

## Reporting a bug

Please report problems at <https://github.com/VertOurs/Emporium/issues>, not
to KDE: say which package you have (`rpm -q emporium`), what you did, what
happened, and add the output of
`QT_FORCE_STDERR_LOGGING=1 emporium` (or `QT_FORCE_STDERR_LOGGING=1
tools/build-mageia.sh run` for a build without the package) if you can. Security
problems: see [`SECURITY.md`](SECURITY.md).

## Contributing

See [`CONTRIBUTING.md`](CONTRIBUTING.md): scope, development setup, checks
before a pull request, commit and branch conventions.

Other documents:

- [`DESIGN.md`](DESIGN.md): how the interface is built.
- [`docs/TESTING.md`](docs/TESTING.md): how Emporium is tested, and the
  acceptance test in a virtual machine.
- [`docs/PRIVACY.md`](docs/PRIVACY.md) and [`docs/POLKIT.md`](docs/POLKIT.md):
  the servers it contacts, and the password.
- [`CLAUDE.md`](CLAUDE.md) and `docs/internal/`: working rules and state of
  the project.

Developed with AI assistance (Claude Code), following the rules of
`CLAUDE.md`.

## License

Emporium is free software. The program as it is built, and its package,
are under the GNU General Public License, version 3 only (`GPL-3.0-only`).
Like KDE Discover, it is made of files under the GNU General Public License
(version 2 or 3) and the GNU Lesser General Public License; each file says
which one, and the texts are in [`LICENSES/`](LICENSES/). See
[`COPYING`](COPYING).

© 2026 VertOurs for Emporium; © 2010-2025 the authors of KDE Discover
for the code it is based on.
