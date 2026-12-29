/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * One installed application as a tile of the Installed page (lot 14, owner's
 * request of 2026-12-10: a choice between a list and tiles). The surface and
 * the highlight are those of the cards of Explore (SoukAppCard.qml); the
 * content is the one of a row of the list (SoukInstalledDelegate.qml): icon,
 * name, the badge that says "RPM" or "Flatpak", version and size, and the
 * Remove button with its text, which shows the progress and Cancel while the
 * application is being removed.
 *
 * A click or Return opens the page of the application. The arrow keys ask
 * the page for the tile next to this one (moveRequested): the tiles are in
 * the rows of a list, and only the page knows the rows.
 */
T.AbstractButton {
    id: root

    // Null for an instant when the list changes under the tile
    required property Discover.AbstractResource application
    // Where the tile is in the grid
    property int gridRow: 0
    property int gridColumn: 0

    // An arrow key: one row down or up, one column forward or backward
    signal moveRequested(rows: int, columns: int)

    function trigger(): void {
        if (application) {
            Navigation.openApplication(application);
        }
    }

    objectName: "installedTile"
    visible: application !== null
    activeFocusOnTab: true
    hoverEnabled: true

    implicitHeight: implicitContentHeight + topPadding + bottomPadding
    padding: Kirigami.Units.largeSpacing * 1.5

    Accessible.name: application?.name ?? ""
    Accessible.role: Accessible.Link

    // The surface of views (white in Breeze) on the page background
    Kirigami.Theme.colorSet: Kirigami.Theme.View
    Kirigami.Theme.inherit: false

    Keys.onReturnPressed: trigger()
    Keys.onEnterPressed: trigger()
    Keys.onPressed: event => {
        const forward = Qt.application.layoutDirection === Qt.LeftToRight ? Qt.Key_Right : Qt.Key_Left;
        const backward = Qt.application.layoutDirection === Qt.LeftToRight ? Qt.Key_Left : Qt.Key_Right;
        if (event.key === forward) {
            moveRequested(0, 1);
        } else if (event.key === backward) {
            moveRequested(0, -1);
        } else if (event.key === Qt.Key_Down) {
            moveRequested(1, 0);
        } else if (event.key === Qt.Key_Up) {
            moveRequested(-1, 0);
        } else {
            return;
        }
        event.accepted = true;
    }
    onClicked: trigger()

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

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing * 1.5

            Kirigami.Icon {
                Layout.alignment: Qt.AlignTop
                implicitWidth: Kirigami.Units.iconSizes.large
                implicitHeight: Kirigami.Units.iconSizes.large
                source: root.application?.icon ?? ""
                animated: false

                SoukIconPlate {
                    application: root.application
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(Kirigami.Units.smallSpacing / 2)

                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 3
                    type: Kirigami.Heading.Type.Primary
                    // From a catalogue: shown as it is written (SoukText.qml)
                    text: root.application?.name ?? ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                SoukSourceBadge {
                    application: root.application
                }

                QQC2.Label {
                    Layout.fillWidth: true
                    // Version, then size, e.g. "25.08.3 · 12.4 MiB"; the line keeps its place when empty
                    text: root.application ? [root.application.installedVersion, root.application.sizeDescription].filter(part => part.length > 0).join(" · ") : ""
                    textFormat: Text.PlainText
                    opacity: SoukStyle.secondaryTextOpacity
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }

        // Only while there is an application: the button reads it without asking
        Loader {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 2.2
            active: root.application !== null

            sourceComponent: InstallApplicationButton {
                application: root.application
                buttonActiveFocusOnTab: true
            }
        }
    }
}
