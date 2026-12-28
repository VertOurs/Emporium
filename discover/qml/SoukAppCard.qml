/*
 *   SPDX-FileCopyrightText: 2012 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2021 Carl Schwan <carlschwan@kde.org>
 *   SPDX-FileCopyrightText: 2023 ivan tkachenko <me@ratijas.tk>
 *   SPDX-FileCopyrightText: 2026 VertOurs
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
 * One application in a row of the Explore page: icon, name and summary on a
 * plain surface without outline. It replaces GridApplicationDelegate.qml,
 * from which the keyboard navigation comes.
 */
T.AbstractButton {
    id: root

    required property Discover.AbstractResource application
    required property int index
    // Number of cards shown in the row and number of columns, for the arrow keys
    property int count: 1
    property int columns: 1

    activeFocusOnTab: true
    hoverEnabled: true

    // The row sets the width
    implicitWidth: 0
    // Room for the name and two lines of summary: all the cards have the same height
    implicitHeight: Math.max(Kirigami.Units.iconSizes.huge, Kirigami.Units.gridUnit * 3.5 + Kirigami.Units.smallSpacing) + topPadding + bottomPadding
    padding: Kirigami.Units.largeSpacing * 2

    Accessible.name: application.name
    Accessible.description: application.comment
    Accessible.role: Accessible.Link

    // The surface of views (white in Breeze) on the page background
    Kirigami.Theme.colorSet: Kirigami.Theme.View
    Kirigami.Theme.inherit: false

    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onPressed: event => {
        const forward = Qt.application.layoutDirection === Qt.LeftToRight ? Qt.Key_Right : Qt.Key_Left;
        const backward = Qt.application.layoutDirection === Qt.LeftToRight ? Qt.Key_Left : Qt.Key_Right;
        let steps = 0;
        if (event.key === forward && index % columns !== columns - 1 && index + 1 < count) {
            steps = 1;
        } else if (event.key === backward && index % columns > 0) {
            steps = -1;
        } else if (event.key === Qt.Key_Down && index + columns < count) {
            steps = columns;
        } else if (event.key === Qt.Key_Up && index >= columns) {
            steps = -columns;
        }
        if (steps === 0) {
            return;
        }
        let target = root;
        for (let i = 0; i < Math.abs(steps); i++) {
            target = target.nextItemInFocusChain(steps > 0);
        }
        target.forceActiveFocus(Qt.TabFocusReason);
        event.accepted = true;
    }

    onClicked: Navigation.openApplication(root.application)
    onActiveFocusChanged: {
        if (activeFocus) {
            // Scroll the enclosing page so that the card is on screen, as GridApplicationDelegate does
            applicationWindow().pageStack.currentItem?.ensureVisible?.(root);
        }
    }

    background: Rectangle {
        radius: Kirigami.Units.cornerRadius * 2
        color: Kirigami.ColorUtils.tintWithAlpha(Kirigami.Theme.backgroundColor, Kirigami.Theme.highlightColor, root.down ? 0.24 : (root.hovered ? 0.12 : 0))
        border.width: root.visualFocus ? SoukStyle.focusFrameWidth : 0
        border.color: Kirigami.Theme.focusColor

        Behavior on color {
            ColorAnimation {
                duration: Kirigami.Units.shortDuration
            }
        }
    }

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing * 1.5

        Kirigami.Icon {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Kirigami.Units.iconSizes.huge
            implicitHeight: Kirigami.Units.iconSizes.huge
            source: root.application.icon
            animated: false

            SoukIconPlate {
                application: root.application
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 0

            Kirigami.Heading {
                Layout.fillWidth: true
                level: 3
                type: Kirigami.Heading.Type.Primary
                // The name and the summary come from a catalogue, written by whoever publishes
                // there: shown as they are written, never read as rich text (SoukText.qml)
                text: root.application.name
                textFormat: Text.PlainText
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            QQC2.Label {
                Layout.fillWidth: true
                text: root.application.comment
                textFormat: Text.PlainText
                opacity: SoukStyle.secondaryTextOpacity
                elide: Text.ElideRight
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }
        }
    }
}
