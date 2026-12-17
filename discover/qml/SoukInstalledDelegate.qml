/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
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
        border.width: root.visualFocus ? 2 : 0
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
                    // As wide as its text, so that the badge follows the name;
                    // cut only when the two do not fit
                    Layout.preferredWidth: Math.min(implicitWidth, nameRow.width - badge.width - nameRow.spacing)
                    level: 3
                    type: Kirigami.Heading.Type.Primary
                    text: root.application.name
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                SoukSourceBadge {
                    id: badge
                    application: root.application
                }

                Item {
                    Layout.fillWidth: true
                }
            }

            QQC2.Label {
                Layout.fillWidth: true
                // Version, then size, e.g. "25.08.3 · 12.4 MiB"
                text: [root.application.installedVersion, root.application.sizeDescription].filter(part => part.length > 0).join(" · ")
                visible: text.length > 0
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        InstallApplicationButton {
            Layout.alignment: Qt.AlignVCenter
            Layout.minimumWidth: Kirigami.Units.gridUnit * 7
            Layout.preferredHeight: Kirigami.Units.gridUnit * 2.2

            application: root.application
            buttonActiveFocusOnTab: true
        }
    }
}
