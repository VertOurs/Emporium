/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "refresh-hangs" of tools/check-real.sh, which
 * prepares the starting state: the first start after more than an hour, so
 * Emporium lists the updates it knows, then forces a refresh; packagekitd is
 * stopped once it downloads. Nobody asked for that check: no error window.
 * The calls of the pages opened meanwhile wait for the refresh; they are made
 * at the limit, and get no answer.
 * The steps and the checks are those of SearchHangs.qml. Lines start with
 * "refresh-hangs:".
 */
SearchHangs {
    tag: "refresh-hangs:"
    silentSeconds: 27
}
