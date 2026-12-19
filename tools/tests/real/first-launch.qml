/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "first-launch" of tools/check-real.sh, which
 * prepares the starting state:
 * the first start after more than an hour: Emporium forces a refresh
 * of the lists, which a repository served slowly makes last (criteria 1
 * and 2 of the first-launch refresh lot).
 * The steps and the checks are those of RefreshPages.qml. Lines start
 * with "first-launch:".
 */
RefreshPages {
    tag: "first-launch:"
}
