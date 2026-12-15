/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real Flatpak backend and Flathub, never run by
 * tools/check.sh: this script starts a real installation.
 *
 *   emporium --test tools/tests/real/cancel-flatpak.qml --backends flatpak-backend
 *
 * It opens the page of KColorChooser from Flathub, presses Install and
 * presses Cancel when the download is at 5 % or more. Expected: Cancel is
 * on, "END: installed: false", and no QML error in
 * the log (owner's report of 2026-12-12: "Cannot read property 'isInstalled'
 * of undefined" after such a cancel). The script checks the first two (code 1
 * otherwise), tools/check-real.sh the log. Lines start with "cancel-flatpak:".
 */
CancelTask {
    application: "appstream://org.kde.kcolorchooser"
    cancelAt: 5
    tag: "cancel-flatpak:"
    // Flatpak really stops a download
    expectedCancelButton: "on"
    expectedCancelled: true
    expectedCancelReport: false
}
