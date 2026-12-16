/*
 *   SPDX-FileCopyrightText: 2015 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

// The progress view and the tab bar come from DiscoverDrawer.qml (Discover
// v6.5.6), hence its licence.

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

    // How many tasks run. A property that can be set: tools/screenshots.qml shows the line of the
    // tasks without a task
    property int transactions: Discover.TransactionModel.count
    readonly property bool currentPageShowsTransactionProgressInline:
           // only while its header, where the progress is, is on screen
           (applicationWindow().pageStack.currentItem instanceof SoukApplicationPage && applicationWindow().pageStack.currentItem.showsProgressInline)
        || applicationWindow().pageStack.currentItem instanceof ApplicationsListPage
        // Not the Updates page: its rows may show no progress with the dnf5
        // backend of PackageKit, and then only its Cancel button said that
        // something ran (owner's report, 2026-12-08). The footer shows the
        // overall progress there.

    spacing: 0

    Kirigami.Separator {
        Layout.fillWidth: true
        visible: progressView.visible
    }

    ProgressView {
        id: progressView

        objectName: "tasksProgress"
        Layout.fillWidth: true
        tasks: root.transactions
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
