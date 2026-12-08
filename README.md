<!--
SPDX-FileCopyrightText: 2026 Raphaël Perrin
SPDX-License-Identifier: CC0-1.0
-->

# Emporium

Emporium is a software center for **Mageia 10** with the Plasma desktop. It
finds, installs, updates and removes RPM packages (through PackageKit and
dnf5) and Flatpak applications, as well as Plasma add-ons and firmware.

It is based on [KDE Discover](https://apps.kde.org/discover/) 6.5.x: the
engine (backends, transactions, updates) is the one of Discover, and only the
interface is different. The interface is organised like GNOME Software, with
Explore, Installed and Updates tabs, and keeps the Breeze look of Plasma.

Emporium is not a KDE project and is not supported by KDE or by Mageia.
The repository is still named `souk`, the first name of the project.

![The Explore page](docs/screenshots/explore-light.png)

## Requirements

Mageia 10 (Plasma 6.5, Qt 6.10, KDE Frameworks 6.22). Other distributions
are not tested.

One package matters more than the others: `libdnf5-plugin-appstream`. It is
what gives PackageKit the catalog of applications of Mageia's repositories.
A Plasma installation of Mageia 10 does not have it, and without it neither
Emporium nor Discover can list any RPM application. `tools/build-mageia.sh
deps` installs it.

## Build and run

```sh
git clone https://github.com/VertOurs/souk.git
cd souk
tools/build-mageia.sh deps    # once, asks for the root password
systemctl restart packagekit  # once, as root, after the line above
tools/build-mageia.sh         # build, then start Emporium
```

Everything is installed into `build-mageia/prefix`; nothing goes into `/usr`
and the Discover of Mageia is left untouched. Both can run at the same time:
Emporium has its own name on the session bus, its own configuration
(`~/.config/emporiumrc`) and its own cache (`~/.cache/emporium`).

To start it again later: `tools/build-mageia.sh run`.

There is no RPM package of Emporium yet.

## Reporting a bug

Please report problems at <https://github.com/VertOurs/souk/issues>, not to
KDE: say what you did, what happened, and add the output of
`QT_FORCE_STDERR_LOGGING=1 tools/build-mageia.sh run` if you can.

## Documents

- [`CHANGELOG.md`](CHANGELOG.md): what differs from KDE Discover.
- [`DESIGN.md`](DESIGN.md): how the interface is built.
- [`docs/PRIVACY.md`](docs/PRIVACY.md): which servers Emporium contacts.
- [`docs/TESTING.md`](docs/TESTING.md): the manual test checklist.
- [`CLAUDE.md`](CLAUDE.md) and `docs/internal/`: working rules and state of
  the project.

## Licence

Emporium is free software. Like KDE Discover, it is made of files under the
GNU General Public License (version 2 or 3) and the GNU Lesser General Public
License; each file says which one, and the texts are in
[`LICENSES/`](LICENSES/). See [`COPYING`](COPYING).

© 2026 Raphaël Perrin for Emporium; © 2010-2025 the authors of KDE Discover
for the code it is based on.
