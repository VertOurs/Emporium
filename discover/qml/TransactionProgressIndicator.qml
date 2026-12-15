/*
 *   SPDX-FileCopyrightText: 2012 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2023 ivan tkachenko <me@ratijas.tk>
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin (changes for Emporium, see CHANGELOG.md)
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

QQC2.Control {
    id: root

    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false

    property alias text: theLabel.text
    property real progress: 1.0
    property bool selected: false
    // Emporium: a task is running. The frame shows even at 0 %, a segment
    // slides while nothing is known and a light sweeps over the bar once it
    // moves, so that a task that waits or a bar that stays still are not
    // taken for a crash (owner's report, 2026-12-08). Off by default: the rows
    // of the Updates page that are not being installed stay still.
    property bool busy: false

    readonly property bool inProgress: progress > 0 || busy
    readonly property bool animate: busy && visible && Kirigami.Units.longDuration > 0

    padding: Kirigami.Units.smallSpacing * 1.5

    background: Item {
        visible: root.inProgress
        Rectangle {
            color: Qt.alpha(Kirigami.Theme.textColor, 0.1)
            border.color: root.selected ? Qt.alpha(Kirigami.Theme.highlightedTextColor, 0.2) : Qt.alpha(Kirigami.Theme.textColor, 0.2)
            border.width: 1
            anchors.fill: parent
            radius: root.padding
        }

        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                bottom: parent.bottom
            }
            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.3)
            border.color: Kirigami.Theme.highlightColor
            border.width: 1
            radius: root.padding
            width: Math.round(parent.width * Math.max(0, Math.min(1, root.progress)))
            visible: width >= radius * 2
        }

        // Emporium: sign of life, see "busy"
        Item {
            id: lifeSign
            anchors.fill: parent
            clip: true
            visible: root.animate
            readonly property bool unknown: root.progress <= 0

            Rectangle {
                id: segment
                height: parent.height
                width: lifeSign.unknown ? parent.width / 4 : parent.width / 6
                radius: root.padding
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.alpha(Kirigami.Theme.highlightColor, lifeSign.unknown ? 0.45 : 0.3) }
                    GradientStop { position: 1; color: "transparent" }
                }

                // While the bar moves, the light only crosses its filled part
                readonly property real travel: lifeSign.unknown ? lifeSign.width : Math.max(width, lifeSign.width * Math.min(1, root.progress))

                NumberAnimation on x {
                    running: root.animate
                    loops: Animation.Infinite
                    from: -segment.width
                    to: segment.travel
                    duration: Kirigami.Units.humanMoment
                    easing.type: Easing.InOutQuad
                }
            }
        }
    }

    contentItem: QQC2.Label {
        id: theLabel
        horizontalAlignment: Text.AlignHCenter
        color: root.selected ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
    }
}
