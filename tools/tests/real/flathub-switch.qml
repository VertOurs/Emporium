/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real Flatpak backend, never run by
 * tools/check.sh: this script really removes and adds the remote Flathub.
 *
 *   emporium --test tools/tests/real/flathub-switch.qml --backends flatpak-backend
 *
 * On the Sources page it clicks the switch of Flathub three times and prints
 * every change of the line and of the remotes. Starting with Flathub added:
 * off (the remote is removed), on (it is added again: the line is busy
 * while the list of its applications is downloaded), off. When the page
 * asks where to install, the script answers "For me only" (set forAllUsers
 * below to answer the other way). Compare with "flatpak remotes" and
 * "flatpak remotes --user" in a terminal. Lines start with "flathub-switch:".
 */
SwitchWatch {
    line: "flathub"
    clicks: 3
    pause: 6000
    tag: "flathub-switch:"
}
