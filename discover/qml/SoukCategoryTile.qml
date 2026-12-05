/*
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * A clickable tile for one category: icon on the left, name on the right.
 */
BasicAbstractCard {
    id: root

    // The category as CategoryModel hands it out (a std::shared_ptr<Category>)
    required property var categoryPtr
    readonly property Discover.Category category: Discover.CategoryModel.get(categoryPtr)

    visible: category?.visible ?? false
    showClickFeedback: true
    activeFocusOnTab: true
    highlighted: activeFocus

    // The grid sets the width. Room for the icon or two lines of text, so that
    // all the tiles of a grid have the same height.
    implicitWidth: 0
    implicitHeight: Math.max(Kirigami.Units.iconSizes.medium, Kirigami.Units.gridUnit * 2) + topPadding + bottomPadding

    Accessible.name: category?.name ?? ""
    Accessible.role: Accessible.Button

    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    onClicked: applicationWindow().pageStack.push(Qt.resolvedUrl("SoukCategoryPage.qml"), { category: root.categoryPtr })

    content: RowLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Icon {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Kirigami.Units.iconSizes.medium
            implicitHeight: Kirigami.Units.iconSizes.medium
            source: root.category?.icon ?? ""
            animated: false
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: root.category?.name ?? ""
            elide: Text.ElideRight
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }
    }
}
