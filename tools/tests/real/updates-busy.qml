/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "updates-busy" of tools/check-real.sh, which
 * prepares the starting state:
 * packagekitd already busy when Emporium starts, with a forced refresh that
 * another program asked for (pkgcli) and that a repository served slowly
 * makes last 40 s, and the Updates page opened 1 s after the start of the
 * script. Emporium has no refresh of its own to make: it waits, with no list
 * of updates, until packagekitd answers.
 * The checks are those of UpdatesOpening.qml. Lines start with
 * "updates-busy:".
 */
UpdatesOpening {
    tag: "updates-busy:"
    // Most of the 40 s: a page that says "Up to date" while the calls of Emporium still wait
    // for packagekitd ends the search too early
    searchSeconds: 25
}
