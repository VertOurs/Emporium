/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real backends (a mageia:10 container), never run
 * by tools/check.sh.
 *
 *   emporium --test tools/tests/real/cancel-early.qml --backends packagekit-backend
 *
 * It opens the page of KMines, presses Install or Remove and presses Cancel
 * as soon as the button is on: during the first moments of a task (the
 * simulation, before the package manager works) Cancel must still work.
 * Expected (checked by the script, code 1 otherwise): the task is reported
 * as cancelled and nothing changed. Lines start with "cancel-early:".
 */
CancelTask {
    application: "appstream://org.kde.kmines"
    cancelAtOnce: true
    tag: "cancel-early:"
    expectedCancelled: true
}
