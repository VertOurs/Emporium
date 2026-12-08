/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

/*
 * One fact about an application (size, license…): an icon, the value in
 * large type and a caption. It is clickable when it has details to show.
 */
BasicAbstractCard {
    id: root

    // What the value is about, e.g. "Size"
    property string label
    property string value
    property color valueColor: Kirigami.Theme.textColor
    property string iconName
    // Whether clicking the tile shows more information
    property bool hasDetails: false

    showClickFeedback: hasDetails
    hoverEnabled: hasDetails
    activeFocusOnTab: hasDetails
    highlighted: hasDetails && activeFocus

    // Let the parent grid give every tile the same width
    implicitWidth: 0
    Layout.fillWidth: true
    Layout.fillHeight: true

    Accessible.name: i18ndc("emporium", "@info accessible name of a tile, %1 is a caption such as 'Size', %2 the value", "%1: %2", label, value)
    Accessible.role: hasDetails ? Accessible.Button : Accessible.StaticText

    // Emitted by a click or by Return, Enter or Space, only when the tile
    // has details: a tile without details does nothing
    signal activated()

    onClicked: if (hasDetails) { activated(); }
    Keys.onReturnPressed: if (hasDetails) { activated(); }
    Keys.onEnterPressed: if (hasDetails) { activated(); }
    Keys.onSpacePressed: event => {
        if (hasDetails && !event.isAutoRepeat) {
            activated();
        }
    }

    content: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Kirigami.Units.iconSizes.smallMedium
            implicitHeight: Kirigami.Units.iconSizes.smallMedium
            visible: root.iconName.length > 0
            source: root.iconName
            animated: false
        }

        Kirigami.Heading {
            Layout.fillWidth: true
            level: 3
            text: root.value
            color: root.valueColor
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.smallSpacing

            QQC2.Label {
                Layout.maximumWidth: root.availableWidth - (detailsIcon.visible ? detailsIcon.width + parent.spacing : 0)
                text: root.label
                opacity: 0.7
                elide: Text.ElideRight
            }

            Kirigami.Icon {
                id: detailsIcon
                implicitWidth: Kirigami.Units.iconSizes.sizeForLabels
                implicitHeight: Kirigami.Units.iconSizes.sizeForLabels
                visible: root.hasDetails
                source: "help-contextual"
                animated: false
            }
        }
    }
}
