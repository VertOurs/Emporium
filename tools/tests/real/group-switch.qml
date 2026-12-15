/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: this script really turns repositories on and off.
 *
 *   emporium --test tools/tests/real/group-switch.qml --backends packagekit-backend
 *
 * On the Sources page it clicks "Non-free software and codecs" twice (on,
 * then off on a new Mageia 10) and prints every change of the line: the
 * switch, the sign of work and its count, and the repositories that are on.
 * Expected: the sign shows at the click, the switch moves once, when the
 * four repositories have changed. Lines start with "group-switch:".
 */
SwitchWatch {
    line: "group-nonfree"
    clicks: 2
    tag: "group-switch:"
}
