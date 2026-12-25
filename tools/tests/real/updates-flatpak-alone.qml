/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real Flatpak backend, never run by
 * tools/check.sh: the scenario "updates-flatpak-alone" of
 * tools/check-real.sh, which prepares the starting state: no Flatpak remote.
 *
 *   emporium --test tools/tests/real/updates-flatpak-alone.qml --backends flatpak-backend
 *
 * The Updates page opened 1 s after the start of the script: there is nothing
 * to search for, and the page says "Up to date" instead of searching for
 * ever (the progress of the Flatpak backend stays at 0 without a remote).
 * The checks are those of UpdatesOpening.qml. Lines start with
 * "updates-flatpak-alone:".
 */
UpdatesOpening {
    tag: "updates-flatpak-alone:"
    searchExpected: false
}
