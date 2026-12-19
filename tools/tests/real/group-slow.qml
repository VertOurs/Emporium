/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "group-slow" of tools/check-real.sh, which
 * prepares the starting state:
 * the switch of the non-free repositories, on and off, while each of
 * the four repositories is served slowly (criterion 6). Once they are
 * on, the page refreshes the lists, as F5 does, and that refresh is forced
 * (the last one was 10 minutes ago): the second click comes while it
 * downloads, 5 s after it started (criteria 1 and 5). The Sources page
 * first, at once.
 * The steps and the checks are those of RefreshPages.qml. Lines start
 * with "group-slow:".
 */
RefreshPages {
    tag: "group-slow:"
    groupSwitch: true
    steps: ["sources"]
    offDuringRefreshMs: 5000
}
