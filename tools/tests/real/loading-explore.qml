/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh. It changes nothing on the system.
 *
 *   emporium --test tools/tests/real/loading-explore.qml --backends packagekit-backend
 *
 * Lot 16, point 6 (V1 audit, V1-UI-04). Until the first application of the
 * selection was found, the Explore page showed the categories and an empty
 * space: nothing said it was loading (two to three minutes at a first start
 * in the owner's VM). tools/check-real.sh starts it while packagekitd is
 * busy with a refresh another program asked for, which lasts 30 s: a sign of
 * loading turns in the place of the selection until its first card comes,
 * with the word of Discover for it ("Loading…"), and leaves then. Lines
 * start with "loading-explore:".
 *
 * loading-sources.qml is the same for the Sources page, where the cards of
 * the repositories of the distribution come once PackageKit has listed
 * them.
 */
LoadingSign {
    tag: "loading-explore:"
}
