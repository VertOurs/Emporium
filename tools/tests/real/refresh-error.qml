/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "refresh-error" of tools/check-real.sh, which
 * prepares the starting state:
 * a repository that cannot be reached at the first start after more
 * than an hour: the forced refresh fails, and its error must be shown
 * (criterion 3).
 * The steps and the checks are those of RefreshPages.qml. Lines start
 * with "refresh-error:".
 */
RefreshPages {
    tag: "refresh-error:"
    expectRefreshError: true
}
