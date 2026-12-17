/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

/*
 * A key sequence drawn as keys (lot 14, point 10): "Ctrl+Shift+," is three
 * key caps with a "+" between them. The text is a sequence as Qt writes it
 * (QKeySequence), the names separated by "+".
 */
Row {
    id: root

    // The sequence, e.g. "Ctrl+Alt+,"
    property string keys: ""
    // The names of the keys. A "+" that is itself the key ("Ctrl++") comes out of the split as
    // an empty name at the end.
    readonly property list<string> names: {
        const parts = keys.split("+");
        const result = [];
        for (let index = 0; index < parts.length; index++) {
            if (parts[index].length > 0) {
                result.push(parts[index]);
            } else if (index > 0 && index === parts.length - 1) {
                result.push("+");
            }
        }
        return result;
    }

    spacing: Kirigami.Units.smallSpacing

    Accessible.role: Accessible.StaticText
    Accessible.name: keys

    Repeater {
        model: root.names

        delegate: Row {
            id: one

            required property string modelData
            required property int index

            spacing: root.spacing

            QQC2.Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: one.index > 0
                text: "+"
                color: Kirigami.Theme.disabledTextColor
                Accessible.ignored: true
            }

            // The cap of a key: a light surface with a darker edge, thicker at the bottom
            Rectangle {
                objectName: "keyCap"

                readonly property string text: one.modelData

                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: Math.max(height, capText.implicitWidth + Kirigami.Units.largeSpacing * 2)
                implicitHeight: capText.implicitHeight + Kirigami.Units.smallSpacing * 2
                radius: Kirigami.Units.cornerRadius
                color: Kirigami.ColorUtils.tintWithAlpha(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.06)
                border.width: 1
                border.color: Kirigami.ColorUtils.tintWithAlpha(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.3)

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        leftMargin: parent.radius
                        rightMargin: parent.radius
                    }
                    height: 2
                    color: parent.border.color
                }

                QQC2.Label {
                    id: capText

                    anchors.centerIn: parent
                    text: one.modelData
                    font.weight: Font.DemiBold
                    Accessible.ignored: true
                }
            }
        }
    }
}
