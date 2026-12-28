/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma Singleton

import QtQml

/*
 * The few values that several files of Emporium draw with (lot 22), so that
 * each is written once.
 */
QtObject {
    // The frame around what has the keyboard focus: the tabs of the header, the tiles of the
    // categories, the cards of Explore, the rows and the tiles of Installed (review of 7 Dec.
    // 2026, CODE-28: "2" was written in each of these five files). The colour is
    // Kirigami.Theme.focusColor.
    readonly property int focusFrameWidth: 2

    // A text that comes second (a summary, a version, an explanation under a title): the
    // colour of the text, at this opacity. Not Kirigami.Theme.disabledTextColor, which is for
    // what is off: in Breeze Light it is #707d8a, 4.21 to 1 on white and 3.69 on the window
    // background (#eff0f1), under the 4.5 to 1 that WCAG 2 asks of a text (V1 audit, UI-19).
    // At 0.75 the text colour of Breeze Light (#232629) gives 6.69 and 6.22 there, and 5.95 on
    // a row that is pressed; the one of Breeze Dark (#fcfcfc) gives 7.27 at least (computed:
    // docs/internal/STATE.md, lot 22, part C).
    readonly property real secondaryTextOpacity: 0.75
}
