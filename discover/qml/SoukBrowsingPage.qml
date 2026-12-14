/*
 *   SPDX-FileCopyrightText: 2015 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2021 Carl Schwan <carlschwan@kde.org>
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.discover as Discover
import org.kde.discover.app as DiscoverApp

/*
 * The "Explore" page: the category tiles, the selection of the distribution
 * and, when reviews are shown, the best-rated applications of two
 * categories. It replaces BrowsingPage.qml.
 *
 * Compared to BrowsingPage.qml (Discover v6.5.6): "Most Popular" (the 25 most
 * reviewed applications of the ODRS server, 3 of which exist on Mageia), the
 * "Editor's Choice" list of autoconfig.kde.org and "Newly Published &
 * Recently Updated" are replaced by the selection, a list shipped with
 * Emporium and resolved in every source; the two "Highest-Rated" rows are
 * kept, only while reviews are shown; the add-ons have their own page.
 */
DiscoverPage {
    id: page

    title: i18ndc("emporium", "@title:window the top-level page to discover applications", "Explore")
    objectName: "featured"

    // The window header already says where we are
    globalToolBarStyle: Kirigami.ApplicationHeaderStyle.None

    header: DiscoverInlineMessage {
        inlineMessage: Discover.ResourcesModel.inlineMessage ? Discover.ResourcesModel.inlineMessage : app.homePageMessage
    }

    readonly property bool isHome: true

    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false

    signal clearSearch()

    readonly property int rowSize: 4
    readonly property real maximumContentWidth: Kirigami.Units.gridUnit * 64
    readonly property bool showReviews: DiscoverApp.DiscoverSettings.showReviews
    readonly property bool hasApplications: selectionGrid.found > 0 || SoukCategories.applications.length > 0

    // The list of the selection comes from this model (see FeaturedModel.cpp)
    DiscoverApp.FeaturedModel {
        id: featuredModel
    }

    // The sources answer one after the other: do not say "nothing" too early
    Timer {
        id: settled
        property bool done: false
        interval: Kirigami.Units.humanMoment * 2
        running: true
        onTriggered: done = true
    }

    ColumnLayout {
        spacing: Kirigami.Units.gridUnit

        // Same message as Discover when no application can be listed
        Loader {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            active: settled.done && !page.hasApplications
            visible: active

            sourceComponent: Kirigami.PlaceholderMessage {
                readonly property Discover.InlineMessage helpfulError: featuredModel.currentApplicationBackend?.explainDysfunction() ?? null

                icon.name: helpfulError?.iconName ?? ""
                text: i18n("Unable to load applications")
                explanation: helpfulError?.message ?? ""

                Repeater {
                    model: helpfulError?.actions ?? null
                    delegate: QQC2.Button {
                        id: delegate

                        required property Discover.DiscoverAction modelData

                        Layout.alignment: Qt.AlignHCenter

                        action: ConvertDiscoverAction {
                            action: delegate.modelData
                        }
                    }
                }
            }
        }

        // Categories of applications, first (owner, 2026-12-12: "categories at the top", before
        // the selection, which came first until lot 11)
        SoukSectionHeading {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 0

            visible: SoukCategories.applications.length > 0
            title: i18ndc("emporium", "@title:group", "Categories")
        }

        SoukTileGrid {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: SoukCategories.applications.length > 0
            model: SoukCategories.applications
        }

        // The selection of the distribution
        SoukSectionHeading {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: selectionGrid.found > 0
            title: i18ndc("emporium", "@title:group the applications chosen by the distribution, %1 is its name", "%1 Selection", Discover.ResourcesModel.distroName)
            subtitle: i18ndc("emporium", "@info", "Well-known applications to start with.")
        }

        SoukSelection {
            id: selectionGrid

            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: found > 0
            selection: featuredModel.selection
            maximumColumns: page.rowSize
        }

        // Best-rated applications, as on the home page of Discover: only
        // while reviews are shown (the ratings come from odrs.gnome.org)
        Loader {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            active: page.showReviews
            visible: active && item.count > 0

            sourceComponent: SoukAppRow {
                title: i18nc("@title:group", "Highest-Rated Games")
                maximumColumns: page.rowSize
                showMore: true
                onMoreClicked: page.openCategoryByName("Games")
                model: DiscoverApp.LimitedRowCountProxyModel {
                    pageSize: page.rowSize
                    sourceModel: Discover.ResourcesProxyModel {
                        filteredCategoryName: "Games"
                        backendFilter: Discover.ResourcesModel.currentApplicationBackend
                        sortRole: Discover.ResourcesProxyModel.SortableRatingRole
                        sortOrder: Qt.DescendingOrder
                    }
                }
            }
        }

        Loader {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            active: page.showReviews
            visible: active && item.count > 0

            sourceComponent: SoukAppRow {
                title: i18nc("@title:group", "Highest-Rated Developer Tools")
                maximumColumns: page.rowSize
                showMore: true
                onMoreClicked: page.openCategoryByName("Development")
                model: DiscoverApp.LimitedRowCountProxyModel {
                    pageSize: page.rowSize
                    sourceModel: Discover.ResourcesProxyModel {
                        filteredCategoryName: "Development"
                        backendFilter: Discover.ResourcesModel.currentApplicationBackend
                        sortRole: Discover.ResourcesProxyModel.SortableRatingRole
                        sortOrder: Qt.DescendingOrder
                    }
                }
            }
        }
    }

    function openCategoryByName(name: string): void {
        const category = Discover.CategoryModel.findCategoryByName(name);
        applicationWindow().pageStack.push(Qt.resolvedUrl("SoukCategoryPage.qml"), { category });
    }
}
