/*
 *   SPDX-FileCopyrightText: 2017 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

// Derived from discover/qml/SearchPage.qml of KDE Discover, tag v6.6.7, whose
// licence and copyright line are the ones above.

import org.kde.kirigami as Kirigami

/*
 * The page of "emporium --mode search" (lot 22; review of 7 Dec. 2026,
 * RUN-10): a list of applications that waits for a search.
 *
 * SearchPage.qml of Discover puts a search field of its own in the title of
 * the page when the window is narrow, because the search field of Discover is
 * in a sidebar that a narrow window hides. Emporium always has its search
 * field in the header of the window: at 480 pixels the page showed two.
 *
 * Kept: the list that waits for a search (searchPage), its place right under
 * the header, the tool bar. Dropped: the field in the title and the focus it
 * took; the field of the header takes the focus when the page opens
 * (SoukWindow.qml) and searches in this page (SoukHeader.qml).
 */
ApplicationsListPage {
    searchPage: true

    topPadding: 0

    globalToolBarStyle: Kirigami.ApplicationHeaderStyle.ToolBar
}
