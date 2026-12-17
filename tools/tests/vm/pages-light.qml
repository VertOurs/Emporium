/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

/*
 * Gesture 5 of "Point 8 of the quality lot" (docs/internal/STATE.md), in
 * Breeze (BreezeLight): the host applies the colour scheme to the session
 * (plasma-apply-colorscheme) before the start. See VmPages.qml.
 *
 *   tools/vm-acceptance.sh pages-light       in the VM
 *   tools/check-real.sh vm-pages-light       on the bench
 */
VmPages {
    theme: "light"
}
