/*
 *   SPDX-FileCopyrightText: 2015 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

/*
 * Window header: search field, top-level tabs and the application menu.
 *
 * When there is not enough room for the tabs, the window shows them in its
 * footer instead (see SoukFooter) and the search field takes the free space.
 */
QQC2.ToolBar {
    id: root

    // Top-level pages shown as tabs
    property list<T.Action> tabActions
    // Entries of the application menu
    property list<T.Action> menuActions
    // Whether the tabs are shown here (true) or in the window footer (false)
    property bool showTabs: true

    // Width under which the tabs no longer fit next to the search field
    readonly property real tabsMinimumWidth: tabBar.maximumContentWidth + 2 * sideWidth + 2 * layout.spacing + leftPadding + rightPadding
    readonly property real sideWidth: Kirigami.Units.gridUnit * 12

    // The list page the search field filters, if the current page is one
    readonly property Item searchTarget: {
        const page = applicationWindow().pageStack.currentItem;
        return page && page.hasOwnProperty("search") ? page : null;
    }

    // Show the search of the page being looked at, e.g. after "--search"
    onSearchTargetChanged: {
        const search = searchTarget?.search ?? "";
        if (searchField.currentSearchText !== search) {
            searchField.text = search;
            searchField.currentSearchText = search;
        }
    }

    function suggestSearchText(text: string): void {
        searchField.text = text;
        forceSearchFieldFocus();
    }

    function forceSearchFieldFocus(): void {
        if (!Kirigami.InputMethod.willShowOnActive) {
            searchField.forceActiveFocus();
        }
    }

    position: QQC2.ToolBar.Header

    contentItem: RowLayout {
        id: layout

        spacing: Kirigami.Units.smallSpacing

        SearchField {
            id: searchField

            Layout.fillWidth: !root.showTabs
            Layout.preferredWidth: root.sideWidth
            Layout.alignment: Qt.AlignVCenter

            // Give the search field keyboard focus by default, unless it would
            // make the virtual keyboard appear, because we don't want that
            focus: !Kirigami.InputMethod.willShowOnActive

            page: root.searchTarget ?? window.leftPage

            placeholderText: root.searchTarget && (root.searchTarget.name ?? "").length > 0
                ? i18n("Search in '%1'…", root.searchTarget.name)
                : i18n("Search…")

            // Same behavior as the search field of DiscoverDrawer, except that
            // the page being filtered is the current one, not the first one.
            onCurrentSearchTextChanged: {
                const target = root.searchTarget;
                if (target) {
                    target.search = currentSearchText;
                    if (currentSearchText === "" && window.currentTopLevel === "" && target === window.leftPage && !target.category) {
                        // Leaving the global search results: back to Explore
                        window.currentTopLevel = window.topBrowsingComp;
                    }
                } else if (currentSearchText) {
                    Navigation.clearStack();
                    Navigation.openApplicationList({ search: currentSearchText });
                }
            }
        }

        Kirigami.NavigationTabBar {
            id: tabBar

            Layout.fillWidth: true
            Layout.fillHeight: true

            visible: root.showTabs
            actions: root.tabActions
            // The enclosing toolbar already paints the background
            background: null
            position: QQC2.ToolBar.Header

            Component.onCompleted: {
                // Exclusivity is already handled by the actions. This prevents BUG:448460
                tabGroup.exclusive = false
            }
        }

        // Same width as the search field so that the tabs stay centered
        RowLayout {
            Layout.fillWidth: false
            Layout.preferredWidth: root.showTabs ? root.sideWidth : -1
            Layout.alignment: Qt.AlignVCenter

            spacing: 0

            Item {
                Layout.fillWidth: true
            }

            QQC2.ToolButton {
                id: menuButton

                text: i18ndc("souk", "@action:button", "Menu")
                icon.name: "application-menu"
                display: QQC2.AbstractButton.IconOnly
                checkable: true
                checked: menu.visible

                Accessible.role: Accessible.ButtonMenu

                onClicked: {
                    if (menu.visible) {
                        menu.close();
                    } else {
                        menu.popup(menuButton, 0, menuButton.height);
                    }
                }

                QQC2.ToolTip.text: text
                QQC2.ToolTip.visible: hovered && !menu.visible
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay

                QQC2.Menu {
                    id: menu

                    Repeater {
                        model: root.menuActions

                        delegate: QQC2.MenuItem {
                            required property T.Action modelData

                            action: modelData
                        }
                    }
                }
            }
        }
    }
}
