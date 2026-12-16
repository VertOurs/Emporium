/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real backends (a mageia:10 container), never run
 * by tools/check.sh.
 *
 *   emporium --test tools/tests/real/cancel-password.qml --backends packagekit-backend
 *
 * To be run while polkit holds its answer to "package-install" for some
 * seconds, as it does while a password window is open (tools/check-real.sh,
 * scenario rpm-cancel-password, writes the rule for that). It opens the page
 * of KMines and presses Install; if Cancel stays on for 3 seconds in a row,
 * it presses it. Owner's acceptance test of 2026-12-15: Cancel pressed while
 * the password window was open left the window open, then packagekitd
 * aborted. Expected (checked by the script, code 1 otherwise): Cancel never
 * stays on that long, and once polkit answers the installation goes to its
 * end. Lines start with "cancel-password:".
 */
CancelTask {
    application: "appstream://org.kde.kmines"
    cancelWhenOnFor: 3000
    cancelAt: 50
    // Mageia 10: the dnf5 backend of PackageKit cannot stop once it works
    expectedCancelButton: "off"
    expectedCancelled: false
    tag: "cancel-password:"
}
