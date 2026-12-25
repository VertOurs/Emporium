/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "group-catalog" of tools/check-real.sh, which
 * prepares the starting state (that of group-slow), adds a catalogue of
 * applications during the forced refresh, and keeps packagekitd silent for
 * 38 s just after the refresh, while the first repository of the group is
 * turned off (lot 20: the run of the acceptance test in the VM of 25 Dec.
 * 2026, scenario group-nonfree):
 * the switch of the non-free repositories on, then off during the refresh.
 * The applications of the selection of Explore are looked up again, since the
 * catalogue changed: no error window, and the selection has its cards.
 * The steps and the checks are those of RefreshPages.qml. Lines start
 * with "group-catalog:".
 */
RefreshPages {
    tag: "group-catalog:"
    groupSwitch: true
    steps: ["sources"]
    offDuringRefreshMs: 5000
    exploreAtEnd: true
}
