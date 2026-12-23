<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Security policy

## Supported versions

| Version | Security fixes |
|---|---|
| 1.0.0 (tag `emporium-v1.0.0`), the latest version | yes, as a new version (`1.0.1`, and so on) |
| the latest commit of the `Main` branch | yes |
| any older version or commit | no |

There is no package repository: a fix reaches a machine when the package is
built again from the sources and installed (`README.md`, "Install"). Nothing
announces it on the machine; the versions are in
[`CHANGELOG.md`](CHANGELOG.md).

## Reporting a vulnerability

Please do not open a public issue. Report it privately through GitHub:
**Security** tab of this repository, then **Report a vulnerability**.

Include what you found, how to reproduce it, the version of the package
(`rpm -q emporium emporium-polkit-keep`; for a development build, the commit:
`git rev-parse --short HEAD` in your clone) and your Mageia version
(`cat /etc/os-release`).

## What to expect

Emporium is maintained by one person. You will get an acknowledgement
within seven days. There is no committed delay for a fix; you will be kept
informed, and credited in the changelog unless you prefer otherwise.

## Scope

In scope:

- the code Emporium adds or changes: the interface (`Souk*.qml`), the
  upstream files listed under "Moving to a newer Discover" in
  `docs/internal/STATE.md`, and the files it reads from outside the
  process (the selection of the Explore page, the list of same
  applications, the vendor file `emporium/featuredurlrc`);
- the servers it contacts and what it sends them
  ([`docs/PRIVACY.md`](docs/PRIVACY.md));
- the packages: `packaging/`, that is the `.spec`, what it installs and
  where, the scriptlets that `emporium-polkit-keep` runs as root when it is
  installed or removed, and the setting of polkit it brings
  ([`docs/POLKIT.md`](docs/POLKIT.md), in French, says what that setting
  gives and to whom); the optional files of `packaging/polkit/`;
- the scripts of `tools/`.

Out of scope: the code of KDE Discover that Emporium did not change, and
PackageKit, dnf5, Flatpak, polkit, fwupd, Qt and KDE Frameworks. Report
those to their upstream projects (KDE for Discover), or to Mageia for its
packages. If you are not sure where a problem comes from, report it here
privately; it will be forwarded.
