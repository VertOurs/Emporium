/*
 *   SPDX-FileCopyrightText: 2021 Carl Schwan <carlschwan@kde.org>
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

/*
 * A titled group of application cards, with an optional "See More" button.
 * It hides itself while its model is empty.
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
            text: i18nc("@action:button", "See More")
            icon.name: "go-next-view"
            onClicked: root.moreClicked()
        }
    }

    Kirigami.CardsLayout {
        id: cards

        Layout.fillWidth: true

        maximumColumns: root.maximumColumns
        rowSpacing: Kirigami.Units.largeSpacing
        columnSpacing: Kirigami.Units.largeSpacing
        maximumColumnWidth: Kirigami.Units.gridUnit * 6

        Repeater {
            id: repeater

            delegate: GridApplicationDelegate {
                count: repeater.count
                columns: cards.columns
            }
        }
    }
}
