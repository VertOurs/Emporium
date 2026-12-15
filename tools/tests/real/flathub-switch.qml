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
 * every change of the line and of the remotes. Starting without Flathub: on
 * (the page asks where to install, the script answers "For me only"; the
 * line is busy while the list of the applications is downloaded), off (the
 * remote is removed), on again. Expected, and checked by the script (code 1
 * otherwise): the switch is off at the start; each click moves it once, at
 * the end of the work; the sign of work shows when turning on; the page
 * asks where to install each time; at the end a new query finds
 * applications of Flathub. tools/check-real.sh compares with "flatpak
 * remotes --user" and counts what polkit was asked (nothing).
 * flathub-switch-system.qml answers "For the whole computer". Lines start
 * with "flathub-switch:".
 */
SwitchWatch {
    line: "flathub"
    clicks: 3
    pause: 6000
    tag: "flathub-switch:"
    expectedStart: "off"
    busyWhenTurningOff: false
    expectedQuestion: true
    expectedApplicationsFrom: "flathub"
}
