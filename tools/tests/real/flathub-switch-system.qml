/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real Flatpak backend, never run by
 * tools/check.sh: this script really adds and removes the remote Flathub,
 * for the whole computer.
 *
 *   emporium --test tools/tests/real/flathub-switch-system.qml --backends flatpak-backend
 *
 * flathub-switch.qml with the other answer: starting without Flathub, the
 * first click turns it on and the script answers "For the whole computer",
 * the second click turns it off. Expected, and checked by the script (code 1
 * otherwise): the page asks where to install, the switch moves once per
 * click. tools/check-real.sh checks that the remote was in the system's
 * installation in between (the script waits 20 seconds there) and that
 * polkit was asked for an authorisation, which is a password on a real
 * session. Lines start with "flathub-switch-system:".
 */
SwitchWatch {
    line: "flathub"
    clicks: 2
    pause: 20000
    tag: "flathub-switch-system:"
    forAllUsers: true
    expectedStart: "off"
    busyWhenTurningOff: false
    expectedQuestion: true
}
