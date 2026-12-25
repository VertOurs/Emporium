/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

/*
 * The title of a section of a page: large and bold, with room above it, an
 * optional line of explanation and an optional "See More" button.
 */
ColumnLayout {
    id: root

    property alias title: heading.text
    property string subtitle
    // Shows the "See More" button when set
    property bool showMore: false

    signal moreClicked()

    spacing: Kirigami.Units.smallSpacing
    Layout.topMargin: Kirigami.Units.gridUnit

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Heading {
            id: heading
            Layout.fillWidth: true
            level: 1
            // Larger than a page title: the sections must stand out
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6
            type: Kirigami.Heading.Type.Primary
            wrapMode: Text.Wrap
        }

        QQC2.Button {
            visible: root.showMore
            flat: true
            text: i18nc("@action:button", "See More")
            // As in BrowsingPage.qml of Discover 6.6.7: the arrow points to the side it is on
            icon.name: Qt.application.layoutDirection === Qt.LeftToRight ? "go-next-symbolic" : "go-next-rtl-symbolic"
            LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.LeftToRight
            onClicked: root.moreClicked()
        }
    }

    QQC2.Label {
        Layout.fillWidth: true
        visible: root.subtitle.length > 0
        text: root.subtitle
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.Wrap
    }
}
