/*
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * A titled group of application cards on the Explore page. The cards take the
 * whole width, in as many columns as fit (at most maximumColumns), the same
 * number for every group of the page so that the columns line up. Only full
 * rows are shown, except when there is less than one row of applications.
 */
ColumnLayout {
    id: root

    property alias title: heading.text
    // A model with an "application" role
    property alias model: repeater.model
    readonly property alias count: repeater.count
    property int maximumColumns: 4
    // Shows the "See More" button when set
    property bool showMore: false

    readonly property real minimumCellWidth: Kirigami.Units.gridUnit * 14
    readonly property int columns: Math.max(1, Math.min(maximumColumns, Math.floor((grid.width + grid.spacing) / (minimumCellWidth + grid.spacing))))
    readonly property real cellWidth: Math.floor((grid.width - (columns - 1) * grid.spacing) / columns)
    readonly property int shownCount: count > columns ? count - count % columns : count

    signal moreClicked()

    visible: count > 0
    spacing: Kirigami.Units.largeSpacing

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Heading {
            id: heading
            Layout.fillWidth: true
            level: 2
            wrapMode: Text.Wrap
        }

        QQC2.Button {
            visible: root.showMore
            flat: true
            text: i18nc("@action:button", "See More")
            icon.name: "go-next-view"
            onClicked: root.moreClicked()
        }
    }

    Grid {
        id: grid

        Layout.fillWidth: true

        columns: root.columns
        spacing: Kirigami.Units.largeSpacing

        Repeater {
            id: repeater

            delegate: SoukAppCard {
                visible: index < root.shownCount
                width: root.cellWidth
                count: root.shownCount
                columns: root.columns
            }
        }
    }
}
