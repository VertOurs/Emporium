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
 * The "Explore" page: featured banner, category tiles, rows of applications
 * and the Plasma add-ons. It replaces BrowsingPage.qml and uses the same
 * models, so it shows the same applications as Discover.
 */
DiscoverPage {
    // GridApplicationDelegate looks this id up to scroll the focused card into view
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
    readonly property bool hasApplications: [featuredModel, popularRow, recentRow, featuredRow, gamesRow, developmentRow].some(model => model.count > 0)

    // Root categories, split between applications and add-ons. The add-ons
    // root categories are created by the KNS backend with these exact names.
    readonly property string plasmaAddonsName: i18nd("libdiscover", "Plasma Addons")
    readonly property string applicationAddonsName: i18nd("libdiscover", "Application Addons")
    readonly property var categories: {
        const applications = [];
        const customization = [];
        for (const ptr of Discover.CategoryModel.rootCategories) {
            const category = Discover.CategoryModel.get(ptr);
            if (!category) {
                continue;
            }
            if (category.name === page.plasmaAddonsName) {
                // One tile per kind of Plasma add-on (widgets, wallpapers…)
                const kinds = category.subcategories;
                if (kinds.length > 0) {
                    customization.push(...kinds);
                } else {
                    customization.push(ptr);
                }
            } else if (category.name === page.applicationAddonsName) {
                customization.push(ptr);
            } else {
                applications.push(ptr);
            }
        }
        return { applications, customization };
    }

    DiscoverApp.FeaturedModel {
        id: featuredModel
    }

    ColumnLayout {
        spacing: Kirigami.Units.gridUnit

        // Featured applications
        SoukFeaturedBanner {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: count > 0 && !featuredModel.isFetching
            model: DiscoverApp.LimitedRowCountProxyModel {
                pageSize: 5
                sourceModel: featuredModel
            }
        }

        Kirigami.LoadingPlaceholder {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            Layout.alignment: Qt.AlignHCenter
            Layout.margins: Kirigami.Units.gridUnit
            visible: featuredModel.isFetching
        }

        // Same message as Discover when no application can be listed
        Loader {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            active: !featuredModel.isFetching && !page.hasApplications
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

        // Categories of applications
        ColumnLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: page.categories.applications.length > 0
            spacing: Kirigami.Units.largeSpacing

            Kirigami.Heading {
                Layout.fillWidth: true
                level: 2
                text: i18ndc("emporium", "@title:group", "Categories")
                wrapMode: Text.Wrap
            }

            SoukTileGrid {
                Layout.fillWidth: true
                model: page.categories.applications
            }
        }

        // Rows of applications: same content as the home page of Discover
        SoukAppRow {
            id: popularRow

            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: count > 0 && !featuredModel.isFetching
            title: i18nc("@title:group", "Most Popular")
            maximumColumns: page.rowSize
            model: DiscoverApp.LimitedRowCountProxyModel {
                pageSize: page.rowSize * 2
                sourceModel: DiscoverApp.OdrsAppsModel {
                }
            }
        }

        SoukAppRow {
            id: recentRow

            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: count > 0 && !featuredModel.isFetching
            title: i18nc("@title:group", "Newly Published & Recently Updated")
            maximumColumns: page.rowSize
            model: recentlyUpdatedModelInstantiator.object
        }

        Instantiator {
            id: recentlyUpdatedModelInstantiator

            active: {
                const backend = Discover.ResourcesModel.currentApplicationBackend;
                if (!backend) {
                    return false;
                }
                // TODO: Add packagekit-backend of rolling distros
                return [
                    "flatpak-backend",
                    "snap-backend",
                ].includes(backend.name);
            }

            DiscoverApp.LimitedRowCountProxyModel {
                pageSize: page.rowSize * 2
                sourceModel: Discover.ResourcesProxyModel {
                    filteredCategoryName: "All Applications"
                    backendFilter: Discover.ResourcesModel.currentApplicationBackend
                    sortRole: Discover.ResourcesProxyModel.ReleaseDateRole
                    sortOrder: Qt.DescendingOrder
                }
            }
        }

        SoukAppRow {
            id: featuredRow

            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: count > 0 && !featuredModel.isFetching
            title: i18nc("@title:group", "Editor's Choice")
            maximumColumns: page.rowSize
            model: featuredModel
        }

        SoukAppRow {
            id: gamesRow

            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: count > 0 && !featuredModel.isFetching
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

        SoukAppRow {
            id: developmentRow

            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: count > 0 && !featuredModel.isFetching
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

        // KDE specific: Plasma and application add-ons (KNewStuff)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: page.categories.customization.length > 0
            spacing: Kirigami.Units.largeSpacing

            Kirigami.Heading {
                Layout.fillWidth: true
                level: 2
                text: i18ndc("emporium", "@title:group", "Customize Plasma")
                wrapMode: Text.Wrap
            }

            SoukTileGrid {
                Layout.fillWidth: true
                model: page.categories.customization
            }
        }
    }

    function openCategoryByName(name: string): void {
        const category = Discover.CategoryModel.findCategoryByName(name);
        applicationWindow().pageStack.push(Qt.resolvedUrl("SoukCategoryPage.qml"), { category });
    }
}
