/*
 *   SPDX-FileCopyrightText: 2015 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

// The search field and its behaviour come from DiscoverDrawer.qml (Discover
// v6.6.7), hence its licence.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

/*
 * Window header: search field, top-level tabs and the application menu.
 *
 * Three widths (decided by SoukWindow.placeTabs()):
 * - wide: search field, tabs in the middle, menu;
 * - compact: the search field becomes a button, so that the tabs stay at the
 *   top of a window that is not maximised (owner's report, 2026-12-08: the
 *   tabs left the header as soon as the window was un-maximised). The button,
 *   or Ctrl+F, shows the field in place of the tabs. Return (the search is
 *   then in the title of the results), Escape, leaving the field or changing
 *   tab folds it again, so that the tabs and their Alt shortcuts come back;
 * - narrow: the tabs are in the window footer (see SoukFooter) and the
 *   search field takes the free space.
 */
QQC2.ToolBar {
    id: root

    // Top-level pages shown as tabs
    property list<T.Action> tabActions
    // Entries of the application menu
    property list<T.Action> menuActions
    // Whether the tabs are shown here (true) or in the window footer (false)
    property bool showTabs: true
    // Whether the search field is folded into a button (see above)
    property bool compact: false
    // In compact mode, whether the search field is shown in place of the tabs
    property bool searching: false
    readonly property bool searchFieldShown: !compact || searching

    onCompactChanged: searching = false
    function foldSearch(): void {
        if (compact && searching) {
            searchField.text = searchField.currentSearchText;
            searching = false;
        }
    }
    Connections {
        target: searchField
        function onAccepted() {
            root.foldSearch();
        }
    }
    Connections {
        target: applicationWindow()
        function onCurrentTopLevelChanged() {
            root.foldSearch();
        }
    }
    onSearchFieldShownChanged: {
        if (!searchFieldShown && searchField.activeFocus) {
            applicationWindow().pageStack.currentItem?.forceActiveFocus();
        }
    }

    // Width under which the tabs no longer fit next to the search field. It
    // is computed from the widest the tab bar has been so far: the label of
    // the Updates tab changes ("Fetching…", the number of updates), and the
    // tabs must not jump between header and footer each time it does.
    property real widestTabBar: 0
    // Narrowest width with the tabs in the header (compact mode)
    readonly property real tabsMinimumWidth: widestTabBar + 2 * compactSideWidth + 2 * layout.spacing + leftPadding + rightPadding
    // Narrowest width with the tabs and the search field (wide mode)
    readonly property real fullMinimumWidth: widestTabBar + 2 * sideWidth + 2 * layout.spacing + leftPadding + rightPadding
    readonly property real sideWidth: Kirigami.Units.gridUnit * 12
    readonly property real compactSideWidth: Math.max(searchButton.implicitWidth, menuButton.implicitWidth)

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

    // Typing on a page starts a search (DiscoverPage.qml)
    function suggestSearchText(text: string): void {
        openSearch();
        searchField.text = text;
    }

    // Called by the window at every page change: the folded field of the
    // compact header stays folded, the page keeps the focus
    function forceSearchFieldFocus(): void {
        if (!searchFieldShown) {
            return;
        }
        if (!Kirigami.InputMethod.willShowOnActive) {
            searchField.forceActiveFocus();
        }
    }

    // The search button and Ctrl+F: unfold the field in compact mode
    function openSearch(): void {
        if (compact) {
            searching = true;
        }
        forceSearchFieldFocus();
    }

    // The keys that open the search, as text, for the page of the keyboard shortcuts
    readonly property string findKeys: findShortcut.nativeText

    // In compact mode the shortcut of the hidden field is off (Kirigami
    // enables it only while the field is visible, ActionTextField.qml), so
    // Ctrl+F is handled here
    Shortcut {
        id: findShortcut

        sequences: [StandardKey.Find]
        enabled: root.compact && !root.searching
        onActivated: {
            root.openSearch();
            searchField.selectAll();
        }
    }

    position: QQC2.ToolBar.Header

    contentItem: RowLayout {
        id: layout

        spacing: Kirigami.Units.smallSpacing

        QQC2.ToolButton {
            id: searchButton

            visible: root.compact && !root.searching
            text: i18n("Search")
            icon.name: "search"
            display: QQC2.AbstractButton.IconOnly
            Layout.alignment: Qt.AlignVCenter

            onClicked: root.openSearch()

            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        }

        SearchField {
            id: searchField

            visible: root.searchFieldShown
            Layout.fillWidth: !root.showTabs || root.compact
            Layout.preferredWidth: root.sideWidth
            Layout.alignment: Qt.AlignVCenter

            // Compact mode: Escape folds the field back and shows the tabs
            Keys.onEscapePressed: event => {
                if (root.compact) {
                    root.foldSearch();
                } else {
                    event.accepted = false;
                }
            }
            onActiveFocusChanged: {
                if (!activeFocus) {
                    root.foldSearch();
                }
            }

            // Give the search field keyboard focus by default, unless it would
            // make the virtual keyboard appear, because we don't want that.
            // Never while it is hidden: a hidden field with the focus ate the
            // Alt shortcuts of the tabs (tools/tests/interactions.qml, 2026-12-08)
            focus: !Kirigami.InputMethod.willShowOnActive && root.searchFieldShown

            page: root.searchTarget ?? window.leftPage

            // Lot 22 (V1 audit, UI-16): the text that names the page when it fits, the plain
            // one of Discover otherwise. "Rechercher dans « Installées »…" was cut at the edge
            // of the field, which is not made wider: the header would fold at a larger width
            // of the window. A screen reader always gets the long one.
            readonly property string longPlaceholder: root.searchTarget && (root.searchTarget.name ?? "").length > 0
                ? i18n("Search in '%1'…", root.searchTarget.name)
                : i18n("Search…")
            readonly property bool longPlaceholderFits: Math.ceil(placeholderMetrics.advanceWidth) <= width - leftPadding - rightPadding
            placeholderText: longPlaceholderFits ? longPlaceholder : i18n("Search…")
            Accessible.name: longPlaceholder

            TextMetrics {
                id: placeholderMetrics

                font: searchField.font
                text: searchField.longPlaceholder
            }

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

            visible: root.showTabs && !(root.compact && root.searching)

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
                            border.width: tab.visualFocus ? SoukStyle.focusFrameWidth : 0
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
            Layout.preferredWidth: root.showTabs ? (root.compact ? root.compactSideWidth : root.sideWidth) : -1
            Layout.alignment: Qt.AlignVCenter

            spacing: 0

            Item {
                Layout.fillWidth: true
            }

            QQC2.ToolButton {
                id: menuButton

                objectName: "menuButton"
                text: i18ndc("emporium", "@action:button", "Menu")
                icon.name: "application-menu"
                display: QQC2.AbstractButton.IconOnly
                // Lot 22 (CODE-27): drawn pressed while its menu is open, without "checkable",
                // which a screen reader reads as a box to tick. "undefined" follows the press.
                down: menu.visible ? true : undefined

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
