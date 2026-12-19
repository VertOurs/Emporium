/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "busy-at-start" of tools/check-real.sh, which
 * prepares the starting state:
 * packagekitd already busy, when Emporium starts, with a forced refresh
 * that another program started (pkgcli) and that a repository served
 * slowly makes last (criterion 7); then the switch of the non-free
 * repositories, on and off (criterion 6).
 * The steps and the checks are those of RefreshPages.qml. Lines start
 * with "busy-at-start:".
 */
RefreshPages {
    tag: "busy-at-start:"
    groupSwitch: true
}
