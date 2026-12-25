/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "updates-at-start" of tools/check-real.sh,
 * which prepares the starting state:
 * the first start after more than an hour, as updates-during-refresh, and the
 * Updates page opened at once, 1 s after the start of the script: the
 * installed applications are still being read, then come the updates that
 * the lists on the disk know, then the refresh, which lasts 40 s.
 * The checks are those of UpdatesOpening.qml. Lines start with
 * "updates-at-start:".
 */
UpdatesOpening {
    tag: "updates-at-start:"
}
