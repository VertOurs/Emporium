/*
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * The upstream list of applications of a category, plus a row of chips to
 * reach its sub-categories (they were sub-menus of the sidebar in Discover).
 */
ApplicationsListPage {
    id: page

    listHeader: QQC2.Control {
        id: chipsBar

        readonly property var subcategories: page.categoryObject?.subcategories ?? []

        width: ListView.view?.width ?? 0
        visible: subcategories.length > 0
        height: visible ? implicitHeight : 0

        padding: Kirigami.Units.largeSpacing
        bottomPadding: 0

        contentItem: Flow {
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: chipsBar.subcategories

                delegate: Kirigami.Chip {
                    id: chip

                    required property var modelData
                    readonly property Discover.Category category: Discover.CategoryModel.get(modelData)

                    visible: category?.visible ?? false
                    text: category?.name ?? ""
                    icon.name: category?.icon ?? ""
                    closable: false
                    checkable: false

                    onClicked: applicationWindow().pageStack.push(Qt.resolvedUrl("SoukCategoryPage.qml"), { category: chip.modelData })
                }
            }
        }
    }
}
