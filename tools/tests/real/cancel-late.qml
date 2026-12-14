/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real backends (a mageia:10 container), never run
 * by tools/check.sh: this script really installs or removes a package.
 *
 *   emporium --test tools/tests/real/cancel-late.qml --backends packagekit-backend
 *
 * It opens the page of KMines, presses its Install or Remove button
 * (whichever the page shows), and once the package manager is at work
 * (progress at 50 % or more: PackageKit's status is "install" or "remove")
 * it presses Cancel if Cancel is on. The log says what the button was, and
 * at the end whether the application is installed and whether the task was
 * reported as cancelled. Lines start with "cancel-late:".
 *
 * With EMPORIUM_TRUST_ALLOW_CANCEL=1 in the environment Cancel follows
 * PackageKit's allow-cancel alone, as in Discover (CancelOutcome.h): on the
 * dnf5 backend the button is then on and the script presses it.
 */
CancelTask {
    application: "appstream://org.kde.kmines"
    cancelAt: 50
}
