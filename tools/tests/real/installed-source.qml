/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real backends, never run by tools/check.sh. It
 * changes nothing on the system.
 *
 *   emporium --test tools/tests/real/installed-source.qml --backends packagekit-backend,flatpak-backend
 *
 * With kcolorchooser installed as an RPM and Flathub added: the catalog of
 * Mageia and the one of Flathub both have org.kde.kcolorchooser. Expected:
 * InstalledSource.qml. Lines start with "installed-source:".
 */
InstalledSource {
}
