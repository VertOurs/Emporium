/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh. It changes nothing on the system.
 *
 *   emporium --test tools/tests/real/loading-sources.qml --backends packagekit-backend
 *
 * The Sources page, see loading-explore.qml: a sign of loading turns under
 * the cards that are there until the first group of repositories of the
 * distribution is listed. Lines start with "loading-sources:".
 */
LoadingSign {
    tag: "loading-sources:"
    sources: true
}
