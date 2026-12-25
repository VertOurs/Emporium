/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "updates-during-refresh" of
 * tools/check-real.sh, which prepares the starting state:
 * the first start after more than an hour. Emporium forces a refresh of the
 * lists, which a repository served slowly makes last 40 s, and the Updates
 * page is opened once updates have been searched for 8 s without a stop
 * (at the start the lists on the disk are read first, 2 to 3 s). It is left
 * for Explore, then opened again, during the refresh.
 * The checks are those of UpdatesOpening.qml. Lines start with
 * "updates-during-refresh:".
 */
UpdatesOpening {
    tag: "updates-during-refresh:"
    clickAfterFetchingMs: 8000
    visitExplore: true
}
