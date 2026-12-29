/*
 *   SPDX-FileCopyrightText: 2012 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2018-2021 Nate Graham <nate@kde.org>
 *   SPDX-FileCopyrightText: 2023 ivan tkachenko <me@ratijas.tk>
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

// Some of its lines come from discover/qml/ApplicationDelegate.qml of KDE
// Discover, tag v6.6.7, whose licence and copyright lines are the ones above.

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * One installed application in the Installed page: icon, name, a badge that
 * says whether it is an RPM package or a Flatpak, version and size, and a
 * Remove button with its text, large enough to be hit without aiming.
 *
 * It takes the place of ApplicationDelegate.qml in that list and keeps its
 * behaviour: a click or Return opens the page of the application, and the
 * button (InstallApplicationButton) shows the progress and Cancel while the
 * application is being removed.
 */
T.ItemDelegate {
    id: root

    required property int index
    required property Discover.AbstractResource application

    function trigger(): void {
        ListView.view.currentIndex = index;
        Navigation.openApplication(application);
    }

    // Lot 14: the row takes the width of its list; what it draws, the surface and the contents,
    // is at most this wide, in the middle (the insets and paddings of the row, as for the rows
    // of a search, lot 13)
    property real maximumContentWidth: Infinity
    readonly property real sideSpace: Math.max(0, Math.round((width - maximumContentWidth) / 2))

    width: ListView.view ? ListView.view.width - ListView.view.leftMargin - ListView.view.rightMargin : implicitWidth
    implicitHeight: implicitContentHeight + topPadding + bottomPadding
    padding: Kirigami.Units.largeSpacing * 1.5
    leftInset: sideSpace
    rightInset: sideSpace
    leftPadding: Kirigami.Units.largeSpacing * 2 + sideSpace
    rightPadding: Kirigami.Units.largeSpacing * 2 + sideSpace
    hoverEnabled: true
    highlighted: ListView.isCurrentItem

    Accessible.name: application.name
    Accessible.role: Accessible.ListItem

    // The surface of views (white in Breeze) on the page background
    Kirigami.Theme.colorSet: Kirigami.Theme.View
    Kirigami.Theme.inherit: false

    Keys.onReturnPressed: trigger()
    Keys.onEnterPressed: trigger()
    onClicked: trigger()

    background: Rectangle {
        radius: Kirigami.Units.cornerRadius * 2
        color: Kirigami.ColorUtils.tintWithAlpha(Kirigami.Theme.backgroundColor, Kirigami.Theme.highlightColor,
                                                 root.down ? 0.24 : (root.hovered || root.highlighted ? 0.12 : 0))
        border.width: root.visualFocus ? SoukStyle.focusFrameWidth : 0
        border.color: Kirigami.Theme.focusColor
    }

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing * 1.5

        Kirigami.Icon {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Kirigami.Units.iconSizes.large
            implicitHeight: Kirigami.Units.iconSizes.large
            source: root.application.icon
            animated: false

            SoukIconPlate {
                application: root.application
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(Kirigami.Units.smallSpacing / 2)

            RowLayout {
                id: nameRow

                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing

                Kirigami.Heading {
                    // As wide as its text, so that the badge follows the name; cut only when
                    // the two do not fit (the empty item after the badge takes what is left).
                    // Lot 16 (V1 audit, V1-UI-12): the width of the name no longer depends on
                    // the width of its own row: a long name kept its full width and pushed the
                    // Remove button out of the row and of a narrow window. Rounded up: a layout
                    // gives whole pixels, and a text one fraction of a pixel short is cut.
                    Layout.fillWidth: true
                    Layout.maximumWidth: Math.ceil(implicitWidth)
                    level: 3
                    type: Kirigami.Heading.Type.Primary
                    // From a catalogue: shown as it is written (SoukText.qml)
                    text: root.application.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                SoukSourceBadge {
                    id: badge
                    application: root.application
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                }
            }

            QQC2.Label {
                Layout.fillWidth: true
                // Version, then size, e.g. "25.08.3 · 12.4 MiB"
                text: [root.application.installedVersion, root.application.sizeDescription].filter(part => part.length > 0).join(" · ")
                textFormat: Text.PlainText
                visible: text.length > 0
                opacity: SoukStyle.secondaryTextOpacity
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        InstallApplicationButton {
            Layout.alignment: Qt.AlignVCenter
            Layout.minimumWidth: Kirigami.Units.gridUnit * 7
            Layout.preferredHeight: Kirigami.Units.gridUnit * 2.2

            application: root.application
            // Lot 16 (V1 audit, V1-UI-01): only the button of the current row is a Tab stop.
            // When every button was one, Tab left the row the arrows had chosen for the first
            // button of the focus chain, the one of another row, and Space removed that other
            // application. Discover has no Tab stop here at all (buttonActiveFocusOnTab is
            // false by default).
            buttonActiveFocusOnTab: root.ListView.isCurrentItem
            // And Shift+Tab goes back from the button to its row, where the arrows work
            buttonBacktabTarget: root
        }
    }
}
