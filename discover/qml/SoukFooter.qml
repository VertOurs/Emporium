/*
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * Window footer: progress of the running tasks (it was at the bottom of the
 * sidebar in Discover) and, when the window is narrow, the top-level tabs.
 */
ColumnLayout {
    id: root

    // Top-level pages shown as tabs
    property list<T.Action> tabActions
    // Whether the tabs are shown here (true) or in the window header (false)
    property bool showTabs: false

    readonly property int transactions: Discover.TransactionModel.count
    readonly property bool currentPageShowsTransactionProgressInline:
           applicationWindow().pageStack.currentItem instanceof SoukApplicationPage
        || applicationWindow().pageStack.currentItem instanceof ApplicationsListPage
        || applicationWindow().pageStack.currentItem instanceof UpdatesPage

    spacing: 0

    Kirigami.Separator {
        Layout.fillWidth: true
        visible: progressView.visible
    }

    ProgressView {
        id: progressView

        Layout.fillWidth: true
        visible: root.transactions > 1 || (root.transactions === 1 && !root.currentPageShowsTransactionProgressInline)
    }

    Kirigami.NavigationTabBar {
        Layout.fillWidth: true

        visible: root.showTabs
        actions: root.tabActions
        position: QQC2.ToolBar.Footer

        Component.onCompleted: {
            // Exclusivity is already handled by the actions. This prevents BUG:448460
            tabGroup.exclusive = false
        }
    }
}
