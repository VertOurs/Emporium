/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real backends (a mageia:10 container), never run
 * by tools/check.sh: this script really installs or removes a package.
 *
 *   EMPORIUM_TRUST_ALLOW_CANCEL=1 emporium --test tools/tests/real/cancel-late-trusting.qml --backends packagekit-backend
 *
 * cancel-late.qml with the variable that makes Cancel follow PackageKit's
 * allow-cancel alone, as in Discover (CancelOutcome.h): the owner's case of
 * 2026-12-12. On the dnf5 backend the button is then on at 50 %, the script
 * presses it, rpm does the work anyway and PackageKit answers "cancelled".
 * Expected (checked by the script, code 1 otherwise): Cancel is on, the task
 * ends as done and is not reported as cancelled. Lines start with
 * "cancel-late:".
 */
CancelTask {
    application: "appstream://org.kde.kmines"
    cancelAt: 50
    expectedCancelButton: "on"
    expectedCancelled: false
}
