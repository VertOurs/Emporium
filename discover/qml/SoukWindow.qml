/*
 *   SPDX-FileCopyrightText: 2015-2025 Aleix Pol Gonzalez, Nate Graham, ivan tkachenko, Devin Lin and the other authors of DiscoverWindow.qml (git log of KDE Discover)
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-or-later
 */

// DiscoverWindow.qml has no licence header upstream: the licence above is the
// project licence that org.kde.discover.appdata.xml declares (GPL-2.0+).
//
// Emporium main window. Derived from DiscoverWindow.qml (Discover v6.6.7): the
// sidebar is replaced by a header with tabs, a search field and a menu.
// Everything else (dialogs, connections to the C++ side) is kept identical so
// that upstream changes to DiscoverWindow.qml can be ported with a plain diff.

pragma ComponentBehavior: Bound

import QtQml.Models
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.discover.app as DiscoverApp
import org.kde.kirigami as Kirigami
import org.kde.config as KConfig

Kirigami.ApplicationWindow {
    id: window

    property string currentTopLevel

    readonly property string topBrowsingComp: "SoukBrowsingPage.qml"
    readonly property string topInstalledComp: "SoukInstalledPage.qml"
    // Lot 22 (RUN-10): SearchPage.qml of Discover brought a second search field on a narrow window
    readonly property string topSearchComp: "SoukSearchPage.qml"
    readonly property string topUpdateComp: "SoukUpdatesPage.qml"
    readonly property string topSourcesComp: "SoukSourcesPage.qml"
    readonly property string topPreferencesComp: "SoukPreferencesPage.qml"
    readonly property string topAboutComp: "SoukAboutPage.qml"
    // The keyboard shortcuts (lot 14: a page, it was a dialog)
    readonly property string topShortcutsComp: "SoukShortcutsPage.qml"
    // The add-ons for Plasma (emporium --mode plasma)
    readonly property string topPlasmaComp: "SoukPlasmaPage.qml"

    objectName: "DiscoverMainWindow"
    // Only "Emporium" in the title bar: an empty title makes Qt show the
    // display name of the application (KAboutData), and nothing else
    // (qtbase v6.10.0, QPlatformWindow::formatWindowTitle). The highlighted
    // tab says where one is (owner's request, 2026-12-08).
    title: ""

    width: Kirigami.Units.gridUnit * 52
    height: Kirigami.Units.gridUnit * 39

    visible: true

    minimumWidth: Kirigami.Units.gridUnit * 17
    minimumHeight: Kirigami.Units.gridUnit * 17

    pageStack.globalToolBar.style: Kirigami.ApplicationHeaderStyle.ToolBar
    pageStack.globalToolBar.showNavigationButtons: pageStack.currentIndex === 0 ? Kirigami.ApplicationHeaderStyle.None : Kirigami.ApplicationHeaderStyle.ShowBackButton
    pageStack.columnView.columnResizeMode: Kirigami.ColumnView.SingleColumn
    
    readonly property Item leftPage: window.pageStack.depth > 0 ? window.pageStack.get(0) : null

    KConfig.WindowStateSaver {
        configGroupName: "MainWindow"
    }

    Component.onCompleted: {
        if (app.isRoot) {
            messagesSheet.addMessage(i18n("Running as <em>root</em> is discouraged and unnecessary."));
        }
    }

    // This property is queried from C++, do not remove it
    readonly property string describeSources: feedbackLoader.item?.describeDataSources ?? ""
    // Emporium sends no usage statistics: Feedback.qml (KUserFeedback, to
    // telemetry.kde.org) is never loaded. The loader stays because upstream
    // pages look at feedbackLoader.item.
    Loader {
        id: feedbackLoader
        active: false
        source: "Feedback.qml"
    }

    Kirigami.PagePool {
        id: globalPool
    }

    TopLevelPageData {
        id: featuredAction
        icon.name: "go-home"
        text: i18ndc("emporium", "@title:tab the top-level page to discover applications", "&Explore")
        component: topBrowsingComp
        objectName: "discover"
        onTriggered: window.returnToTabRoot(component)
    }

    // Kept for the "search" mode (souk --mode search). The search
    // field always lives in the window header (it handles Ctrl+F itself), so
    // there is no search tab.
    TopLevelPageData {
        id: searchAction
        visible: false
        icon.name: "search"
        text: i18n("&Search")
        component: topSearchComp
        objectName: "search"
    }
    TopLevelPageData {
        id: installedAction
        icon.name: "view-list-details"
        text: window.ownOrUpstream(i18ndc("emporium", "@title:tab the top-level page listing installed applications", "&Installed"), "&Installed", i18n("&Installed"))
        component: topInstalledComp
        objectName: "installed"
        onTriggered: window.returnToTabRoot(component)
    }
    TopLevelPageData {
        id: updateAction

        icon.name: Discover.ResourcesModel.updatesCount <= 0
            ? "update-none"
            : (Discover.ResourcesModel.hasSecurityUpdates ? "update-high" : "update-low")

        // Discover says "Updates (Fetching…)" here while it looks for updates, and shows the number
        // in a badge of its sidebar. Neither here: the tabs are as wide as their texts and would
        // move at each refresh, and the number is in the text of the tab.
        text: Discover.ResourcesModel.updatesCount > 0
            ? window.ownOrUpstream(i18ndc("emporium", "@title:tab %1 is the number of available updates", "&Updates (%1)", Discover.ResourcesModel.updatesCount),
                                   "&Updates (" + Discover.ResourcesModel.updatesCount + ")",
                                   i18n("&Updates") + " (" + Discover.ResourcesModel.updatesCount + ")")
            : window.ownOrUpstream(i18ndc("emporium", "@title:tab", "&Updates"), "&Updates", i18n("&Updates"))

        component: topUpdateComp
        objectName: "update"
        onTriggered: window.returnToTabRoot(component)
    }
    TopLevelPageData {
        id: plasmaAction
        icon.name: "plasma"
        text: i18ndc("emporium", "@title:tab the top-level page with the add-ons for the Plasma desktop", "&Plasma")
        component: topPlasmaComp
        objectName: "plasma"
        onTriggered: window.returnToTabRoot(component)
    }
    // Reviews and ratings come from odrs.gnome.org: off until asked for.
    // Stored in emporiumrc, [Emporium] showReviews (discoversettings.kcfg).
    Kirigami.Action {
        id: showReviewsAction
        objectName: "showReviews"
        icon.name: "rating"
        text: i18ndc("emporium", "@action:inmenu a checkable menu entry", "Show &Reviews")
        checkable: true
        checked: DiscoverApp.DiscoverSettings.showReviews
        onTriggered: {
            DiscoverApp.DiscoverSettings.showReviews = !DiscoverApp.DiscoverSettings.showReviews;
            checked = Qt.binding(() => DiscoverApp.DiscoverSettings.showReviews);
            if (DiscoverApp.DiscoverSettings.showReviews) {
                // The ratings are fetched when the program starts (OdrsReviewsBackend)
                window.showPassiveNotification(i18ndc("emporium", "@info:status", "The ratings will be loaded the next time Emporium starts."));
            }
        }
    }
    TopLevelPageData {
        id: aboutAction
        icon.name: "help-feedback"
        text: i18n("&About")
        component: topAboutComp
        objectName: "about"
        // One key sequence, not StandardKey.HelpContents: a menu item only binds
        // one, and says so in the log at each opening of the menu (RUN-12)
        shortcut: "F1"
    }
    TopLevelPageData {
        id: preferencesAction
        icon.name: "configure"
        text: i18ndc("emporium", "@action:inmenu", "&Preferences")
        component: window.topPreferencesComp
        objectName: "preferences"
        // The key sequence of StandardKey.Preferences on Plasma, for the same reason
        shortcut: "Ctrl+Shift+,"
    }
    TopLevelPageData {
        id: sourcesAction
        icon.name: "repository"
        text: i18ndc("emporium", "@action:inmenu", "&Sources")
        component: topSourcesComp
        objectName: "sources"
    }
    // The keyboard shortcuts of Emporium, on a page of their own (owner's request of
    // 2026-12-08 for the list; a page in the style of Preferences since lot 14, it was a
    // dialog). Ctrl+Alt+, is the key sequence of "Configure Keyboard Shortcuts" in KDE
    // applications (KStandardShortcut::KeyBindings).
    TopLevelPageData {
        id: shortcutsAction
        objectName: "shortcuts"
        icon.name: "configure-shortcuts"
        text: i18ndc("emporium", "@action:inmenu", "&Keyboard Shortcuts")
        component: window.topShortcutsComp
        shortcut: "Ctrl+Alt+,"
    }

    // "Alt+E" for "&Explore", from the text of the action as translated
    function mnemonicKeys(text: string): string {
        const index = text.indexOf("&");
        return index >= 0 && index + 1 < text.length ? i18ndc("emporium", "@info %1 is a letter", "Alt+%1", text.charAt(index + 1).toUpperCase()) : "";
    }
    function plainText(text: string): string {
        return text.replace(/&(?!&)/g, "").replace(/\s*[(（][^)）]*[)）]\s*$/, "");
    }
    // Lot 22: the name of the Installed page is the word of its tab (SoukInstalledPage.qml)
    readonly property string installedPageName: plainText(installedAction.text)

    // Never active: only there to say how the standard key sequence for "Quit" is written
    Shortcut {
        id: quitKeys
        enabled: false
        sequences: [StandardKey.Quit]
    }
    // Lot 16 (V1 audit, V1-UI-10): the same for the key sequences the actions above give as a
    // text ("Ctrl+Shift+,"): the page of the shortcuts showed them as they are written here,
    // "Ctrl+Shift+," next to "Maj+Tab" in French. nativeText is in the language of the session.
    Shortcut {
        id: preferencesKeys
        enabled: false
        sequence: preferencesAction.shortcut
    }
    Shortcut {
        id: shortcutsKeys
        enabled: false
        sequence: shortcutsAction.shortcut
    }
    Shortcut {
        id: aboutKeys
        enabled: false
        sequence: aboutAction.shortcut
    }

    // What SoukShortcutsPage.qml lists: [{ title, rows: [{ keys, what }] }]. The keys are read
    // from the actions and the Shortcut objects themselves, so that the page follows them; the
    // keys that every list and page understand are written here.
    readonly property var shortcutGroups: [
        {
            title: i18ndc("emporium", "@title:group group of keyboard shortcuts", "Tabs"),
            rows: window.tabActions.map(action => ({ keys: window.mnemonicKeys(action.text), what: window.plainText(action.text) })),
        },
        {
            title: i18n("Search"),
            rows: [
                { keys: soukHeader.findKeys, what: i18n("Search") },
                { keys: i18ndc("emporium", "@info name of a key", "Escape"), what: i18ndc("emporium", "@info what the Escape key does", "Close the search field when it took the place of the tabs") },
            ],
        },
        {
            title: i18ndc("emporium", "@title:group group of keyboard shortcuts", "Window"),
            rows: [
                // Lot 16 (V1-UI-10): the text of the action itself ("Refresh" is a string of
                // libdiscover; asked from the catalogue of the program, it stayed in English)
                { keys: refreshKey.nativeText, what: window.plainText(refreshAction.text) },
                { keys: preferencesKeys.nativeText, what: window.plainText(preferencesAction.text) },
                { keys: shortcutsKeys.nativeText, what: window.plainText(shortcutsAction.text) },
                { keys: aboutKeys.nativeText, what: window.plainText(aboutAction.text) },
                // The action every Kirigami window has (AbstractApplicationWindow.qml): found
                // missing here by the keyboard path that compares the page with what is declared
                { keys: quitKeys.nativeText, what: window.plainText(window.quitAction.text) },
            ],
        },
        {
            title: i18ndc("emporium", "@title:group group of keyboard shortcuts", "In Lists and Pages"),
            rows: [
                { keys: i18ndc("emporium", "@info name of a key", "Tab"), what: i18ndc("emporium", "@info what a key does", "Go to the next button, field or list") },
                { keys: i18ndc("emporium", "@info names of two keys pressed together", "Shift+Tab"), what: i18ndc("emporium", "@info what a key does", "Go back to the previous one") },
                { keys: i18ndc("emporium", "@info name of the arrow keys", "Arrows"), what: i18ndc("emporium", "@info what a key does", "Move in a list or between the tiles of the Installed page") },
                { keys: i18ndc("emporium", "@info name of a key", "Enter"), what: i18ndc("emporium", "@info what a key does", "Open what is selected") },
                { keys: i18ndc("emporium", "@info name of a key", "Space"), what: i18ndc("emporium", "@info what a key does", "Press a button, tick a box, flip a switch") },
            ],
        },
        {
            // Lot 22, part A1 (SoukDialogKeys.qml)
            title: i18ndc("emporium", "@title:group group of keyboard shortcuts", "In Dialogs"),
            rows: [
                { keys: i18ndc("emporium", "@info name of a key", "Enter"), what: i18ndc("emporium", "@info what a key does", "Press the button that has the focus") },
                { keys: i18ndc("emporium", "@info name of a key", "Escape"), what: i18ndc("emporium", "@info what a key does", "Close the dialog and cancel") },
            ],
        },
    ]

    // Outside of the action, as in Discover since 6.6.3: a Shortcut object given as the shortcut
    // of the action broke its tooltip (KDE bug 516392). Discover also gives the action the text
    // of the key; not here, so that the key has one owner.
    Shortcut {
        id: refreshKey
        autoRepeat: false
        // "sequences", not "sequence" as in Discover: Refresh has two keys on Plasma, and Qt says
        // so in the log at each start when only one is taken
        sequences: [StandardKey.Refresh]
        onActivated: refreshAction.trigger()
    }
    Kirigami.Action {
        id: refreshAction
        readonly property Discover.DiscoverAction action: Discover.ResourcesModel.updateAction
        text: action.text
        icon.name: "view-refresh"
        onTriggered: action.trigger()
        enabled: action.enabled
        // Don't need to show this action on mobile since you can pull down
        // on the view to refresh, which is the common and expected behavior
        // on that platform - but is not possible on desktop
        visible: !Kirigami.Settings.isMobile
        tooltip: refreshKey.nativeText
    }

    Connections {
        target: app

        function onOpenApplicationInternal(app) {
            Navigation.clearStack()
            Navigation.openApplication(app)
        }

        function onListMimeInternal(mime)  {
            currentTopLevel = topBrowsingComp;
            Navigation.openApplicationMime(mime)
        }

        function onListCategoryInternal(cat)  {
            // Same page as a click on the category tile of Explore: the
            // category, with its sub-category chips, on top of Explore
            if (currentTopLevel === topBrowsingComp) {
                window.returnToTabRoot(topBrowsingComp);
            } else {
                currentTopLevel = topBrowsingComp;
            }
            window.pageStack.push(Qt.resolvedUrl("SoukCategoryPage.qml"), { category: cat });
        }

        function onOpenSearch(search) {
            Navigation.clearStack()
            Navigation.openApplicationList({ search })
        }

        function onOpenErrorPage(errorMessage, errorExplanation, buttonText, buttonIcon, buttonUrl) {
            Navigation.clearStack()
            console.warn(`Error: ${errorMessage}\n${errorExplanation}\nPlease visit ${buttonUrl}`)
            window.pageStack.push(errorPageComponent, { title: i18n("Error"), errorMessage, errorExplanation, buttonText, buttonIcon, buttonUrl })
        }

        function onUnableToFind(resid) {
            messagesSheet.addMessage(i18n("Unable to find resource: %1", resid));
            Navigation.openHome()
        }
    }

    Connections {
        target: Discover.ResourcesModel

        function onSwitchToUpdates() {
            window.currentTopLevel = topUpdateComp
        }
        function onPassiveMessage(message) {
            messagesSheet.addMessage(message);
        }
    }


    // The tabs sit in the header when they fit, in the footer otherwise.
    // They come back to the header only once there is some room to spare, so
    // that a window whose width is right at the limit does not flicker.
    // Same rule for the search field, folded into a button (compact header)
    // when it does not fit next to the tabs.
    property bool tabsInHeader: true
    property bool headerCompact: false
    readonly property real tabsHysteresis: Kirigami.Units.gridUnit * 2
    function placeTabs(): void {
        if (width < soukHeader.tabsMinimumWidth) {
            tabsInHeader = false;
        } else if (width >= soukHeader.tabsMinimumWidth + (tabsInHeader ? 0 : tabsHysteresis)) {
            tabsInHeader = true;
        }
        if (width < soukHeader.fullMinimumWidth) {
            headerCompact = true;
        } else if (width >= soukHeader.fullMinimumWidth + (headerCompact ? tabsHysteresis : 0)) {
            headerCompact = false;
        }
    }
    onWidthChanged: placeTabs()
    Connections {
        target: soukHeader
        function onTabsMinimumWidthChanged() {
            window.placeTabs();
        }
        function onFullMinimumWidthChanged() {
            window.placeTabs();
        }
    }

    // For tools/tests/interactions.qml
    readonly property alias showReviewsAction: showReviewsAction

    // Lot 22, part A: Return and Enter in the dialogs and the sheets, and where the keyboard
    // focus goes once they close. Also read by tools/tests/interactions.qml.
    readonly property SoukDialogKeys dialogKeys: SoukDialogKeys {
        appWindow: window
    }

    // A click on the tab of the page that is already shown goes back to the
    // top of that page (it used to do nothing when a category or an
    // application was open on it)
    function returnToTabRoot(component: string): void {
        if (currentTopLevel === component && pageStack.depth > 1) {
            pageStack.pop(pageStack.get(0));
        }
    }

    // The translation of Emporium when there is one (French), otherwise the
    // one of Discover, which exists in every language Discover has
    function ownOrUpstream(own: string, english: string, upstream: string): string {
        return own !== english ? own : upstream;
    }

    readonly property list<Kirigami.Action> tabActions: [
        featuredAction,
        installedAction,
        updateAction,
        plasmaAction,
    ]

    header: SoukHeader {
        id: soukHeader
        tabActions: window.tabActions
        // No "Refresh" entry: it is the refresh button of the Updates page
        // (same action, Discover.ResourcesModel.updateAction), and F5 anywhere.
        // "Show Reviews" moved to Preferences, with the preferred source
        menuActions: [preferencesAction, sourcesAction, shortcutsAction, aboutAction]
        showTabs: window.tabsInHeader
        compact: window.tabsInHeader && window.headerCompact
    }

    footer: SoukFooter {
        tabActions: window.tabActions
        showTabs: !window.tabsInHeader
    }

    Component {
        id: errorPageComponent
        Kirigami.Page {
            id: page
            property string errorMessage: ""
            property string errorExplanation: ""
            property string buttonText: ""
            property string buttonIcon: ""
            property string buttonUrl: ""
            readonly property bool isHome: true

            Kirigami.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - (Kirigami.Units.gridUnit * 2)
                visible: page.errorMessage !== ""
                type: Kirigami.PlaceholderMessage.Type.Actionable // All error messages must be actionable
                icon.name: "emblem-warning"
                text: page.errorMessage
                explanation: page.errorExplanation
                helpfulAction: Kirigami.Action {
                    icon.name: page.buttonIcon
                    text: page.buttonText
                    enabled: page.buttonText.length > 0 && page.buttonUrl.length > 0
                    onTriggered: {
                        Qt.openUrlExternally(page.buttonUrl)
                    }
                }
                onLinkActivated: link => Qt.openUrlExternally(link)
            }
        }
    }

    Component {
        id: proceedDialog
        Kirigami.OverlaySheet {
            id: sheet
            showCloseButton: false
            property QtObject transaction
            property alias description: descriptionLabel.text
            property bool acted: false

            // Emporium (lot 22, part A2): the sheet takes the keyboard. Without "focus", as in
            // Discover, the focus stayed on the button behind it: Tab never reached "Proceed"
            // and "Cancel", and Escape did not close it. It opens on "Cancel", never on
            // "Proceed": a key pressed a moment too late must not remove packages.
            focus: true
            onOpened: cancelButton.forceActiveFocus(Qt.PopupFocusReason)

            // No need to add our own ScrollView since OverlaySheet includes
            // one automatically.
            // But we do need to put the label into a Layout of some sort so we
            // can limit the width of the sheet.
            ColumnLayout {
                QQC2.Label {
                    id: descriptionLabel

                    Layout.fillWidth: true
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 20

                    textFormat: Text.StyledText
                    wrapMode: Text.WordWrap
                }
            }

            footer: RowLayout {

                Item { Layout.fillWidth : true }

                QQC2.Button {
                    text: i18n("Proceed")
                    icon.name: "dialog-ok"
                    onClicked: {
                        transaction.proceed()
                        sheet.acted = true
                        sheet.close()
                    }
                    Keys.onEnterPressed: clicked()
                    Keys.onReturnPressed: clicked()
                }

                QQC2.Button {
                    id: cancelButton
                    Layout.alignment: Qt.AlignRight
                    text: i18n("Cancel")
                    icon.name: "dialog-cancel"
                    onClicked: {
                        transaction.cancel()
                        sheet.acted = true
                        sheet.close()
                    }
                    Keys.onEscapePressed: clicked()
                }
            }

            onVisibleChanged: if(!visible) {
                sheet.destroy(1000)
                if (!sheet.acted) {
                    transaction.cancel()
                }
            }
        }
    }

    Component {
        id: distroErrorMessageDialog
        Kirigami.OverlaySheet {
            id: sheet
            property alias message: messageLabel.text

            // Emporium (lot 22, part A2): the sheet takes the keyboard, so that Escape closes it
            // and Tab reaches its link
            focus: true

            // No need to add our own ScrollView since OverlaySheet includes
            // one automatically.
            // But we do need to put the label into a Layout of some sort so we
            // can limit the width of the sheet.
            ColumnLayout {
                spacing: Kirigami.Units.largeSpacing

                QQC2.Label {
                    id: messageLabel

                    Layout.fillWidth: true
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 20

                    textFormat: Text.StyledText
                    wrapMode: Text.WordWrap
                }

                Kirigami.UrlButton {
                    Layout.fillWidth: true
                    // Emporium (lot 22): "distroName" is a property. Discover calls it as a function
                    // (DiscoverWindow.qml), which fails: the link had no text.
                    text: i18nc("@info %1 is the name of the operating system", "Report this issue to %1", Discover.ResourcesModel.distroName)
                    url: Discover.ResourcesModel.distroBugReportUrl()
                }
            }

            onVisibleChanged: if (!visible) {
                sheet.destroy(1000)
            }
        }
    }

    // Lot 16 (V1 audit, V1-CPP-12): a task that was not started, and why (Transaction::refused,
    // RemovalBlockers.h): the removal of an application that another installed package
    // requires. Not an error of an update nor a defect to report: one sentence and a button to
    // close it. The names in the sentence come from PackageKit and the catalogs: plain text.
    Component {
        id: refusedDialogComponent

        Kirigami.Dialog {
            id: refusedDialog

            property string explanation

            objectName: "refusedDialog"
            padding: Kirigami.Units.largeSpacing
            preferredWidth: Kirigami.Units.gridUnit * 22
            standardButtons: Kirigami.Dialog.Close

            QQC2.Label {
                objectName: "refusedExplanation"
                text: refusedDialog.explanation
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
            }

            // The keyboard closes it at once: Escape, or Space on its only button
            onOpened: standardButton(Kirigami.Dialog.Close)?.forceActiveFocus(Qt.PopupFocusReason)
            onClosed: destroy()
        }
    }

    Kirigami.Dialog {
        id: messagesSheet

        padding: Kirigami.Units.largeSpacing
        property bool showTechnicalDetails: false

        function addMessage(message: string) {
            messages.append({message});
            app.restore();
        }

        title: messagesSheet.showTechnicalDetails ? (messages.count > 1 ? i18n("Error %1 of %2", messagesSheetView.currentIndex + 1, messages.count) : i18n("Error")) : i18n("Update Issue")

        // No need to add our own ScrollView since OverlaySheet includes
        // one automatically.
        // But we do need to put the label into a Layout of some sort so we
        // can limit the width of the sheet.
        ColumnLayout {
            QQC2.Label {
                id: friendlyMessage
                visible: !messagesSheet.showTechnicalDetails
                Layout.fillWidth: true
                text: i18n("There was an issue during the update or installation process. Please try again later.")
                wrapMode: Text.WordWrap
            }

            StackLayout {
                id: messagesSheetView
                visible: messagesSheet.showTechnicalDetails
                Layout.fillWidth: true
                Layout.bottomMargin: Kirigami.Units.gridUnit

                Repeater {
                    // roles: {
                    //   message: string
                    // }
                    model: ListModel {
                        id: messages

                        onCountChanged: {
                            messagesSheet.visible = (count > 0);
                            if (count > 0 && messagesSheetView.currentIndex === -1) {
                                messagesSheetView.currentIndex = 0;
                            }
                        }
                    }

                    delegate: QQC2.Label {
                        required property string message
                        text: message
                        textFormat: Text.StyledText
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
        customFooterActions: [
            Kirigami.Action {
                text: i18nc("@action:button", "Show Previous")
                icon.name: "go-previous"
                visible: messagesSheet.showTechnicalDetails && messages.count > 1
                enabled: visible && messagesSheetView.currentIndex > 0
                onTriggered: {
                    if (messagesSheetView.currentIndex > 0) {
                        messagesSheetView.currentIndex--;
                    }
                }
            },
            Kirigami.Action {
                text: i18nc("@action:button", "Show Next")
                icon.name: "go-next"
                visible: messagesSheet.showTechnicalDetails && messages.count > 1
                enabled: visible && messagesSheetView.currentIndex < messages.count - 1
                onTriggered: {
                    if (messagesSheetView.currentIndex < messages.count) {
                        messagesSheetView.currentIndex++;
                    }
                }
            },
            Kirigami.Action {
                visible: !messagesSheet.showTechnicalDetails
                text: i18n("See Technical Details")
                icon.name: "view-process-system"
                onTriggered: {
                    messagesSheet.showTechnicalDetails = true;
                }
            },
            Kirigami.Action {
                visible: messagesSheet.showTechnicalDetails
                text: i18n("Copy to Clipboard")
                icon.name: "edit-copy"
                onTriggered: {
                    app.copyTextToClipboard(messages.get(messagesSheetView.currentIndex).message);
                }
            }
        ]

        onVisibleChanged: if (!visible) {
            messagesSheetView.currentIndex = -1;
            messages.clear();
            messagesSheet.showTechnicalDetails = false;
        }
    }

    Instantiator {
        model: Discover.TransactionModel

        delegate: Connections {
            required property Discover.Transaction transaction

            target: transaction

            function onProceedRequest(title, description) {
                const dialog = proceedDialog.createObject(window, { transaction, title, description })
                dialog.open()
                app.restore()
            }

            function onPassiveMessage(message) {
                messagesSheet.addMessage(message);
            }

            function onRefused(title, explanation) {
                // The title holds the name of the application, from a catalogue: SoukText.qml
                refusedDialogComponent.createObject(window, { title: SoukText.inAutoText(title), explanation }).open();
                app.restore();
            }

            function onDistroErrorMessage(message, actions) {
                // Emporium (lot 22): without "transaction", which this sheet has no property for
                // (Discover gives it, and the log said "Setting initial properties failed")
                const dialog = distroErrorMessageDialog.createObject(window, { title: i18n("Error"), message })
                dialog.open()
                app.restore()
            }

            function onWebflowStarted(url) {
                const component = Qt.createComponent("WebflowDialog.qml");
                if (component.status === Component.Error) {
                    Qt.openUrlExternally(url);
                    console.error("Webflow Error", component.errorString())
                } else if (component.status === Component.Ready) {
                    const sheet = component.createObject(window, { transaction, url });
                    sheet.open()
                }
                component.destroy();
            }
        }
    }

    DiscoverApp.PowerManagementInterface {
        reason: Discover.TransactionModel.mainTransactionText
        preventSleep: Discover.TransactionModel.count > 0
    }

    contextDrawer: Kirigami.ContextDrawer {}

    // Upstream pages call window.globalDrawer.*; the stub forwards to the header.
    globalDrawer: SoukDrawerStub {
        searchHeader: soukHeader
    }

    onCurrentTopLevelChanged: {
        pageStack.clear();
        if (currentTopLevel) {
            const pageUrl = globalPool.loadPage(currentTopLevel);
            pageStack.push(pageUrl);
        }
        globalDrawer.forceSearchFieldFocus();
    }

    DiscoverApp.UnityLauncher {
        launcherId: "io.github.vertours.Emporium.desktop"
        progressVisible: Discover.TransactionModel.count > 0
        progress: Discover.TransactionModel.progress
    }
}
