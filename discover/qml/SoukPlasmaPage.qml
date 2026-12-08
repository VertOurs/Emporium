/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.discover as Discover

/*
 * The "Plasma" page: the add-ons for the Plasma desktop and for the
 * applications (KNewStuff backend), one tile per kind. They were the
 * "Customize Plasma" section at the bottom of the Explore page, and
 * categories of the sidebar in Discover.
 */
DiscoverPage {
    id: page

    title: i18ndc("emporium", "@title:window the top-level page with the add-ons for the Plasma desktop", "Plasma")
    objectName: "plasma"

    // The window header already says where we are
    globalToolBarStyle: Kirigami.ApplicationHeaderStyle.None

    readonly property bool isHome: true

    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false

    signal clearSearch()

    readonly property real maximumContentWidth: Kirigami.Units.gridUnit * 64

    ColumnLayout {
        spacing: Kirigami.Units.gridUnit

        SoukSectionHeading {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 0

            visible: SoukCategories.customization.length > 0
            title: i18ndc("emporium", "@title:group", "Customize Plasma")
            subtitle: i18ndc("emporium", "@info", "Widgets, themes, wallpapers and other add-ons shared by the community on the KDE Store.")
        }

        SoukTileGrid {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            visible: SoukCategories.customization.length > 0
            model: SoukCategories.customization
        }

        Kirigami.PlaceholderMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: page.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Kirigami.Units.gridUnit * 4

            visible: SoukCategories.customization.length === 0
            icon.name: "plasma"
            text: i18ndc("emporium", "@info placeholder message", "No add-ons to show")
            explanation: i18ndc("emporium", "@info placeholder explanation", "The add-ons for Plasma come from the KDE Store. They are listed here once it has answered.")
        }
    }
}
