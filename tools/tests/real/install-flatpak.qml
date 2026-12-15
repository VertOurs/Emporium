/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real Flatpak backend and Flathub, never run by
 * tools/check.sh: this script really installs or removes an application.
 *
 *   emporium --test tools/tests/real/install-flatpak.qml --backends flatpak-backend
 *
 * It opens the page of KColorChooser from Flathub and presses Install (or
 * Remove when it is installed), then lets the task end. With Flathub added
 * "for me only", compare "flatpak list --user --app" and the log of polkitd
 * before and after: the application is in the user's installation and
 * polkit was asked nothing. The script checks that the page names the source
 * "Flathub (user)" and that the task ends as done (code 1 otherwise);
 * tools/check-real.sh checks the list of Flatpak and the log of polkitd.
 * Lines start with "install-flatpak:".
 */
CancelTask {
    application: "appstream://org.kde.kcolorchooser"
    cancel: false
    tag: "install-flatpak:"
    expectedCancelled: false
    expectedOrigin: "Flathub (user)"
}
