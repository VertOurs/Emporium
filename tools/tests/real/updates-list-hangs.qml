/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "updates-list-hangs" of tools/check-real.sh,
 * which prepares the starting state: no refresh is due at the start; a check
 * is asked for, whose refresh downloads nothing, and packagekitd is stopped
 * once it has accepted the list of the updates that follows (GetUpdates). The
 * user asked for that check: one error window, not more. Another check is asked
 * for while packagekitd is still silent.
 * The steps and the checks are those of SearchHangs.qml. Lines start with
 * "updates-list-hangs:".
 */
SearchHangs {
    tag: "updates-list-hangs:"
    askFirst: true
    askWhileSilent: true
}
