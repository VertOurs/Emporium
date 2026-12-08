/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.discover.app as DiscoverApp
import org.kde.kirigami as Kirigami

/*
 * The upstream list of applications of a category, plus a row of chips to
 * reach its sub-categories (they were sub-menus of the sidebar in Discover).
 *
 * The chips are the header of the page, above the list, and not the header
 * of the list itself: inside the list the Tab key skipped them.
 */
ApplicationsListPage {
    id: page

    // No stars in the list while reviews are off
    showRating: DiscoverApp.DiscoverSettings.showReviews

    header: QQC2.Control {
        id: chipsBar

        readonly property var subcategories: page.categoryObject?.subcategories ?? []

        visible: subcategories.length > 0
        height: visible ? implicitHeight : 0

        padding: Kirigami.Units.largeSpacing
        bottomPadding: Kirigami.Units.smallSpacing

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

                    // A chip is a button: Space works by itself, Return and Enter do not
                    Keys.onReturnPressed: clicked()
                    Keys.onEnterPressed: clicked()

                    // The search of this page goes with it into the sub-category
                    onClicked: applicationWindow().pageStack.push(Qt.resolvedUrl("SoukCategoryPage.qml"), { category: chip.modelData, search: page.search })
                }
            }
        }
    }
}
