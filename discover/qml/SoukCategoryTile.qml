/*
 *   SPDX-FileCopyrightText: 2026 Souk contributors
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
 * A clickable tile for one category: icon on the left, name on the right, on
 * a background without outline, tinted with one of the colours of the theme.
 */
T.AbstractButton {
    id: root

    // The category as CategoryModel hands it out (a std::shared_ptr<Category>)
    required property var categoryPtr
    readonly property Discover.Category category: Discover.CategoryModel.get(categoryPtr)

    // Position of the tile among its siblings: neighbours get different tints
    property int tintIndex: 0
    // Only colours of the colour scheme, so that every scheme keeps working
    readonly property list<color> tints: [
        Kirigami.Theme.highlightColor,
        Kirigami.Theme.positiveTextColor,
        Kirigami.Theme.neutralTextColor,
        Kirigami.Theme.visitedLinkColor,
        Kirigami.Theme.negativeTextColor,
    ]
    readonly property color tint: tints[tintIndex % tints.length]

    readonly property string iconName: category?.icon ?? ""
    // Breeze has a symbolic version of the icons of the application
    // categories; it is drawn in the colour of the tile. Other icons (the
    // Plasma add-ons) are shown as they are.
    readonly property bool symbolic: iconName.startsWith("applications-") || iconName === "preferences-desktop-accessibility"

    visible: category?.visible ?? false
    activeFocusOnTab: true
    hoverEnabled: true

    // The grid sets the width. Room for the icon or two lines of text, so that
    // all the tiles of a grid have the same height.
    implicitWidth: 0
    implicitHeight: Math.max(Kirigami.Units.iconSizes.medium, Kirigami.Units.gridUnit * 2) + topPadding + bottomPadding
    padding: Kirigami.Units.largeSpacing
    leftPadding: Kirigami.Units.largeSpacing * 2
    rightPadding: Kirigami.Units.largeSpacing * 2

    text: category?.name ?? ""

    Accessible.name: text
    Accessible.role: Accessible.Button

    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()

    onClicked: applicationWindow().pageStack.push(Qt.resolvedUrl("SoukCategoryPage.qml"), { category: root.categoryPtr })

    background: Rectangle {
        radius: Kirigami.Units.cornerRadius * 2
        color: Kirigami.ColorUtils.tintWithAlpha(Kirigami.Theme.backgroundColor, root.tint, root.down ? 0.34 : (root.hovered ? 0.26 : 0.16))
        border.width: root.visualFocus ? 2 : 0
        border.color: Kirigami.Theme.focusColor

        Behavior on color {
            ColorAnimation {
                duration: Kirigami.Units.shortDuration
            }
        }
    }

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Icon {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Kirigami.Units.iconSizes.medium
            implicitHeight: Kirigami.Units.iconSizes.medium
            source: root.symbolic ? root.iconName + "-symbolic" : root.iconName
            fallback: root.iconName
            isMask: root.symbolic
            // Halfway to the text colour: readable on the tile in light and dark
            color: Kirigami.ColorUtils.tintWithAlpha(root.tint, Kirigami.Theme.textColor, 0.35)
            animated: false
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: root.text
            elide: Text.ElideRight
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }
    }
}
