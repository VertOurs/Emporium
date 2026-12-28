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
 * ever. Lot 22, part E: the progress of the search is 100 at the end. It
 * stayed at 0: the Flatpak backend without a remote never says that its
 * progress changed, and nothing read it when the backend was added.
 * The checks are those of UpdatesOpening.qml. Lines start with
 * "updates-flatpak-alone:".
 */
UpdatesOpening {
    tag: "updates-flatpak-alone:"
    searchExpected: false
    progressAtEnd: 100
}
