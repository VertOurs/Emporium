/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real backends, never run by tools/check.sh:
 * this script really adds the remote Flathub.
 *
 *   emporium --test tools/tests/real/firefox-after-flathub.qml --backends packagekit-backend,flatpak-backend
 *
 * Lot 14, point 6. The limit lot 13 left (point 3): Firefox, an RPM of
 * Mageia without AppStream metadata, was one entry only once Emporium had
 * been started again after Flathub was added; right after the switch of
 * Flathub was turned on, the search still listed "Firefox" from Flathub,
 * not installed.
 *
 * With firefox installed as an RPM and no Flathub. The script turns the
 * switch of Flathub on (for me only), waits for it, then does what
 * installed-firefox.qml does, in the same run of the program. Expected:
 * InstalledSource.qml, as for KColorChooser. Lines start with
 * "firefox-after-flathub:".
 */
InstalledSource {
    words: "firefox"
    application: "appstream://org.mozilla.firefox"
    name: "Firefox"
    tag: "firefox-after-flathub:"
    addFlathubFirst: true
}
