/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real backends, never run by tools/check.sh. It
 * changes nothing on the system.
 *
 *   emporium --test tools/tests/real/installed-firefox.qml --backends packagekit-backend,flatpak-backend
 *
 * With firefox installed as an RPM and Flathub added. The RPM of Mageia 10
 * has no AppStream metadata (rpm -q --provides firefox:
 * "application(firefox.desktop)", no metainfo); Flathub has the component
 * org.mozilla.firefox. Owner's acceptance test of 2026-12-15: two pages,
 * "Firefox" from Flathub and "firefox" from Mageia, and nothing in the
 * search said that it was installed. Expected: InstalledSource.qml, as for
 * KColorChooser. Lines start with "installed-firefox:".
 */
InstalledSource {
    words: "firefox"
    application: "appstream://org.mozilla.firefox"
    name: "Firefox"
    tag: "installed-firefox:"
}
