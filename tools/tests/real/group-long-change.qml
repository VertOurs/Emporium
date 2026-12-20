/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "group-long-change" of tools/check-real.sh,
 * which prepares the starting state (group switch lot, criteria 1 and 2):
 * the switch of the non-free repositories, on and off, while turning one of
 * the four repositories on lasts 150 s (its lists served slowly), longer
 * than the two minutes after which the page gave up the group. Each click
 * must go to its end: the count from "1 of 4" to "4 of 4", the switch moving
 * once, no message. The Sources page first, at once.
 * The steps and the checks are those of RefreshPages.qml. Lines start
 * with "group-long-change:".
 */
RefreshPages {
    tag: "group-long-change:"
    groupSwitch: true
    steps: ["sources"]
}
