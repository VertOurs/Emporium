/*
 *   SPDX-FileCopyrightText: 2015 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

// The search field and its behaviour come from DiscoverDrawer.qml (Discover
// v6.5.6), hence its licence.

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

    // Width under which the tabs no longer fit next to the search field. It
    // is computed from the widest the tab bar has been so far: the label of
    // the Updates tab changes ("Fetching…", the number of updates), and the
    // tabs must not jump between header and footer each time it does.
    property real widestTabBar: 0
    readonly property real tabsMinimumWidth: widestTabBar + 2 * sideWidth + 2 * layout.spacing + leftPadding + rightPadding
    readonly property real sideWidth: Kirigami.Units.gridUnit * 12

    // The list page the search field filters, if the current page is one
    readonly property Item searchTarget: {
        const page = applicationWindow().pageStack.currentItem;
        return page && page.hasOwnProperty("search") ? page : null;
    }

    // True while a new search replaces the pages: the pages that become
    // current for an instant must not overwrite the text being searched
    property bool startingSearch: false

    // Show the search of the page being looked at, e.g. after "--search"
    onSearchTargetChanged: {
        if (startingSearch) {
            return;
        }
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
                    // "category" is never null from QML (it wraps a shared pointer): look at the object
                    if (currentSearchText === "" && window.currentTopLevel === "" && target === window.leftPage && !target.categoryObject) {
                        // Leaving the global search results: back to Explore
                        window.currentTopLevel = window.topBrowsingComp;
                    }
                } else if (currentSearchText) {
                    // Keep the text: clearing the stack makes the page under an
                    // application page current for an instant
                    const text = currentSearchText;
                    root.startingSearch = true;
                    Navigation.clearStack();
                    Navigation.openApplicationList({ search: text });
                    root.startingSearch = false;
                }
            }
        }

        // The top-level pages, as pills: icon and text side by side, the
        // current page filled with the highlight colour.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: tabBar.implicitHeight

            visible: root.showTabs

            Row {
                id: tabBar

                anchors.centerIn: parent
                spacing: Kirigami.Units.smallSpacing

                onImplicitWidthChanged: root.widestTabBar = Math.max(root.widestTabBar, implicitWidth)
                Component.onCompleted: root.widestTabBar = Math.max(root.widestTabBar, implicitWidth)

                Repeater {
                    model: root.tabActions

                    delegate: T.AbstractButton {
                        id: tab

                        required property T.Action modelData

                        action: modelData
                        hoverEnabled: true
                        activeFocusOnTab: true

                        implicitWidth: implicitContentWidth + leftPadding + rightPadding
                        implicitHeight: implicitContentHeight + topPadding + bottomPadding
                        padding: Kirigami.Units.smallSpacing * 1.5
                        leftPadding: Kirigami.Units.largeSpacing * 1.5
                        rightPadding: Kirigami.Units.largeSpacing * 1.5

                        Accessible.role: Accessible.PageTab
                        Accessible.name: tab.Kirigami.MnemonicData.plainTextLabel ?? ""

                        // The "&" of the action text is the Alt shortcut of the page.
                        // The button registers it itself (QQuickAbstractButton does for
                        // any text with a mnemonic): a Shortcut here would be a second
                        // one for the same keys, and each press would then be ambiguous.
                        // MnemonicData only draws the underlined letter.
                        Kirigami.MnemonicData.enabled: enabled && visible
                        Kirigami.MnemonicData.controlType: Kirigami.MnemonicData.MenuItem
                        Kirigami.MnemonicData.label: tab.text

                        background: Rectangle {
                            radius: height / 2
                            color: tab.checked
                                ? Kirigami.ColorUtils.tintWithAlpha(Kirigami.Theme.backgroundColor, Kirigami.Theme.highlightColor, tab.down ? 0.5 : 0.35)
                                : Kirigami.ColorUtils.tintWithAlpha(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, tab.down ? 0.2 : (tab.hovered ? 0.1 : 0))
                            border.width: tab.visualFocus ? 2 : 0
                            border.color: Kirigami.Theme.focusColor
                        }

                        contentItem: RowLayout {
                            spacing: Kirigami.Units.smallSpacing

                            Kirigami.Icon {
                                implicitWidth: Kirigami.Units.iconSizes.smallMedium
                                implicitHeight: Kirigami.Units.iconSizes.smallMedium
                                source: tab.icon.name
                            }

                            QQC2.Label {
                                // The width of the bold text, checked or not: the
                                // tab bar keeps its width when the page changes
                                Layout.minimumWidth: boldMetrics.advanceWidth
                                text: tab.Kirigami.MnemonicData.richTextLabel
                                textFormat: Text.StyledText
                                font.bold: tab.checked

                                TextMetrics {
                                    id: boldMetrics
                                    font.family: Kirigami.Theme.defaultFont.family
                                    font.pointSize: Kirigami.Theme.defaultFont.pointSize
                                    font.bold: true
                                    text: tab.Kirigami.MnemonicData.plainTextLabel ?? ""
                                }
                            }
                        }
                    }
                }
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

                text: i18ndc("emporium", "@action:button", "Menu")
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
