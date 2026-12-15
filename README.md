<!--
SPDX-FileCopyrightText: 2026 Raphaël Perrin
SPDX-License-Identifier: CC0-1.0
-->

<div align="center">

# Emporium

<img src="branding/emporium.svg" width="96" height="96" alt="Emporium icon">

**A software center for Mageia with Plasma, built on KDE Discover.**

[![CI](https://github.com/VertOurs/Emporium/actions/workflows/ci.yml/badge.svg?branch=Main)](https://github.com/VertOurs/Emporium/actions/workflows/ci.yml)
[![License: GPL-2.0-only OR GPL-3.0-only](https://img.shields.io/badge/license-GPL--2.0--only%20OR%20GPL--3.0--only-blue.svg)](COPYING)

</div>

> **Status: work in progress, unofficial.** Emporium is not a KDE project and
> is not supported by KDE or by Mageia. It is built and checked in a
> `mageia:10` container, and its owner tests it by hand in a Mageia 10
> virtual machine before a merge. There is no RPM package of Emporium yet.

![The Explore page](docs/screenshots/explore-light.png)

<details>
<summary>More screenshots: application, Installed, Updates, settings, dark theme</summary>

![The page of an application](docs/screenshots/application-light.png)
![The Installed page](docs/screenshots/installed-light.png)
![The Updates page](docs/screenshots/updates-light.png)
![The settings: sources](docs/screenshots/sources-light.png)
![The Explore page in Breeze Dark](docs/screenshots/explore-dark.png)

</details>

The screenshots are rendered by `tools/check.sh --screenshots` with the test
backend of Discover: the applications they show are fake.

## What it is

Emporium is a software center for the Plasma desktop. It finds, installs,
updates and removes RPM packages (through PackageKit and dnf5) and Flatpak
applications, as well as Plasma add-ons and firmware.

It is based on [KDE Discover](https://apps.kde.org/discover/) 6.5.x
([source](https://invent.kde.org/plasma/discover)): the engine (backends,
transactions, updates) is the one of Discover, and only the interface is
different. The interface is organised like GNOME Software, with Explore,
Installed and Updates tabs, and keeps the Breeze look of Plasma. Thanks to
the authors of KDE Discover, whose work this is for the most part.

## Features

- **Three tabs** (Explore, Installed, Updates) at the top of the window, a
  Plasma tab for add-ons, and the search field in the header.
- **Explore**: the categories as tiles, then a "Mageia Selection" of
  applications, read from a text file a distribution can edit.
- **One entry per application**: an application available as a Mageia
  package and on Flathub is listed once, and its page offers both sources.
  Flatpak is preferred by default; "Preferred Source" in the settings changes
  it.
- **Installed**: one card per application, with an "RPM" or "Flatpak" badge.
- **Updates**: the package lists are refreshed at start (at most once an
  hour) and with F5.
- **Settings**: the preferred source, then the sources, with the main
  repositories of Mageia described in plain words.
- **Privacy**: no usage statistics, reviews off by default, no request to
  `autoconfig.kde.org`. Every server it contacts is listed in
  [`docs/PRIVACY.md`](docs/PRIVACY.md).
- **Next to Discover**: its own program name, D-Bus name, configuration and
  cache, so it runs beside the Discover of Mageia without touching it.
- **Keyboard**: the keyboard paths of its pages are checked by
  `tools/check.sh` (`tools/tests/interactions.qml`).
- **French translation** of its own strings.

The full list of differences with KDE Discover is in
[`CHANGELOG.md`](CHANGELOG.md).

## Install / Build

There is no package yet: Emporium is built from source, into a private
prefix.

### Requirements

Mageia 10 (Plasma 6.5, Qt 6.10, KDE Frameworks 6.22). Other distributions
are not tested.

One package matters more than the others: `libdnf5-plugin-appstream`. It is
what gives PackageKit the catalog of applications of Mageia's repositories.
A Plasma installation of Mageia 10 does not have it, and without it neither
Emporium nor Discover can list any RPM application. `tools/build-mageia.sh
deps` installs it.

### Build and run

```sh
git clone https://github.com/VertOurs/Emporium.git
cd Emporium
tools/build-mageia.sh deps    # once, asks for the root password
systemctl restart packagekit  # once, as root, after the line above
tools/build-mageia.sh         # build, then start Emporium
```

Everything is installed into `build-mageia/prefix`; nothing goes into `/usr`
and the Discover of Mageia is left untouched. Both can run at the same time:
Emporium has its own name on the session bus, its own configuration
(`~/.config/emporiumrc`) and its own cache (`~/.cache/emporium`).

To start it again later: `tools/build-mageia.sh run`.

## Reporting a bug

Please report problems at <https://github.com/VertOurs/Emporium/issues>, not
to KDE: say what you did, what happened, and add the output of
`QT_FORCE_STDERR_LOGGING=1 tools/build-mageia.sh run` if you can. Security
problems: see [`SECURITY.md`](SECURITY.md).

## Contributing

See [`CONTRIBUTING.md`](CONTRIBUTING.md): scope, development setup, checks
before a pull request, commit and branch conventions.

Other documents:

- [`DESIGN.md`](DESIGN.md): how the interface is built.
- [`docs/TESTING.md`](docs/TESTING.md): the manual test checklist.
- [`CLAUDE.md`](CLAUDE.md) and `docs/internal/`: working rules and state of
  the project.

Developed with AI assistance (Claude Code), following the rules of
`CLAUDE.md`.

## License

Emporium is free software. Like KDE Discover, it is made of files under the
GNU General Public License (version 2 or 3) and the GNU Lesser General Public
License; each file says which one, and the texts are in
[`LICENSES/`](LICENSES/). See [`COPYING`](COPYING).

© 2026 Raphaël Perrin for Emporium; © 2010-2025 the authors of KDE Discover
for the code it is based on.
