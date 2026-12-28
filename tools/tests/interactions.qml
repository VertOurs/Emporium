/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtTest
import org.kde.discover as Discover
import org.kde.discover.app as DiscoverApp
import org.kde.discover.qml as DiscoverQml
import org.kde.kirigami as Kirigami

/*
 * Keyboard paths of the interface of Emporium, on the dummy backend.
 * Run by tools/check.sh through "emporium --test", which sets appRoot to
 * the main window. Every key is a real key event sent to the window.
 *
 * Each step runs, then the next one runs "wait" milliseconds later (the
 * interface works with queued signals and animations). A step that throws
 * fails its test; a step that returns "again" runs once more after the pause. The log ends with "interactions: N passed, M failed".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property int settle: 700
    property real widthBefore: 0
    property real heightBefore: 0
    property int toUpdateBefore: 0
    property Item indicator: null
    property Item inlineMessage: null
    property var installedTypes: []
    property var otherResource: null
    property url bannerApplication
    property Item pageBefore: null
    property bool wasInstalled: false
    property Item switchRow: null
    property int switchAsked: 0
    // The categories of the dummy backend are translated ("factice 2.1" in
    // French): the chips and the page show the translated name
    readonly property string subCategory: i18ndc("libdiscover", "Category", "dummy 2.1")

    // --- helpers -------------------------------------------------------------

    Item {
        // Inside the window, so that the key events go to it
        parent: root.appRoot?.contentItem ?? null

        TestEvent {
            id: events
        }
    }

    function key(code: int, modifiers = Qt.NoModifier): void {
        if (!events.keyClick(code, modifiers, -1)) {
            throw new Error("the key event was not sent");
        }
    }

    function type(text: string): void {
        for (const character of text) {
            if (!events.keyClickChar(character, Qt.NoModifier, -1)) {
                throw new Error("the character was not sent");
            }
        }
    }

    function verify(condition: bool, what: string): void {
        if (!condition) {
            throw new Error(what);
        }
    }

    function compare(actual: var, expected: var, what: string): void {
        if (actual !== expected) {
            throw new Error(`${what}: got "${actual}", expected "${expected}"`);
        }
    }

    function typeName(object: QtObject): string {
        return object ? object.toString().replace(/_QMLTYPE_.*|\(.*/, "") : "null";
    }

    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    readonly property Item searchField: appRoot ? findItem(appRoot.header, item => item.objectName === "searchField") : null

    // The rows of a list of applications that are on screen, whole or in part
    function visibleRows(): var {
        return findItems(page, item => typeName(item) === "ApplicationDelegate" && item.visible).filter(row => {
            const top = row.mapToItem(page, 0, 0).y;
            return top + row.height > 0 && top < page.height;
        });
    }

    // Lot 16, point 2: every text on screen that holds the tag of the application of
    // DummyMarkup.h is shown as it is written (Text.PlainText, 0 for a Text and for a TextEdit),
    // and there are at least "minimum" of them. A text that guesses its format, or that is rich,
    // must not hold the tag: where the name enters a rich text, it is escaped. The whole window
    // is looked at, with its dialogs.
    // Everything the window shows: its header, its pages, its footer, and its dialogs and
    // sheets (the overlay, which is not a child of the content)
    function findEverywhere(accept: var): var {
        const found = [];
        for (const part of [appRoot.header, appRoot.contentItem, appRoot.footer, appRoot.overlay]) {
            findItems(part, accept, found);
        }
        return found;
    }

    function refusedExplanation(): Item {
        return findEverywhere(item => item.objectName === "refusedExplanation" && item.visible)[0] ?? null;
    }

    // Lot 21, "What's New": sources of notes that answer as a backend does (a call that emits
    // the signal before it returns), or never, as a package without metadata
    component NotesSource: QtObject {
        signal changelogFetched(changelog: string)

        property string notes: ""
        property bool answers: true
        property int asked: 0

        function fetchChangelog(): void {
            asked++;
            if (answers) {
                changelogFetched(notes);
            }
        }
    }
    NotesSource {
        id: firstSource
    }
    NotesSource {
        id: secondSource
    }
    NotesSource {
        id: silentSource
        answers: false
    }
    property Item whatsNew: null
    property int askedBefore: 0
    // The notes one sees on the page of the application, "" when there is no section
    function notesShown(): string {
        const label = findItem(page, item => item.objectName === "applicationChangelog");
        verify(label !== null, "the page has the label of \"What's New\"");
        const title = findItem(page, item => item.objectName === "applicationChangelogTitle");
        verify(label.visible === (title?.visible ?? label.visible), "the title and the notes show together");
        return label.visible && label.height > 0 ? label.text : "";
    }

    property var markupResource: null
    property int markupRow: -1
    property var removedSources: []
    // The sources backend of the dummy backend: Discover.SourcesModel no longer lists it once
    // it has no source
    property var sourcesBackend: null
    function shownAsWritten(where: string, minimum: int): void {
        const texts = findEverywhere(item => item.visible && item.textFormat !== undefined && typeof item.text === "string" && item.text.includes("<img"));
        const describe = item => {
            const around = [];
            for (let ancestor = item.parent; ancestor && around.length < 4; ancestor = ancestor.parent) {
                around.push(typeName(ancestor) + (ancestor.objectName ? " " + ancestor.objectName : ""));
            }
            return `${typeName(item)}${item.objectName ? " " + item.objectName : ""} (format ${item.textFormat}) in ${around.join(" < ")}`;
        };
        const rich = texts.filter(item => item.textFormat !== Text.PlainText);
        verify(rich.length === 0, `${where}: ${rich.length} of ${texts.length} texts that hold the tag do not show it as it is written: ${rich.map(describe).join("; ")}`);
        verify(texts.length >= minimum, `${where}: ${texts.length} texts hold the tag, at least ${minimum} expected`);
    }

    // The row of the Installed list an item is in
    function rowOf(item: Item): Item {
        let row = item;
        while (row && typeName(row) !== "SoukInstalledDelegate") {
            row = row.parent;
        }
        return row;
    }

    // Names of the installed resources of the dummy backend
    property var installedBefore: []
    function installedNames(): var {
        const names = [];
        const model = page.model;
        for (let row = 0; row < model.rowCount(); row++) {
            const application = model.data(model.index(row, 0), Discover.ResourcesProxyModel.ApplicationRole);
            if (application.isInstalled) {
                names.push(application.name);
            }
        }
        return names;
    }

    // Depth-first search among the visual children of an item
    function findItem(item: Item, accept: var): Item {
        if (!item) {
            return null;
        }
        if (accept(item)) {
            return item;
        }
        for (const child of item.children) {
            const found = findItem(child, accept);
            if (found) {
                return found;
            }
        }
        return null;
    }

    function findItems(item: Item, accept: var, found = []): var {
        if (item) {
            if (accept(item)) {
                found.push(item);
            }
            for (const child of item.children) {
                findItems(child, accept, found);
            }
        }
        return found;
    }

    // The shortcuts the program declares: the actions of the window and of its header that have
    // one, and their Shortcut objects. Only what Emporium declares: its window, its header and
    // its footer, not the insides of Kirigami.
    function declaredShortcuts(): var {
        const found = [];
        const add = keys => {
            if (keys && keys.length > 0 && !found.includes(keys)) {
                found.push(keys);
            }
        };
        const read = object => {
            if (!object) {
                return;
            }
            if (object.nativeText !== undefined && object.sequences !== undefined) {
                // a Shortcut
                add(object.nativeText);
            } else if (object.shortcut !== undefined && object.shortcut !== null) {
                // an action: a key sequence written as text, or a Shortcut of its own
                const keys = object.shortcut;
                add(typeof keys === "string" ? keys : (keys.nativeText ?? ""));
            }
        };
        // What a window or a control declares goes to its "contentData"; an item, to its "data"
        for (const owner of [appRoot, appRoot.header, appRoot.footer]) {
            for (const list of [owner?.contentData, owner?.data, owner?.resources]) {
                for (const object of list ?? []) {
                    read(object);
                }
            }
        }
        for (const action of [...Array.from(appRoot.header.menuActions), ...Array.from(appRoot.tabActions)]) {
            read(action);
        }
        return found;
    }

    function search(text: string): void {
        key(Qt.Key_F, Qt.ControlModifier);
        verify(searchField.activeFocus, "Ctrl+F gives the focus to the search field");
        key(Qt.Key_A, Qt.ControlModifier);
        key(Qt.Key_Delete);
        type(text);
        key(Qt.Key_Return);
    }

    // --- lot 22, part A: the keyboard in the dialogs --------------------------------------

    // What had the focus before a dialog opened
    property Item opener: null
    // The name of a page, put back at the end of a path that changes it
    property string pageName: ""
    // The resource and the task of the question "Proceed / Cancel": every change of state of
    // the resource (the dummy backend changes it once per task that goes to its end) and every
    // status of the task
    property var watchedResource: null
    property int stateChanges: 0
    Connections {
        target: root.watchedResource
        function onStateChanged() {
            root.stateChanges++;
        }
    }
    property var watchedTask: null
    property var taskStatuses: []
    Connections {
        target: root.watchedTask
        function onStatusChanged(status) {
            root.taskStatuses.push(status);
        }
    }

    function inOverlay(item: Item): bool {
        for (let ancestor = item; ancestor; ancestor = ancestor.parent) {
            if (ancestor === appRoot.overlay) {
                return true;
            }
        }
        return false;
    }

    function inPage(item: Item): bool {
        for (let ancestor = item; ancestor; ancestor = ancestor.parent) {
            if (ancestor === page) {
                return true;
            }
        }
        return false;
    }

    // The text of the button that has the focus, "" when the focus is not on a button
    function focusedButton(): string {
        const focused = appRoot.activeFocusItem;
        return focused && typeName(focused).includes("Button") ? (focused.text ?? "").replace("&", "") : "";
    }

    // Press Tab until the button of the open dialog with this text has the focus. A dialog keeps
    // Tab inside: the focus must never leave it.
    function tabToDialogButton(text: string): bool {
        for (let presses = 0; presses < 12; presses++) {
            if (inOverlay(appRoot.activeFocusItem) && focusedButton() === text) {
                return true;
            }
            key(Qt.Key_Tab);
            verify(inOverlay(appRoot.activeFocusItem), `Tab stays in the dialog (press ${presses + 1}): the focus is on ${typeName(appRoot.activeFocusItem)}`);
        }
        return false;
    }

    // Return, or the Enter key of the keypad
    function pressReturnOrEnter(which: string): void {
        if (which === "Enter") {
            key(Qt.Key_Enter, Qt.KeypadModifier);
        } else {
            key(Qt.Key_Return);
        }
    }

    // The focus is back on what opened the dialog, with its frame
    function verifyFocusBack(target: Item, what: string): void {
        const focused = appRoot.activeFocusItem;
        verify(focused === target, `${what}: the focus is back on what opened the dialog: it is on ${typeName(focused)} ${focused?.objectName ?? ""}`);
        verify(focused.visualFocus === true, `${what}: with its focus frame`);
        // Lot 22: nothing is kept of a dialog that is closed
        verify(appRoot.dialogKeys.dialogItem === null && appRoot.dialogKeys.closingItem === null && !appRoot.dialogKeys.returning,
               `${what}: nothing is kept of the dialog`);
    }

    // How many dialogs or sheets (the children of the overlay) show a text that holds this one
    function sheetsWith(text: string): int {
        return Array.from(appRoot.overlay.children).filter(sheet => sheet.visible
            && findItem(sheet, item => item.visible && typeof item.text === "string" && item.text.includes(text)) !== null).length;
    }

    // A text that shows in a dialog or a sheet
    function dialogText(text: string): Item {
        return findItem(appRoot.overlay, item => item.visible && item.text === text);
    }

    // The steps of "Sources: the dialog \"Add Source\"": the dialog is opened with Space, an
    // address is typed, and the button "text" is pressed with the key "which"
    function addSourceSteps(text: string, which: string): var {
        return [
            () => {
                verify(tabTo("addFlatpakRepo"), "Tab reaches \"Add Source\"");
                root.opener = appRoot.activeFocusItem;
                key(Qt.Key_Space);
            },
            () => {
                const field = findItem(appRoot.overlay, item => item.objectName === "flatpakRepoAddress");
                verify(field !== null && field.visible && field.activeFocus, "the dialog shows, the focus in its field");
                type("my-project");
                verify(tabToDialogButton(text), `Tab reaches "${text}"`);
                pressReturnOrEnter(which);
            },
            () => {
                verify(findItem(appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible) === null, `${which} on "${text}" closed the dialog`);
                const listed = findItem(page, item => item.objectName === "source-my-project" && item.visible) !== null;
                compare(listed, text === "Add", `${which} on "${text}": the repository is listed`);
                verifyFocusBack(root.opener, `${which} on "${text}"`);
                if (listed) {
                    Discover.SourcesModel.sources[0].removeSource("my-project");
                }
            },
        ];
    }

    // --- lot 22, part C: colours ---------------------------------------------------------

    // WCAG 2: relative luminance and contrast of two colours
    function luminance(colour: color): real {
        const linear = value => value <= 0.03928 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4);
        return 0.2126 * linear(colour.r) + 0.7152 * linear(colour.g) + 0.0722 * linear(colour.b);
    }
    function contrast(first: color, second: color): real {
        const one = luminance(first);
        const two = luminance(second);
        return (Math.max(one, two) + 0.05) / (Math.min(one, two) + 0.05);
    }

    // The texts a row, a card or a tile draws on its own surface (not those of its badge nor of
    // its button, which have a surface of their own), each with its contrast on that surface:
    // the colour of a text that is not opaque is mixed with the surface first
    function textsOn(owner: Item): var {
        const surface = owner.background.color;
        const inside = item => {
            for (let ancestor = item.parent; ancestor && ancestor !== owner; ancestor = ancestor.parent) {
                const type = typeName(ancestor);
                if (type === "SoukSourceBadge" || type.includes("Button")) {
                    return false;
                }
            }
            return true;
        };
        return findItems(owner, item => item !== owner && item.visible && item.enabled && typeof item.text === "string" && item.text.length > 0
                                        && item.color !== undefined && item.textFormat !== undefined && inside(item)).map(item => {
            const drawn = Qt.rgba(item.color.r * item.opacity + surface.r * (1 - item.opacity),
                                  item.color.g * item.opacity + surface.g * (1 - item.opacity),
                                  item.color.b * item.opacity + surface.b * (1 - item.opacity), 1);
            return { text: item.text, opacity: item.opacity, contrast: contrast(drawn, surface) };
        });
    }

    // Every text of the rows, cards or tiles of this type that the page shows can be read
    // (4.5 to 1, WCAG 2), and some of them come second (lighter than the text)
    function verifyReadable(type: string, where: string): void {
        const owners = findItems(page, item => typeName(item) === type && item.visible);
        verify(owners.length > 0, `${where}: the page shows some`);
        let second = 0;
        for (const owner of owners) {
            const texts = textsOn(owner);
            verify(texts.length >= 2, `${where}: a name and a second line: ${texts.length} texts`);
            const weak = texts.filter(entry => entry.contrast < 4.5);
            verify(weak.length === 0, `${where}: texts under 4.5 to 1: ${weak.map(entry => `"${entry.text}" ${entry.contrast.toFixed(2)}`).join(", ")}`);
            second += texts.filter(entry => entry.opacity < 1).length;
        }
        verify(second > 0, `${where}: some texts come second (lighter than the text)`);
    }

    property Item plateParent: null
    property var plates: []
    // A plate as the pages make it, on a surface with these colours, for an application that
    // is a font or not
    function makePlate(background: string, text: string, font: bool): var {
        const component = Qt.createComponent("qrc:/qt/qml/org/kde/discover/qml/SoukIconPlate.qml");
        verify(component.status === Component.Ready, `the plate loads: ${component.errorString()}`);
        const surface = Qt.createQmlObject(`import QtQuick; import org.kde.kirigami as Kirigami; Item { width: 48; height: 48; Kirigami.Theme.inherit: false; Kirigami.Theme.backgroundColor: "${background}"; Kirigami.Theme.textColor: "${text}" }`, appRoot.contentItem);
        root.plates.push(surface);
        return component.createObject(surface, { application: { hasCategory: category => font && category === "Fonts" } });
    }

    // --- tests ---------------------------------------------------------------

    readonly property var tests: [
        {
            name: "Alt+I and Alt+E switch tabs at every press (CODE-04)",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topBrowsingComp,
                () => key(Qt.Key_I, Qt.AltModifier),
                () => compare(appRoot.currentTopLevel, appRoot.topInstalledComp, "after the 1st Alt+I"),
                () => key(Qt.Key_E, Qt.AltModifier),
                () => compare(appRoot.currentTopLevel, appRoot.topBrowsingComp, "after the 1st Alt+E"),
                () => key(Qt.Key_I, Qt.AltModifier),
                () => compare(appRoot.currentTopLevel, appRoot.topInstalledComp, "after the 2nd Alt+I"),
                () => key(Qt.Key_E, Qt.AltModifier),
                () => compare(appRoot.currentTopLevel, appRoot.topBrowsingComp, "after the 2nd Alt+E"),
                () => key(Qt.Key_U, Qt.AltModifier),
                () => compare(appRoot.currentTopLevel, appRoot.topUpdateComp, "after Alt+U"),
                () => {
                    // Four presses in a row: with two shortcuts registered for the
                    // same keys, Qt serves them in turn and every other press is lost
                    root.installedTriggers = 0;
                    for (let presses = 0; presses < 4; presses++) {
                        key(Qt.Key_I, Qt.AltModifier);
                    }
                },
                () => compare(root.installedTriggers, 4, "times the Installed tab was triggered by 4 presses of Alt+I"),
            ],
        },
        {
            // Lot 12 (owner, 2026-12-12): the categories come first on the Explore page
            name: "Explore: the categories are above the selection and Tab reaches them first; a card of the selection opens its application with Tab and Return",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topBrowsingComp,
                () => {
                    const selection = findItem(page, item => typeName(item) === "SoukSelection");
                    verify(selection !== null && selection.visible, "the selection is shown");
                    verify(selection.found >= 4, "applications of the selection were found");
                    // Lot 16, point 4 (V1-UI-02): the list of tools/check.sh also names
                    // dummy://techie1, which is no application (a "System" resource, as a package of
                    // the distribution that no catalogue describes): it makes no card
                    const cards = findItems(page, item => typeName(item) === "SoukAppCard" && item.visible);
                    compare(cards.length, selection.found, "as many cards as applications found");
                    verify(cards.every(shown => shown.application.type === Discover.AbstractResource.Application),
                           "every card is an application: " + cards.filter(shown => shown.application.type !== Discover.AbstractResource.Application).map(shown => shown.application.name).join(", "));
                    verify(selection.selection.includes("dummy://techie1"), "the selection names a resource that is no application: " + selection.selection.join(" "));
                    // Lot 16, point 6 (V1-UI-04): the sign of loading is for an empty selection whose
                    // sources still search; here they answered
                    const loading = findItem(page, item => item.objectName === "selectionLoading");
                    verify(loading !== null && !loading.visible && !page.selectionLoading, "no sign of loading once the selection is there");
                    compare(selection.searching, 0, "no entry still searches");
                    const categories = findItem(page, item => typeName(item) === "SoukTileGrid");
                    verify(categories !== null && categories.visible, "the category tiles are shown");
                    verify(categories.mapToItem(page, 0, 0).y < selection.mapToItem(page, 0, 0).y, "the categories are above the selection");
                    key(Qt.Key_F, Qt.ControlModifier);
                    let card = null;
                    let tilesBefore = 0;
                    for (let presses = 0; presses < 60 && !card; presses++) {
                        key(Qt.Key_Tab);
                        if (typeName(appRoot.activeFocusItem) === "SoukCategoryTile") {
                            tilesBefore++;
                        }
                        if (typeName(appRoot.activeFocusItem) === "SoukAppCard") {
                            card = appRoot.activeFocusItem;
                        }
                    }
                    verify(card !== null, "Tab reaches a card of the selection");
                    verify(tilesBefore > 0, "after the category tiles: " + tilesBefore);
                    key(Qt.Key_Return);
                },
                () => compare(typeName(page), "SoukApplicationPage", "page opened by Return on a card"),
                () => appRoot.currentTopLevel = appRoot.topInstalledComp,
            ],
        },
        {
            // Lot 16 (found by the real scenarios run on the build that counts the lines, 22 Dec.
            // 2026): an entry of the selection counts its rows a moment after they came
            // (Qt.callLater). When the entry went away in between (the list of the selection
            // changed, as when a source is added), that count still ran, read the grid from a
            // scope that no longer had it, and wrote "TypeError: Cannot read property 'found' of
            // undefined" in the log. tools/check.sh reads the log of these paths and fails on
            // that line; the path itself checks that the count is right afterwards.
            name: "Explore: a selection replaced while its entries count their rows leaves no error and the right count",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topBrowsingComp,
                () => {
                    const selection = findItem(page, item => typeName(item) === "SoukSelection");
                    verify(selection !== null && selection.found >= 4, "applications of the selection were found");
                    root.selectionFound = selection.found;
                    const list = Array.from(selection.selection);
                    const entries = findItems(selection, item => item.shownIndex !== undefined);
                    compare(entries.length, list.length, "one entry per line of the selection");
                    // In one turn: the rows of every entry go away, which asks each entry for a
                    // new count, and the list changes, which takes the entries away before
                    // they counted
                    for (const entry of entries) {
                        entry.model = null;
                    }
                    selection.selection = [];
                    selection.selection = list;
                },
                () => {
                    const selection = findItem(page, item => typeName(item) === "SoukSelection");
                    if (selection.searching > 0 || selection.found < root.selectionFound) {
                        return "again";
                    }
                    compare(selection.found, root.selectionFound, "applications found once the list is back");
                    compare(findItems(page, item => typeName(item) === "SoukAppCard" && item.visible).length, root.selectionFound, "cards shown");
                },
                () => appRoot.currentTopLevel = appRoot.topInstalledComp,
            ],
        },
        {
            name: "Installed is in sections by type; Down goes from one section to the next",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topInstalledComp,
                () => {
                    compare(typeName(page), "SoukInstalledPage", "page of the installed applications");
                    verify(page.model.grouped, "the model is sorted by type first");
                    const view = page.flickable;
                    compare(view.section.property, "type", "the list has sections by type");
                    const types = [];
                    for (let row = 0; row < view.count; row++) {
                        types.push(page.model.data(page.model.index(row, 0), Discover.ResourcesProxyModel.TypeRole));
                    }
                    verify(new Set(types).size >= 2, "the dummy backend has installed resources of several types: " + types.join(","));
                    verify(types.every((type, row) => row === 0 || types[row - 1] <= type), "each section is in one piece: " + types.join(","));
                    root.installedTypes = types;
                    view.forceActiveFocus(Qt.TabFocusReason);
                    view.currentIndex = 0;
                    for (let presses = 0; presses < types.length && types[view.currentIndex] === types[0]; presses++) {
                        key(Qt.Key_Down);
                    }
                },
                () => verify(root.installedTypes[page.flickable.currentIndex] !== root.installedTypes[0], "Down reached the next section"),
            ],
        },
        {
            name: "Alt+P opens the Plasma page, with the add-on tiles",
            steps: [
                () => key(Qt.Key_P, Qt.AltModifier),
                () => {
                    compare(appRoot.currentTopLevel, appRoot.topPlasmaComp, "top-level page after Alt+P");
                    compare(typeName(page), "SoukPlasmaPage", "page after Alt+P");
                },
            ],
        },
        {
            name: "Reviews are off by default; Ctrl+Shift+, opens Preferences, whose switch turns them on and off",
            steps: [
                () => {
                    verify(!appRoot.showReviewsAction.checked, "reviews are off on a new configuration");
                    key(Qt.Key_Comma, Qt.ControlModifier | Qt.ShiftModifier);
                },
                () => {
                    compare(typeName(page), "SoukPreferencesPage", "page opened by Ctrl+Shift+,");
                    verify(page.generalTab, "the Preferences section");
                    let reviews = null;
                    for (let presses = 0; presses < 20 && !reviews; presses++) {
                        key(Qt.Key_Tab);
                        if (appRoot.activeFocusItem?.objectName === "showReviewsSwitch") {
                            reviews = appRoot.activeFocusItem;
                        }
                    }
                    verify(reviews !== null, "Tab reaches the switch of the reviews");
                    key(Qt.Key_Space);
                },
                () => {
                    verify(appRoot.showReviewsAction.checked, "Space turned the reviews on");
                    app.openApplication("dummy://dummy.1");
                },
                () => {
                    compare(page.showReviews, true, "the application page shows the reviews");
                    appRoot.showReviewsAction.trigger();
                },
                () => {
                    verify(!appRoot.showReviewsAction.checked, "and off again");
                    compare(page.showReviews, false, "the application page hides them");
                },
            ],
        },
        {
            name: "--category opens the category page with its chips (RUN-07)",
            steps: [
                () => app.openCategory("dummy with stuff"),
                () => {
                    compare(typeName(page), "SoukCategoryPage", "page opened by app.openCategory");
                    compare(appRoot.pageStack.depth, 2, "the category is on top of Explore");
                    compare(appRoot.currentTopLevel, appRoot.topBrowsingComp, "the Explore tab is the current one");
                    verify(findItem(page, item => typeName(item) === "Chip" && item.text === root.subCategory) !== null, "the chip of the sub-category is there");
                },
            ],
        },
        {
            name: "A chip keeps the search of the category (RUN-03)",
            steps: [
                () => search("dummy"),
                () => compare(page.search, "dummy", "search of the category page"),
                () => {
                    // Tab order of the page: header, toolbar, list, chips. From the search
                    // field the chips are therefore one Shift+Tab away, or a few Tab presses.
                    key(Qt.Key_F, Qt.ControlModifier);
                    let reached = false;
                    for (let presses = 0; presses < 12 && !reached; presses++) {
                        key(Qt.Key_Tab);
                        const focused = appRoot.activeFocusItem;
                        reached = typeName(focused) === "Chip" && focused.text === root.subCategory;
                    }
                    verify(reached, "Tab reaches the chip of the sub-category");
                    key(Qt.Key_F, Qt.ControlModifier);
                    key(Qt.Key_Backtab, Qt.ShiftModifier);
                    verify(typeName(appRoot.activeFocusItem) === "Chip", "Shift+Tab from the search field reaches a chip");
                    key(Qt.Key_Return);
                },
                () => {
                    compare(typeName(page), "SoukCategoryPage", "page opened by the chip");
                    compare(page.name, root.subCategory, "category opened by the chip");
                    compare(page.search, "dummy", "search kept by the chip");
                    compare(searchField.text, "dummy", "text of the search field");
                },
            ],
        },
        {
            name: "The current tab goes back to the top of its page (RUN-04)",
            steps: [
                () => verify(appRoot.pageStack.depth > 1, "pages are stacked on Explore"),
                () => key(Qt.Key_E, Qt.AltModifier),
                () => {
                    compare(appRoot.pageStack.depth, 1, "depth of the stack after Alt+E");
                    compare(typeName(page), "SoukBrowsingPage", "page after Alt+E");
                },
            ],
        },
        {
            name: "A search typed from an application page opened from a list is kept (RUN-02)",
            steps: [
                () => search("dummy"),
                () => {
                    compare(typeName(page), "ApplicationsListPage", "page of the results");
                    verify(page.count > 0, "the search has results");
                    const first = findItem(page, item => typeName(item) === "ApplicationDelegate");
                    verify(first !== null, "a result is shown");
                    first.forceActiveFocus(Qt.TabFocusReason);
                    key(Qt.Key_Return);
                },
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page opened by Return on a result");
                    compare(appRoot.pageStack.depth, 2, "the application is on top of the list");
                    search("dummy 4");
                },
                () => {
                    compare(typeName(page), "ApplicationsListPage", "page after the second search");
                    compare(page.search, "dummy 4", "search of the list");
                    compare(searchField.text, "dummy 4", "text of the search field");
                    verify(page.count > 0, "the second search has results");
                },
            ],
        },
        {
            // Lot 13, point 7 (owner, 2026-12-15): the rows of the results stretched to the edge
            // of the window
            name: "Search: on a wide window the rows of the results keep a maximal width and are centred; on a narrow one they take the width",
            steps: [
                () => {
                    root.widthBefore = appRoot.width;
                    appRoot.width = 1900;
                    search("dummy");
                },
                () => {
                    compare(typeName(page), "ApplicationsListPage", "the results");
                    // Every row on screen, not only the first one: the first fix only centred the
                    // current row (seen on docs/screenshots/search-light.png). What is measured is
                    // the card that is drawn, the background of the row.
                    const rows = root.visibleRows();
                    verify(rows.length >= 3, `several rows of the results are on screen: ${rows.length}`);
                    verify(page.maximumRowWidth > 0 && page.maximumRowWidth < page.width, "the page has a maximal width for its rows, less than the width of this window");
                    for (const row of rows) {
                        const card = row.background;
                        verify(card.width <= page.maximumRowWidth, `the row of ${row.application.name} is not wider than the maximal width of the page: ${card.width} for ${page.maximumRowWidth}`);
                        const middle = card.mapToItem(page, 0, 0).x + card.width / 2;
                        verify(Math.abs(middle - page.width / 2) <= 16, `and it is centred: its middle is at ${middle} of ${page.width}`);
                    }
                    appRoot.width = 500;
                },
                () => {
                    const rows = root.visibleRows();
                    verify(rows.length >= 1, "a row of the results");
                    for (const row of rows) {
                        verify(row.background.width >= page.width - 80, `on a narrow window the row of ${row.application.name} takes the width: ${row.background.width} of ${page.width}`);
                    }
                    appRoot.width = root.widthBefore;
                },
            ],
        },
        {
            name: "Emptying the search field of a global search goes back to Explore (RUN-06)",
            steps: [
                () => search(""),
                () => {
                    compare(appRoot.currentTopLevel, appRoot.topBrowsingComp, "top-level page after an empty search");
                    compare(typeName(page), "SoukBrowsingPage", "page after an empty search");
                },
            ],
        },
        {
            name: "Tiles of the application page: Return opens details only when there are some (RUN-05, RUN-08)",
            steps: [
                () => app.openApplication("dummy://dummy.1"),
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page opened by app.openApplication");
                    const tiles = findItems(page, item => typeName(item) === "SoukInfoTile");
                    verify(tiles.length >= 4, "the four tiles are there");
                    const version = tiles[0];
                    verify(!version.hasDetails, "the version tile has no details");
                    verify(!version.activeFocusOnTab, "a tile without details is not a Tab stop");
                    const age = tiles[3];
                    verify(!age.hasDetails, "the age rating of the dummy application has no details");
                    age.forceActiveFocus(Qt.TabFocusReason);
                    key(Qt.Key_Return);
                },
                () => {
                    verify(!page.contentRatingDialog.visible, "no empty Content Rating dialog");
                    const license = findItems(page, item => typeName(item) === "SoukInfoTile")[2];
                    verify(license.hasDetails, "the license tile has details (a link)");
                    verify(license.activeFocusOnTab, "a tile with details is a Tab stop");
                    license.forceActiveFocus(Qt.TabFocusReason);
                    key(Qt.Key_Return);
                },
                () => {
                    verify(page.licensesDialog.visible, "Return on the license tile opens the licenses");
                    key(Qt.Key_Escape);
                },
                () => verify(!page.licensesDialog.visible, "Escape closes the licenses"),
            ],
        },
        {
            // Lot 13, point 5 (owner, 2026-12-15): the message "… is no longer installed, but its
            // settings and data are still on this computer" of a removed Flatpak was under the
            // screenshots. It is one of the messages a source adds to the page (topObjects); the
            // dummy backend has one too. The real message: tools/tests/real/remove-flatpak-data.qml.
            // Placed here, not after the path of a plain package: a page of an application opened
            // right after that one prints a binding loop of Kirigami Addons (FloatingButton.qml,
            // docs/internal/STATE.md, lot 12, point 1, "Found, not fixed").
            name: "Application page: the messages of the source are right under the header, above the tiles (Version, License) and the screenshots",
            steps: [
                () => app.openApplication("dummy://dummy.1"),
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of the application");
                    const messages = findItem(page, item => item.objectName === "backendMessages");
                    const tiles = findItem(page, item => item.objectName === "informationTiles");
                    const screenshots = findItem(page, item => typeName(item) === "CarouselInlineView");
                    verify(messages !== null && tiles !== null && screenshots !== null, "the page has the place of the messages, the tiles and the screenshots");
                    verify(messages.parent === tiles.parent && messages.parent === screenshots.parent, "in the same column");
                    const column = Array.from(messages.parent.children);
                    verify(column.indexOf(messages) < column.indexOf(tiles), "the messages come before the tiles");
                    verify(column.indexOf(messages) < column.indexOf(screenshots), "and before the screenshots");
                    const header = findItem(page, item => item.objectName === "installedPackageMessage");
                    verify(column.indexOf(header) < column.indexOf(messages), "after the message about an installed package, which is under the header");
                },
            ],
        },
        {
            // Lot 13, point 9 (owner's log of 2026-12-15). (a) The icon of Flathub is an address
            // ("https://dl.flathub.org/repo/logo.svg"); given as the name of an icon it was looked
            // for as a file of the current directory, dozens of times. (c) On the page of a plain
            // package, "Binding loop detected for property "visible"": the section of the links
            // counted its visible buttons, which are not visible while it is hidden. The loop
            // itself is a line of the log: tools/check.sh fails on it.
            name: "Application page: an icon given as an address stays an address; the page of a plain package hides its links",
            steps: [
                () => app.openApplication("dummy://dummy.1"),
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of the application");
                    compare(page.iconName("flatpak-discover"), "flatpak-discover", "a name is given as a name");
                    compare(page.iconAddress("flatpak-discover"), "", "and not as an address");
                    compare(page.iconName("https://dl.flathub.org/repo/logo.svg"), "", "the address of the logo of Flathub is not given as a name");
                    compare(page.iconAddress("https://dl.flathub.org/repo/logo.svg"), "https://dl.flathub.org/repo/logo.svg", "but as an address");
                    compare(page.iconAddress("/usr/share/icons/a.svg"), "/usr/share/icons/a.svg", "a path too");
                    compare(page.iconName(""), "", "no icon: no name");
                    compare(page.iconAddress(""), "", "and no address");
                    // Lot 14 (owner's log of 2026-12-16): the button of the source is drawn by the desktop
                    // style, which takes an address for a file: it only gets a name of the theme
                    verify(typeof page.buttonIconName === "function", "the page says which icon a button of the desktop style gets");
                    compare(page.buttonIconName("package-x-generic"), "package-x-generic", "a button gets a name of the theme as it is");
                    verify(!page.buttonIconName("https://dl.flathub.org/repo/logo.svg").includes("/"), "and never an address");
                    verify(page.buttonIconName("https://dl.flathub.org/repo/logo.svg").length > 0, "but a name of the theme in its place");
                    const sourceButton = findItem(page, item => item.objectName === "sourceButton");
                    verify(sourceButton !== null, "the button of the source is there");
                    compare(sourceButton.icon.source.toString(), "", "it gives its style no address");
                    const links = findItem(page, item => item.objectName === "externalLinks");
                    verify(links !== null && links.visible, "an application shows its links");
                    compare(links.visibleButtons, 5, "the five links of the test backend");
                    app.openApplication("dummy://techie0");
                },
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of the package");
                    verify(page.isTechnicalPackage, "a plain package");
                    const links = findItem(page, item => item.objectName === "externalLinks");
                    verify(links !== null && !links.visible, "the page of a plain package hides its links");
                    compare(links.visibleButtons, 5, "which it still counts: the count does not depend on what is shown");
                },
            ],
        },
        {
            name: "The footer shows the progress once the header of the application page is scrolled away (CODE-08)",
            steps: [
                () => {
                    verify(page.showsProgressInline, "at the top, the header shows the progress");
                    page.flickable.contentY = page.flickable.contentHeight;
                },
                () => {
                    verify(!page.showsProgressInline, "scrolled down, the footer takes over");
                    page.flickable.contentY = 0;
                },
            ],
        },
        {
            // Lot 12 (owner's test, 2026-12-12: Cancel clicked during a removal, the removal went on).
            // For this run the dummy backend paces its transactions (EMPORIUM_DUMMY_PHASE_MS, set by
            // tools/check.sh; DummyHold.h): a download that can be cancelled, then a commit that cannot.
            // At the end the application is in the other state (installed or not) for the tests below.
            name: "Cancel follows the transaction: Tab and Space cancel a task that allows it; once it cannot be cancelled the button is off, Space does nothing and the task ends as done",
            steps: [
                () => {
                    // Still on the page of "dummy://dummy.1" that the tests above opened
                    compare(typeName(page), "SoukApplicationPage", "page of the application");
                    root.wasInstalled = page.application.isInstalled;
                    const button = findItem(page, item => item.objectName === "installOrRemoveButton");
                    verify(button !== null && button.visible, "the page has its Install or Remove button");
                    page.forceActiveFocus(Qt.TabFocusReason);
                    let reached = false;
                    for (let presses = 0; presses < 30 && !reached; presses++) {
                        key(Qt.Key_Tab);
                        reached = appRoot.activeFocusItem === button;
                    }
                    verify(reached, "Tab reaches the button");
                    key(Qt.Key_Space);
                },
                () => {
                    const cancel = findItem(page, item => item.objectName === "cancelTransactionButton");
                    verify(cancel !== null, "the progress and Cancel took the place of the button");
                    verify(cancel.enabled, "Cancel is on while the task can be cancelled");
                    compare(appRoot.activeFocusItem, cancel, "Cancel took over the keyboard focus of the button");
                    key(Qt.Key_Space);
                },
                () => {
                    const button = findItem(page, item => item.objectName === "installOrRemoveButton");
                    verify(button !== null, "Space on Cancel stopped the task: the button is back");
                    compare(page.application.isInstalled, root.wasInstalled, "state of the application after the cancel");
                    compare(appRoot.activeFocusItem, button, "the button has the keyboard focus again");
                    key(Qt.Key_Space);
                },
                () => {
                    const cancel = findItem(page, item => item.objectName === "cancelTransactionButton");
                    verify(cancel !== null, "the task runs again");
                    if (cancel.enabled) {
                        return "again";
                    }
                    verify(!cancel.enabled, "Cancel is off once the task cannot be cancelled");
                    // Space on the button that is off: nothing may happen
                    key(Qt.Key_Space);
                },
                () => {
                    if (findItem(page, item => item.objectName === "cancelTransactionButton") !== null) {
                        return "again";
                    }
                    verify(findItem(page, item => item.objectName === "installOrRemoveButton") !== null, "the task ended: the button is back");
                    compare(page.application.isInstalled, !root.wasInstalled, "the task went to its end, it was not cancelled");
                },
            ],
        },
        {
            name: "Tabs move to the footer on a narrow window and come back with some margin (CODE-05)",
            steps: [
                () => appRoot.width = appRoot.header.tabsMinimumWidth - 20,
                () => {
                    verify(!appRoot.tabsInHeader, "narrower than the limit: tabs in the footer");
                    appRoot.width = appRoot.header.tabsMinimumWidth + 4;
                },
                () => {
                    verify(!appRoot.tabsInHeader, "just above the limit: tabs stay in the footer");
                    appRoot.width = appRoot.header.tabsMinimumWidth + appRoot.tabsHysteresis + 4;
                },
                () => verify(appRoot.tabsInHeader, "above the limit plus the margin: tabs in the header"),
            ],
        },
        {
            name: "A window between the two limits keeps its tabs; Ctrl+F shows the search field in their place, Escape brings them back",
            steps: [
                () => {
                    root.widthBefore = appRoot.width;
                    appRoot.width = appRoot.header.fullMinimumWidth - 20;
                },
                () => {
                    verify(appRoot.tabsInHeader, "tabs still in the header");
                    verify(appRoot.header.compact, "search folded into a button");
                    verify(!searchField.visible, "search field hidden");
                    key(Qt.Key_F, Qt.ControlModifier);
                },
                () => {
                    verify(searchField.visible && searchField.activeFocus, "Ctrl+F shows the field and gives it the focus");
                    verify(appRoot.header.searching, "the field is in place of the tabs");
                    key(Qt.Key_Escape);
                },
                () => {
                    verify(!appRoot.header.searching, "Escape brings the tabs back");
                    verify(!searchField.visible, "and hides the field");
                    search("dummy");
                },
                () => {
                    compare(typeName(page), "ApplicationsListPage", "Ctrl+F, a word and Return search");
                    verify(!appRoot.header.searching, "Return folds the field: the tabs are back");
                    key(Qt.Key_E, Qt.AltModifier);
                },
                () => {
                    compare(typeName(page), "SoukBrowsingPage", "Alt+E works after a search");
                    appRoot.width = appRoot.header.fullMinimumWidth + appRoot.tabsHysteresis + 4;
                },
                () => {
                    verify(!appRoot.header.compact, "wide enough again: the search field is back");
                    verify(searchField.visible, "the field is shown");
                    appRoot.width = root.widthBefore;
                },
            ],
        },
        {
            name: "A running task shows a sign of life at 0 % and while its bar moves; a row that waits stays still",
            steps: [
                () => {
                    const component = Qt.createComponent("qrc:/qt/qml/org/kde/discover/qml/TransactionProgressIndicator.qml");
                    verify(component.status === Component.Ready, `the indicator loads: ${component.errorString()}`);
                    root.indicator = component.createObject(appRoot.contentItem, { width: 200, busy: true, progress: 0, text: "test" });
                    verify(root.indicator !== null, "the indicator is created");
                },
                () => {
                    verify(root.indicator.background.visible, "busy at 0 %: the frame shows");
                    verify(Kirigami.Units.longDuration === 0 || root.indicator.animate, "busy: the sign of life runs (unless animations are off)");
                    root.indicator.progress = 0.4;
                },
                () => {
                    verify(root.indicator.background.visible && (Kirigami.Units.longDuration === 0 || root.indicator.animate), "busy at 40 %: still alive");
                    root.indicator.busy = false;
                    root.indicator.progress = 0;
                },
                () => {
                    verify(!root.indicator.background.visible, "not busy at 0 % (an update row that waits): nothing shown");
                    verify(!root.indicator.animate, "and nothing moves");
                    root.indicator.destroy();
                    root.indicator = null;
                },
            ],
        },
        {
            // Lot 14 (owner, 2026-12-16): the bar of Breeze without a value (stripes over the whole
            // width) reads as "full". While the percentage is not known: no bar, and a sign that
            // turns next to "Tasks"; the bar comes with the first percentage.
            name: "The line of the tasks: while the percentage is not known, no bar and a sign that turns next to \"Tasks\"; once it is known, the bar and the percentage",
            steps: [
                () => {
                    const component = Qt.createComponent("qrc:/qt/qml/org/kde/discover/qml/ProgressView.qml");
                    verify(component.status === Component.Ready, `the line of the tasks loads: ${component.errorString()}`);
                    root.indicator = component.createObject(appRoot.contentItem, { width: 400 });
                    verify(root.indicator !== null, "the line is created");
                    verify("tasks" in root.indicator && "progress" in root.indicator, "the line can be told how many tasks run and how far they are");
                    // One task, percentage not known (0, see ProgressPolicy.h)
                    root.indicator.tasks = 1;
                    root.indicator.progress = 0;
                },
                () => {
                    const sign = findItem(root.indicator, item => item.objectName === "tasksBusy");
                    const bar = findItem(root.indicator, item => item.objectName === "tasksBar");
                    verify(sign !== null && sign.visible && sign.running, "not known: a sign turns next to \"Tasks\"");
                    verify(bar !== null && !bar.visible, "and no bar is drawn");
                    verify(findItem(root.indicator, item => item.text === i18nd("plasma-discover", "Tasks")) !== null, "the text is \"Tasks\", without a percentage");
                    root.heightBefore = root.indicator.height;
                    root.indicator.progress = 40;
                },
                () => {
                    const sign = findItem(root.indicator, item => item.objectName === "tasksBusy");
                    const bar = findItem(root.indicator, item => item.objectName === "tasksBar");
                    verify(bar.visible, "40 %: the bar is drawn");
                    verify(!bar.indeterminate && Math.abs(bar.value - 0.4) < 0.001, `with its value: ${bar.value}`);
                    verify(!sign.visible && !sign.running, "and the sign is gone");
                    verify(findItem(root.indicator, item => item.text === i18nd("plasma-discover", "Tasks (%1%)", 40)) !== null, "the text has the percentage");
                    compare(root.indicator.height, root.heightBefore, "the line keeps its height when the bar comes");
                    root.indicator.tasks = 0;
                    root.indicator.progress = 0;
                },
                () => {
                    const sign = findItem(root.indicator, item => item.objectName === "tasksBusy");
                    const bar = findItem(root.indicator, item => item.objectName === "tasksBar");
                    verify(!sign.visible && !bar.visible, "no task: neither the sign nor the bar");
                    root.indicator.destroy();
                    root.indicator = null;
                },
            ],
        },
        {
            // Lot 14, point 7 (owner, 2026-12-10: "it still looks too much like the layout of
            // Mageia"): content in the middle with a maximal width, the versions in a column at
            // the right of the name, the badge of the source on each row. The page keeps what
            // UpdatesPage.qml of Discover does: sections, tick boxes, details, "Update All".
            name: "Updates: the rows are centred with a maximal width, each with the badge of its source and its versions in a column; Tab reaches the list, Space unticks a row, Return opens its details; on a narrow window the rows take the width and the versions go under the name",
            steps: [
                () => {
                    root.widthBefore = appRoot.width;
                    appRoot.width = Kirigami.Units.gridUnit * 80;
                    appRoot.currentTopLevel = appRoot.topUpdateComp;
                },
                () => {
                    if (page.state === "fetching") {
                        return "again";
                    }
                    compare(page.state, "has-updates", "the test backend has updates");
                    const rows = findItems(page, item => item.extended !== undefined && item.model?.resource && item.visible);
                    verify(rows.length > 3, "the page lists the updates: " + rows.length);
                    const row = rows[0];
                    const limit = Kirigami.Units.gridUnit * 50;
                    // What a row draws: from its tick box to the size, at the right
                    const drawn = row.contentItem.width;
                    verify(drawn <= limit, `wide window: what a row draws is at most 50 grid units wide: ${drawn} (limit ${limit}, window ${appRoot.width})`);
                    const left = row.contentItem.mapToItem(page, 0, 0).x;
                    const right = page.width - left - drawn;
                    verify(Math.abs(left - right) <= Kirigami.Units.gridUnit * 1.5, `and it is in the middle: ${left} at the left, ${right} at the right`);
                    const badge = findItem(row, item => typeName(item) === "SoukSourceBadge" && item.visible);
                    verify(badge !== null && badge.text.length > 0, "each row has the badge of its source");
                    const name = findItem(row, item => item.objectName === "updateName");
                    const versions = findItem(row, item => item.objectName === "updateVersions" && item.visible);
                    verify(versions !== null && versions.text.includes("→"), "the versions, old → new, are shown: " + (versions?.text ?? "nothing"));
                    const nameAt = name.mapToItem(row, 0, 0);
                    const versionsAt = versions.mapToItem(row, 0, 0);
                    verify(versionsAt.x > nameAt.x + name.width, "in a column at the right of the name");
                    verify(versionsAt.y < nameAt.y + name.height && versionsAt.y + versions.height > nameAt.y, "on the line of the name, not under it");
                    const others = rows.slice(1, 4).map(other => findItem(other, item => item.objectName === "updateVersions").mapToItem(page, 0, 0).x);
                    verify(others.every(x => Math.abs(x - versions.mapToItem(page, 0, 0).x) < 1), "the versions of the rows are one under the other: a column");
                    const section = findItem(page, item => item.objectName === "updateSection" && item.visible);
                    verify(section !== null && section.text.length > 0, "the list is in sections: " + (section?.text ?? "none"));
                    root.toUpdateBefore = page.updateModel.toUpdateCount;
                    // The keyboard: Tab to the list, whose first row gets the focus
                    key(Qt.Key_F, Qt.ControlModifier);
                    let reached = false;
                    for (let presses = 0; presses < 30 && !reached; presses++) {
                        key(Qt.Key_Tab);
                        reached = appRoot.activeFocusItem?.objectName === "updateRow";
                    }
                    verify(reached, "Tab reaches a row of the list");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(page.updateModel.toUpdateCount, root.toUpdateBefore - 1, "Space unticked the row: one update less is selected");
                    const action = page.actions[0];
                    compare(action.text, i18ndc("plasma-discover", "@action:button as in, 'update the selected items' ", "Update Selected"), "the action says \"Update Selected\"");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(page.updateModel.toUpdateCount, root.toUpdateBefore, "Space ticked it again");
                    key(Qt.Key_Return);
                },
                () => {
                    const row = appRoot.activeFocusItem;
                    verify(row.objectName === "updateRow" && row.extended, "Return opens the details of the row");
                    const more = findItem(row, item => item.text === i18nd("plasma-discover", "More Information…") && item.visible);
                    verify(more !== null, "with \"More Information…\"");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(!appRoot.activeFocusItem.extended, "Return closes them");
                    appRoot.width = Kirigami.Units.gridUnit * 26;
                },
                () => {
                    const rows = findItems(page, item => item.objectName === "updateRow" && item.visible);
                    const row = rows[0];
                    verify(row.contentItem.width > page.width - Kirigami.Units.gridUnit * 3, `narrow window: the rows take the width: ${row.contentItem.width} of ${page.width}`);
                    const name = findItem(row, item => item.objectName === "updateName");
                    const below = findItem(row, item => item.objectName === "updateVersionsBelow" && item.visible);
                    verify(below !== null && below.text.includes("→"), "the versions are still shown");
                    verify(below.mapToItem(row, 0, 0).y >= name.mapToItem(row, 0, 0).y + name.height - 1, "under the name");
                    verify(findItem(row, item => item.objectName === "updateVersions" && item.visible) === null, "and no longer in a column");
                    verify(findItem(row, item => typeName(item) === "SoukSourceBadge" && item.visible) !== null, "the badge stays");
                    appRoot.width = root.widthBefore;
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 16, point 2: the name and the summary of an application come from a catalogue
            // (Flathub, a Flatpak repository someone added, a mirror): whoever publishes there
            // writes them. A label that guesses its format (Text.AutoText, the default) reads a
            // name that holds a tag as rich text, and fetches the image the tag names. The dummy
            // backend has one such application in this run (EMPORIUM_DUMMY_MARKUP, DummyMarkup.h,
            // set by tools/check.sh, which also checks that nothing was fetched). Placed before the
            // path of the tiles of Installed, which removes the first application of the page:
            // this one, whose name starts with "A".
            name: "A name and a summary that hold a tag are shown as they are written, wherever they appear: the card of Explore, the rows of a search, the page of the application and its licenses, Installed as a list and as tiles, Updates",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topBrowsingComp,
                () => {
                    const card = findItem(page, item => typeName(item) === "SoukAppCard" && item.visible && item.application.name.includes("<img"));
                    verify(card !== null, "the dummy backend has an application whose name holds a tag (EMPORIUM_DUMMY_MARKUP, set by tools/check.sh), and Explore has its card");
                    root.markupResource = card.application;
                    verify(card.application.comment.includes("<img"), "its summary holds the tag too");
                    shownAsWritten("the card of Explore", 2);
                    search("with a tag");
                },
                () => {
                    const row = visibleRows().find(candidate => candidate.application === root.markupResource) ?? null;
                    verify(row !== null, "the search finds the application");
                    shownAsWritten("the rows of a search", 2);
                    app.openApplication("dummy://dummy.markup");
                },
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of the application");
                    compare(page.application, root.markupResource, "the one whose name holds a tag");
                    shownAsWritten("the page of the application", 2);
                    const license = findItems(page, item => typeName(item) === "SoukInfoTile")[2];
                    license.forceActiveFocus(Qt.TabFocusReason);
                    key(Qt.Key_Return);
                },
                () => {
                    verify(page.licensesDialog.visible, "the dialog of the licenses is open");
                    // The dummy application has no license that the dialog explains with its name:
                    // nothing more holds the tag, and nothing may read it as rich text
                    shownAsWritten("the page of the application with the dialog of its licenses", 2);
                    key(Qt.Key_Escape);
                },
                () => {
                    appRoot.pageStack.pop();
                    key(Qt.Key_Escape);
                    appRoot.currentTopLevel = appRoot.topInstalledComp;
                },
                () => {
                    compare(typeName(page), "SoukInstalledPage", "page of the installed applications");
                    verify(!page.tiles, "as a list");
                    // The list only makes the rows that are on screen: go to the one of the application
                    const model = page.model;
                    let row = -1;
                    for (let candidate = 0; candidate < model.rowCount() && row < 0; candidate++) {
                        if (model.data(model.index(candidate, 0), Discover.ResourcesProxyModel.ApplicationRole) === root.markupResource) {
                            row = candidate;
                        }
                    }
                    verify(row >= 0, "the application is installed");
                    root.markupRow = row;
                    page.flickable.positionViewAtIndex(row, ListView.Beginning);
                },
                () => {
                    shownAsWritten("Installed, as a list", 1);
                    DiscoverApp.DiscoverSettings.installedPageTiles = true;
                },
                () => {
                    verify(page.tiles, "as tiles");
                    const rows = page.flickable.model;
                    for (let candidate = 0; candidate < rows.count; candidate++) {
                        const tiles = rows.get(candidate);
                        if (root.markupRow >= tiles.first && root.markupRow < tiles.first + tiles.size) {
                            page.flickable.positionViewAtIndex(candidate, ListView.Beginning);
                        }
                    }
                },
                () => {
                    shownAsWritten("Installed, as tiles", 1);
                    DiscoverApp.DiscoverSettings.installedPageTiles = false;
                },
                () => appRoot.currentTopLevel = appRoot.topUpdateComp,
                () => {
                    compare(typeName(page), "SoukUpdatesPage", "page of the updates");
                    // Its name starts with "A": the first of the applications
                    page.flickable.positionViewAtBeginning();
                },
                () => {
                    shownAsWritten("Updates", 1);
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 17, point 7: whoever publishes an application, or the packager of an RPM, writes
            // the list of changes of an update. It was a rich text of its own: an image it names was
            // fetched when the row was opened, without another click. The update of the application of
            // DummyMarkup.h names such an image; tools/check.sh checks that nothing was fetched. The
            // page of the application ("What's New"), which shows the same text, was opened by the
            // path above.
            name: "The changelog of an update: Tab and Return open it with its text, without the image it names, on the Updates page and under \"What's New\"",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topUpdateComp,
                () => {
                    compare(typeName(page), "SoukUpdatesPage", "page of the updates");
                    page.flickable.positionViewAtBeginning();
                    key(Qt.Key_F, Qt.ControlModifier);
                    verify(tabTo("updateRow"), "Tab reaches the first row of the list");
                    verify(appRoot.activeFocusItem.model.resource === root.markupResource, "the one whose changelog names an image: " + appRoot.activeFocusItem.model.display);
                    key(Qt.Key_Return);
                },
                () => {
                    const row = appRoot.activeFocusItem;
                    verify(row.objectName === "updateRow" && row.extended, "Return opens the details of the row");
                    verify(row.model.changelog.includes("<img") && row.model.changelog.includes("emporium-changelog.png"), "the backend gives a changelog that names an image: " + row.model.changelog.slice(0, 200));
                    const changelog = findItem(row, item => item.objectName === "updateChangelog");
                    verify(changelog !== null && changelog.visible && changelog.height > 0, "the changelog is shown");
                    verify(changelog.text.includes("What the publisher says of this version.") && changelog.text.includes("3.0"), "with its text: " + changelog.text.slice(0, 400));
                    verify(!/<img/i.test(changelog.text), "without the image");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(!appRoot.activeFocusItem.extended, "Return closes them");
                    app.openApplication("dummy://dummy.markup");
                },
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of the application");
                    const changelog = findItem(page, item => item.objectName === "applicationChangelog");
                    // Lot 21: the section was always hidden, as in Discover
                    verify(changelog !== null, "it has the label of \"What's New\"");
                    verify(changelog.visible && changelog.height > 0, "the section \"What's New\" is seen: " + changelog.visible + ", height " + changelog.height);
                    verify(changelog.text.includes("What the publisher says of this version.") && !/<img/i.test(changelog.text), "with its text, without the image: " + changelog.text.slice(0, 400));
                    // What the backends write, and what they should never have
                    const format = text => DiscoverQml.SoukMarkup.changelog(text);
                    const packagekit = format("<p><b>Release Notes:</b>&nbsp;<p>One</p>\n<ul><li>Two</li></ul></p><p><b>Vendor:</b>&nbsp;<a href='https://example.org/a?b=1'>notes</a></p>");
                    verify(packagekit.includes("<b>Release Notes:</b>&nbsp;") && packagekit.includes("Two</li>") && packagekit.includes('<a href="https://example.org/a?b=1">notes</a>'), "the notes of PackageKit keep their titles, lists and web links: " + packagekit);
                    const system = format("<h3>kmines</h3>Upgrade to new version 25<br/>Release notes:<blockquote>Three</blockquote>");
                    verify(system.includes("<b>kmines</b>") && system.includes("25<br>Release notes:") && system.includes("Three") && !system.includes("&lt;"), "so do those of the system: " + system);
                    const bad = format('<IMG SRC=x.png><img src="http://example.org/a.png"/><h3 style="background-image:url(http://example.org/b.png)">A</h3><a href="file:///etc/passwd">B</a><style>p{}</style><object data="c">C</object>');
                    verify(!/img|example|style="back|file:|object|p\{/i.test(bad) && bad.includes("A") && bad.includes("B") && bad.includes("C"), "pictures, styles and links that are not web addresses are left out: " + bad);
                    verify(format("<p>" + "word ".repeat(100000) + "</p>").length <= 200200, "a list of changes of 500000 characters is cut");
                    compare(format(""), "", "no changes: nothing");
                    verify(format("Plain & simple\n- one").includes("Plain &amp; simple"), "a plain text stays a text");
                    appRoot.pageStack.pop();
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 21, part A: the section was visible when its label was, so it never showed. Now it
            // follows the text; the section is given objects that answer as the backends do, good
            // and bad, after the real applications of the dummy backend.
            name: "What's New: the notes of the application shown, and only those; no title without notes; long notes are folded, Tab reaches \"See More\" and Space opens them",
            steps: [
                () => app.openApplication("dummy://dummy.1"),
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of an application");
                    root.otherResource = page.application;
                    appRoot.pageStack.pop();
                },
                () => app.openApplication("dummy://dummy.markup"),
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of the application");
                    const title = findItems(page, item => item.text === i18nd("plasma-discover", "What's New") && item.visible);
                    compare(title.length, 1, "titles \"What's New\" on the page, its notes: " + (findItem(page, item => item.objectName === "applicationChangelog")?.text ?? "no label").slice(0, 200));
                    verify(notesShown().includes("What the publisher says of this version."), "with the notes of the application: " + notesShown().slice(0, 300));
                    // Another source of the menu, or preferInstalledSource(), does this
                    page.application = root.otherResource;
                    verify(notesShown().includes("Lorem ipsum") && !notesShown().includes("What the publisher says"), "another application on the same page: its notes take the place of the others, at once: " + notesShown().slice(0, 300));
                    const section = findItem(page, item => item.objectName === "whatsNew");
                    verify(section !== null, "the section is there");
                    root.whatsNew = section;
                    // From here on, objects that answer as a backend does
                    firstSource.notes = "<br /><h3>2.0</h3><p>First source</p>";
                    section.application = firstSource;
                    verify(notesShown().includes("First source") && notesShown().includes("2.0"), "the notes of a source: " + notesShown().slice(0, 300));
                    verify(section.text.startsWith("<p "), "without the empty line PackageKit puts first: " + section.text.slice(0, 60));
                    // PackageKit talks about an update, then fails
                    const asked = firstSource.asked;
                    firstSource.changelogFetched("<p><b>Update State:</b>&nbsp;Stable</p><p><b>Restart:</b>&nbsp;None</p>");
                    verify(notesShown().includes("First source") && !notesShown().includes("Update State"), "the lines of an update nobody asked for here do not replace the notes: " + notesShown().slice(0, 300));
                    firstSource.changelogFetched("");
                    verify(notesShown().includes("First source"), "nor does its error, an empty text, hide them");
                    firstSource.notes = "<p>First source, once PackageKit said more</p>";
                    root.askedBefore = asked;
                },
                () => {
                    verify(firstSource.asked === root.askedBefore + 1, `the notes were asked again, once: ${firstSource.asked - root.askedBefore}`);
                    verify(notesShown().includes("once PackageKit said more"), "and the new ones show: " + notesShown().slice(0, 300));
                    // Another source without notes, then the one before that answers late
                    secondSource.notes = "";
                    root.whatsNew.application = secondSource;
                    compare(notesShown(), "", "a source without notes: the ones of the source before are gone");
                    firstSource.changelogFetched("<p>Late</p>");
                    compare(notesShown(), "", "an answer of the source before does not count");
                    secondSource.changelogFetched("<p><b>Restart:</b>&nbsp;None</p>");
                },
                () => {
                    compare(notesShown(), "", "the lines of an update alone do not make a section");
                    for (const nothing of ["<br>", "<br />", " \n ", "<p></p>", "<h3></h3><p>&nbsp;</p>", "<img src=\"x.png\"/>"]) {
                        root.whatsNew.application = null;
                        firstSource.notes = nothing;
                        root.whatsNew.application = firstSource;
                        compare(notesShown(), "", `nothing to read, no title and no section: ${JSON.stringify(nothing)}`);
                    }
                    root.whatsNew.application = null;
                    silentSource.asked = 0;
                    root.whatsNew.application = silentSource;
                    silentSource.changelogFetched("<p><b>Update State:</b>&nbsp;Stable</p>");
                    compare(notesShown(), "", "a plain package, which never answers: no section");
                    secondSource.notes = "<p>" + Array.from({ length: 60 }, (unused, line) => `Line ${line + 1}`).join("<br>") + "</p>";
                    root.whatsNew.application = secondSource;
                },
                () => {
                    const label = findItem(page, item => item.objectName === "applicationChangelog");
                    const line = label.contentHeight / 60;
                    root.heightBefore = label.parent.height;
                    verify(label.visible && root.heightBefore > line * 10 && root.heightBefore < line * 20, `60 lines are folded to about 15: ${(root.heightBefore / line).toFixed(1)}`);
                    verify(label.width <= Kirigami.Units.gridUnit * 44, "as wide as the description at most: " + label.width);
                    page.forceActiveFocus(Qt.TabFocusReason);
                    verify(tabTo("applicationChangelogMore"), "Tab reaches the button that shows the rest");
                    compare(appRoot.activeFocusItem.text, i18ndc("plasma-discover", "@action:button", "See More"), "its text");
                    key(Qt.Key_Space);
                },
                () => {
                    const label = findItem(page, item => item.objectName === "applicationChangelog");
                    verify(label.parent.height > root.heightBefore * 3 && label.parent.height >= label.contentHeight, `Space shows all the lines: ${label.parent.height} of ${label.contentHeight}, ${root.heightBefore} before`);
                    verify(findItem(page, item => item.objectName === "applicationChangelogMore" && item.visible) === null, "the button is gone");
                    compare(appRoot.activeFocusItem, label.contentItem, "the keyboard goes on from the notes");
                    firstSource.notes = "<p>" + Array.from({ length: 12 }, (unused, line) => `Line ${line + 1}`).join("<br>") + "</p>";
                    root.whatsNew.application = firstSource;
                },
                () => {
                    verify(notesShown().includes("Line 12"), "short notes are shown");
                    verify(findItem(page, item => item.objectName === "applicationChangelogMore" && item.visible) === null, "without a button");
                    root.whatsNew = null;
                    appRoot.pageStack.pop();
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 17, point 1 (V1 audit, V1-TST-05): the scripts on the real backends read
            // canExecute, a property of the application, not the button: with the line that
            // starts the application taken out of SoukApplicationPage.qml, everything passed.
            // The dummy backend writes the launch down (EMPORIUM_DUMMY_LAUNCHES, DummyLaunch.h).
            name: "Launch: on the page of an installed application, Tab reaches the button and Space asks the backend to start that application",
            steps: [
                () => app.openApplication("dummy://dummy.markup"),
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of the application");
                    verify(page.application.isInstalled && page.application.canExecute, "of an installed application that can be started");
                    root.otherResource = page.application;
                    page.application.backend.objectName = "";
                    page.forceActiveFocus(Qt.TabFocusReason);
                    verify(tabToButton(page.application.executeLabel), "Tab reaches the button \"" + page.application.executeLabel + "\"");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(root.otherResource.backend.objectName, "launched: " + root.otherResource.name, "what the backend was asked by Space (EMPORIUM_DUMMY_LAUNCHES, set by tools/check.sh)");
                    root.otherResource.backend.objectName = "";
                    appRoot.pageStack.pop();
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 17, point 2 (V1 audit, V1-TST-05): DiscoverPage.qml hands the first character to
            // the header, which writes it in the search field (suggestSearchText() of
            // SoukHeader.qml) and gives it the focus: the next ones follow.
            name: "Typing on Explore, without Ctrl+F, starts a search with what was typed",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topBrowsingComp,
                () => {
                    searchField.clear();
                    page.forceActiveFocus(Qt.TabFocusReason);
                    verify(!searchField.activeFocus, "the search field does not have the focus");
                    compare(searchField.text, "", "and it is empty");
                    type("d");
                },
                () => {
                    compare(searchField.text, "d", "the search field, after one letter typed on the page");
                    verify(searchField.activeFocus, "it has the focus");
                    type("ummy");
                    compare(searchField.text, "dummy", "the search field, after the next letters");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(visibleRows().length > 0, "Return shows what was found");
                    search("");
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 16, point 10 (V1 audit, V1-UI-12 and V1-UI-13), on a window 480 pixels wide. In a
            // row of the Installed list a long name kept its full width and pushed the Remove
            // button out of the row and of the window ("Console « KUserFeedback »" in French);
            // the application of DummyMarkup.h has such a name. On the page of an application the
            // tiles are on two rows there, and a tile whose value takes two lines ("1,1 Mio (Plus
            // 17 dépendances)", every RPM with dependencies) was given less height than it
            // needed: its caption was drawn on its lower edge.
            name: "Narrow window: in the Installed list a long name is cut and the Remove button stays in its row; on the page of an application a tile whose value takes two lines keeps its caption inside",
            steps: [
                () => {
                    root.widthBefore = appRoot.width;
                    appRoot.width = 480;
                    appRoot.currentTopLevel = appRoot.topInstalledComp;
                },
                () => {
                    compare(typeName(page), "SoukInstalledPage", "page of the installed applications");
                    page.flickable.positionViewAtIndex(root.markupRow, ListView.Beginning);
                },
                () => {
                    const row = findItems(page, item => typeName(item) === "SoukInstalledDelegate" && item.visible).find(candidate => candidate.application === root.markupResource) ?? null;
                    verify(row !== null, "the row of the application with a long name is on screen");
                    const name = findItem(row, item => item.text === root.markupResource.name);
                    verify(name !== null && name.truncated, `its name is cut: ${name?.width} of ${name?.implicitWidth}`);
                    const button = findItem(row, item => item.objectName === "installOrRemoveButton");
                    const right = button.mapToItem(row, 0, 0).x + button.width;
                    verify(right <= row.width - row.rightPadding + 1, `the Remove button ends inside the row: at ${Math.round(right)} of ${Math.round(row.width - row.rightPadding)}`);
                    verify(button.mapToItem(appRoot.contentItem, 0, 0).x + button.width <= appRoot.width, "and inside the window");
                    app.openApplication("dummy://dummy.1");
                },
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of an application");
                    const tiles = findItems(page, item => typeName(item) === "SoukInfoTile" && item.visible);
                    verify(tiles.length >= 4, "the tiles are there: " + tiles.length);
                    verify(Math.abs(tiles[0].mapToItem(page, 0, 0).y - tiles[2].mapToItem(page, 0, 0).y) > 1, "on two rows on a narrow window");
                    // What the size of an RPM with dependencies looks like
                    tiles[1].value = "1,1 Mio (Plus 17 dépendances)";
                },
                () => {
                    const tiles = findItems(page, item => typeName(item) === "SoukInfoTile" && item.visible);
                    const value = findItem(tiles[1], item => item.text === tiles[1].value);
                    verify(value !== null && value.lineCount === 2, "the value takes two lines: " + value?.lineCount);
                    for (const tile of tiles) {
                        const caption = findItem(tile, item => item.text === tile.label);
                        const bottom = caption.mapToItem(tile, 0, 0).y + caption.height;
                        verify(bottom <= tile.height - tile.bottomPadding + 1, `the caption "${tile.label}" ends inside its tile: at ${Math.round(bottom)} of ${Math.round(tile.height - tile.bottomPadding)}`);
                        verify(tile.height >= tile.implicitHeight, `the tile "${tile.label}" is as high as what it shows: ${tile.height} for ${tile.implicitHeight}`);
                    }
                    compare(tiles[0].height, tiles[1].height, "the tiles of a row have the same height");
                    tiles[1].value = Qt.binding(() => page.application.sizeDescription);
                    appRoot.pageStack.pop();
                    appRoot.width = root.widthBefore;
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 14, point 8 (owner, 2026-12-10): content in the middle with a maximal width, and
            // next to the sorting a choice between a list and tiles, kept in the settings.
            name: "Installed: the rows are centred with a maximal width; Tab and Space switch to tiles, in sections, several per row, with the badge of the source; the arrows go from a tile to the next, Return opens its application, Tab and Space on its button remove it; Tab and Space switch back to the list",
            steps: [
                () => {
                    root.widthBefore = appRoot.width;
                    appRoot.width = Kirigami.Units.gridUnit * 80;
                    appRoot.currentTopLevel = appRoot.topInstalledComp;
                },
                () => {
                    compare(typeName(page), "SoukInstalledPage", "page of the installed applications");
                    const row = findItem(page, item => typeName(item) === "SoukInstalledDelegate" && item.visible);
                    verify(row !== null, "the list has rows");
                    const limit = Kirigami.Units.gridUnit * 50;
                    const drawn = row.contentItem.width;
                    verify(drawn <= limit, `wide window: what a row draws is at most 50 grid units wide: ${drawn} (limit ${limit}, window ${appRoot.width})`);
                    const left = row.contentItem.mapToItem(page, 0, 0).x;
                    const right = page.width - left - drawn;
                    verify(Math.abs(left - right) <= Kirigami.Units.gridUnit * 2, `and it is in the middle: ${left} at the left, ${right} at the right`);
                    verify(page.tiles === false && DiscoverApp.DiscoverSettings.installedPageTiles === false, "a list by default");
                    const tilesText = i18ndc("emporium", "@action:button shows the installed applications as tiles", "Tiles");
                    key(Qt.Key_F, Qt.ControlModifier);
                    let reached = false;
                    for (let presses = 0; presses < 40 && !reached; presses++) {
                        key(Qt.Key_Tab);
                        reached = appRoot.activeFocusItem?.text === tilesText;
                    }
                    verify(reached, "Tab reaches \"Tiles\", next to the sorting");
                    key(Qt.Key_Space);
                },
                () => {
                    verify(DiscoverApp.DiscoverSettings.installedPageTiles === true, "Space on \"Tiles\": the choice is in the settings of Emporium");
                    const tiles = findItems(page, item => item.objectName === "installedTile" && item.visible);
                    verify(tiles.length >= 2, "the applications are tiles: " + tiles.length);
                    const top = tiles[0].mapToItem(page, 0, 0).y;
                    const inFirstRow = tiles.filter(tile => Math.abs(tile.mapToItem(page, 0, 0).y - top) < 1);
                    verify(inFirstRow.length >= 2, "several tiles per row on a wide window: " + inFirstRow.length);
                    const first = inFirstRow[0];
                    const last = inFirstRow[inFirstRow.length - 1];
                    const span = last.mapToItem(page, 0, 0).x + last.width - first.mapToItem(page, 0, 0).x;
                    verify(span <= Kirigami.Units.gridUnit * 50, `a row of tiles is at most 50 grid units wide: ${span}`);
                    verify(findItem(first, item => typeName(item) === "SoukSourceBadge" && item.visible) !== null, "a tile has the badge of its source");
                    verify(findItem(first, item => item.objectName === "installOrRemoveButton" && item.visible) !== null, "and its Remove button");
                    compare(page.flickable.section.property, "section", "the tiles are in sections");
                    const sections = findItems(page, item => item.objectName === "installedSection" && item.visible);
                    verify(sections.length >= 1 && sections[0].text.length > 0, "by type, as the list: " + sections.map(section => section.text).join(", "));
                    key(Qt.Key_F, Qt.ControlModifier);
                    let reached = false;
                    for (let presses = 0; presses < 40 && !reached; presses++) {
                        key(Qt.Key_Tab);
                        reached = appRoot.activeFocusItem?.objectName === "installedTile";
                    }
                    verify(reached, "Tab reaches a tile");
                    root.otherResource = appRoot.activeFocusItem.application;
                    key(Qt.Key_Right);
                },
                () => {
                    verify(appRoot.activeFocusItem.objectName === "installedTile" && appRoot.activeFocusItem.application !== root.otherResource, "Right goes to the next tile");
                    key(Qt.Key_Left);
                },
                () => {
                    compare(appRoot.activeFocusItem.application, root.otherResource, "Left goes back");
                    key(Qt.Key_Down);
                },
                () => {
                    verify(appRoot.activeFocusItem.objectName === "installedTile" && appRoot.activeFocusItem.gridRow === 1, "Down goes to the row below");
                    key(Qt.Key_Up);
                },
                () => {
                    compare(appRoot.activeFocusItem.application, root.otherResource, "Up goes back");
                    key(Qt.Key_Return);
                },
                () => {
                    compare(typeName(page), "SoukApplicationPage", "Return on a tile opens the page of its application");
                    compare(page.application, root.otherResource, "the one of the tile");
                    appRoot.pageStack.pop();
                },
                () => {
                    compare(typeName(page), "SoukInstalledPage", "back on the Installed page");
                    key(Qt.Key_F, Qt.ControlModifier);
                    let reached = false;
                    for (let presses = 0; presses < 40 && !reached; presses++) {
                        key(Qt.Key_Tab);
                        reached = appRoot.activeFocusItem?.objectName === "installedTile";
                    }
                    verify(reached, "Tab reaches the first tile again");
                    root.otherResource = appRoot.activeFocusItem.application;
                    verify(root.otherResource.isInstalled, "its application is installed");
                    key(Qt.Key_Tab);
                    compare(appRoot.activeFocusItem.objectName, "installOrRemoveButton", "Tab goes from a tile to its Remove button");
                    key(Qt.Key_Space);
                },
                () => {
                    if (root.otherResource.isInstalled) {
                        return "again";
                    }
                    verify(!root.otherResource.isInstalled, "Space on the button removed the application");
                },
                () => {
                    // As in the list: the application leaves the page when the model of the page
                    // drops it, and until then its button offers to install it again
                    const tiles = findItems(page, item => item.objectName === "installedTile" && item.visible);
                    let listed = false;
                    for (let row = 0; row < page.model.rowCount() && !listed; row++) {
                        listed = page.model.data(page.model.index(row, 0), Discover.ResourcesProxyModel.ApplicationRole) === root.otherResource;
                    }
                    const tile = tiles.find(candidate => candidate.application === root.otherResource) ?? null;
                    verify(tiles.length >= 1, "the other tiles stay: " + tiles.length);
                    if (listed) {
                        verify(tile !== null, "the application is still in the model of the page: its tile stays");
                        compare(findItem(tile, item => item.objectName === "installOrRemoveButton").text, i18ndc("plasma-discover", "@action:button", "Install"), "and its button now says \"Install\"");
                    } else {
                        verify(tile === null, "the application left the model of the page: its tile is gone");
                    }
                    const listText = i18ndc("emporium", "@action:button shows the installed applications as a list", "List");
                    key(Qt.Key_F, Qt.ControlModifier);
                    let reached = false;
                    for (let presses = 0; presses < 40 && !reached; presses++) {
                        key(Qt.Key_Tab);
                        reached = appRoot.activeFocusItem?.text === listText;
                    }
                    verify(reached, "Tab reaches \"List\"");
                    key(Qt.Key_Space);
                },
                () => {
                    verify(DiscoverApp.DiscoverSettings.installedPageTiles === false && !page.tiles, "Space on \"List\": the list is back");
                    compare(page.flickable.section.property, "type", "in its sections");
                    verify(findItem(page, item => typeName(item) === "SoukInstalledDelegate" && item.visible) !== null, "with its rows");
                    verify(findItem(page, item => item.objectName === "installedTile" && item.visible) === null, "and no tile");
                    appRoot.width = Kirigami.Units.gridUnit * 26;
                },
                () => {
                    const row = findItem(page, item => typeName(item) === "SoukInstalledDelegate" && item.visible);
                    verify(row.contentItem.width > page.width - Kirigami.Units.gridUnit * 5, `narrow window: the rows take the width: ${row.contentItem.width} of ${page.width}`);
                    appRoot.width = root.widthBefore;
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 16, point 1 (V1 audit, V1-UI-01): in the list every Remove button was a Tab
            // stop, and Tab left the current row for the first button of the focus chain, the
            // one of another row; Space then removed that other application.
            name: "Installed, as a list: after the arrows choose a row, Tab goes to the Remove button of that row, Space removes its application and no other one, and Shift+Tab goes back to the row",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topInstalledComp,
                () => {
                    compare(typeName(page), "SoukInstalledPage", "page of the installed applications");
                    verify(!page.tiles, "as a list");
                    const view = page.flickable;
                    view.forceActiveFocus(Qt.TabFocusReason);
                    view.currentIndex = 0;
                    key(Qt.Key_Down);
                    key(Qt.Key_Down);
                    key(Qt.Key_Down);
                },
                () => {
                    const view = page.flickable;
                    compare(view.currentIndex, 3, "Down three times: the current row");
                    const row = view.currentItem;
                    verify(row.activeFocus, "the current row has the focus");
                    root.otherResource = row.application;
                    verify(root.otherResource.isInstalled, "its application is installed: " + root.otherResource.name);
                    root.installedBefore = installedNames();
                    key(Qt.Key_Tab);
                    const focused = appRoot.activeFocusItem;
                    compare(focused?.objectName, "installOrRemoveButton", "Tab from a row goes to a Remove button");
                    const owner = rowOf(focused);
                    verify(owner === row, `the one of the current row ("${row.application.name}"), not the one of "${owner?.application?.name}"`);
                    key(Qt.Key_Backtab, Qt.ShiftModifier);
                    verify(appRoot.activeFocusItem === row, "Shift+Tab goes back to the row: " + typeName(appRoot.activeFocusItem));
                    key(Qt.Key_Tab);
                    verify(rowOf(appRoot.activeFocusItem) === row, "and Tab to its button again");
                    key(Qt.Key_Space);
                },
                () => {
                    if (root.otherResource.isInstalled) {
                        return "again";
                    }
                    const gone = root.installedBefore.filter(name => !installedNames().includes(name));
                    compare(gone.join(", "), root.otherResource.name, "Space removed the application of the current row, and only that one");
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 16, point 7 (V1 audit, V1-UI-05): started without network, the Updates page said
            // "Up to date" and an error window opened. The program now knows when its last check
            // could not be made (app.updatesCheckFailed, from the backend); the dummy backend
            // never fails, so the path sets what the page read. The real case, with the window:
            // tools/tests/real/refresh-offline.qml.
            name: "Updates: when the last check could not be made, the page says so above the list of the updates that were known, and no longer once a check works",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topUpdateComp,
                () => {
                    compare(typeName(page), "SoukUpdatesPage", "page of the updates");
                    compare(app.updatesCheckFailed, false, "the dummy backend has not failed a check");
                    const message = findItem(page.header, item => item.objectName === "checkFailedMessage");
                    verify(message !== null && !message.visible && !page.checkFailed, "nothing says that the check failed");
                    compare(page.state, "has-updates", "the dummy backend has updates");
                    page.checkFailed = true;
                },
                () => {
                    const message = findItem(page.header, item => item.objectName === "checkFailedMessage");
                    verify(message.visible, "the page says above the list that it could not check for updates");
                    compare(message.text, i18ndc("emporium", "@info above the list of updates", "Could not check for updates. These are the updates that were already known."), "in these words");
                    compare(page.state, "has-updates", "and still lists the updates");
                    verify(page.updateModel.rowCount() > 0, "they are there: " + page.updateModel.rowCount());
                    page.checkFailed = false;
                },
                () => {
                    verify(!findItem(page.header, item => item.objectName === "checkFailedMessage").visible, "a check that works takes the message away");
                    page.checkFailed = Qt.binding(() => app.updatesCheckFailed);
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 20 (owner, 25 Dec. 2026): the page opens while the updates are searched for, and
            // says so with a sign that turns. The dummy backend always has its list: the path sets
            // what the page reads (app.updatesSearching, from the backend). The real cases:
            // tools/tests/real/UpdatesOpening.qml.
            name: "Updates: until the first list came, a sign that turns says \"Fetching updates…\", nothing says \"Up to date\", nothing can be updated, and Alt+E leaves the page; then the list is back",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topUpdateComp,
                () => {
                    if (page.state === "fetching") {
                        return "again";
                    }
                    compare(app.updatesSearching, false, "the dummy backend has nothing to wait for");
                    compare(page.state, "has-updates", "the page lists the updates");
                    verify(!findItem(page, item => item.objectName === "updatesLoading").visible, "without the sign");
                    page.listToCome = true;
                },
                () => {
                    compare(page.state, "fetching", "a list is to come: the page searches");
                    const sign = findItem(page, item => item.objectName === "updatesLoading");
                    verify(sign.visible, "the sign shows");
                    verify(findItem(sign, item => item.running === true && item.visible) !== null, "it turns");
                    const text = i18ndc("plasma-discover", "@info", "Fetching updates…");
                    verify(findItem(sign, item => item.text === text && item.visible) !== null, "it says: " + text);
                    compare(sign.Accessible.name, text, "a screen reader reads the same");
                    verify(findItem(page, item => item.text === i18ndc("plasma-discover", "@info", "Up to date") && item.visible) === null, "nothing says \"Up to date\"");
                    verify(findItem(page, item => typeName(item) === "ProgressBar" && item.visible) === null, "and there is no progress bar");
                    compare(page.updatesView.opacity, 0, "the list is hidden");
                    verify(!page.readyToUpdate && !page.actions[0].enabled, "\"Update All\" is off");
                    key(Qt.Key_E, Qt.AltModifier);
                },
                () => {
                    compare(appRoot.currentTopLevel, appRoot.topBrowsingComp, "Alt+E leaves the page while it searches");
                    appRoot.currentTopLevel = appRoot.topUpdateComp;
                },
                () => {
                    // The program keeps the page: the end of the search, then
                    page.listToCome = Qt.binding(() => app.updatesSearching);
                },
                () => {
                    if (page.state === "fetching") {
                        return "again";
                    }
                    compare(page.state, "has-updates", "the list is there when it searches no more");
                    verify(!findItem(page, item => item.objectName === "updatesLoading").visible, "and the sign is gone");
                    verify(page.actions[0].enabled, "\"Update All\" is on");
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 16, point 3 (V1 audit, V1-CPP-12): a removal that another installed package
            // forbids is not started; the task says why (Transaction::refused, RemovalBlockers.h)
            // and the window shows the sentence in a dialog. The dummy backend refuses nothing:
            // the path sends the signal of a task of its own. The real case:
            // tools/tests/real/remove-required.qml.
            name: "A task that was refused says why in a dialog, in plain text; Escape closes it, and Space on its button too",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topInstalledComp,
                () => {
                    root.otherResource = page.model.data(page.model.index(page.model.rowCount() - 1, 0), Discover.ResourcesProxyModel.ApplicationRole);
                    Discover.ResourcesModel.removeApplication(root.otherResource);
                },
                () => {
                    const task = Discover.TransactionModel.transactionFromResource(root.otherResource);
                    verify(task !== null, "a task runs");
                    task.refused("Cannot remove 'Konsole <b>'", "Konsole cannot be removed: <img src=\"x.png\"> & plasma-workspace need it. Nothing was removed.");
                    task.cancel();
                },
                () => {
                    const explanation = refusedExplanation();
                    verify(explanation !== null, "the dialog is open");
                    compare(explanation.text, "Konsole cannot be removed: <img src=\"x.png\"> & plasma-workspace need it. Nothing was removed.", "its sentence");
                    compare(explanation.textFormat, Text.PlainText, "shown as it is written");
                    verify(root.otherResource.isInstalled, "the task was cancelled: the application is still installed");
                    key(Qt.Key_Escape);
                },
                () => {
                    verify(refusedExplanation() === null, "Escape closes the dialog");
                    Discover.ResourcesModel.removeApplication(root.otherResource);
                },
                () => {
                    const task = Discover.TransactionModel.transactionFromResource(root.otherResource);
                    verify(task !== null, "a task runs again");
                    task.refused("Cannot remove 'Konsole'", "Konsole cannot be removed: plasma-workspace needs it. Nothing was removed.");
                    task.cancel();
                },
                () => {
                    verify(refusedExplanation() !== null, "the dialog is open again");
                    verify(appRoot.activeFocusItem?.text !== undefined && typeName(appRoot.activeFocusItem).includes("Button"), "its button has the keyboard focus: " + typeName(appRoot.activeFocusItem));
                    key(Qt.Key_Space);
                },
                () => {
                    verify(refusedExplanation() === null, "Space on the button closes the dialog");
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 14, point 9 (owner, 2026-12-10): "a harmonious banner that stands out, the logo
            // in the middle; under the screenshots the text looks like old HTML without
            // formatting". The buttons: the owner asked for them at the bottom left of the banner
            // (2026-12-10), then, after the acceptance test of 2026-12-17, at the right, as
            // before lot 14: one under the other, as wide as each other, the main one higher.
            name: "Application page: the icon is in the middle of the banner and the buttons at its right, one under the other, at the right edge of the tiles, reached by Tab before the tiles; on a narrow window they are under the name, over the width; the banner stands out and its text stays readable in light and dark; the description is formatted (paragraphs, lists, the plain text of a package) in a column of limited width",
            steps: [
                () => {
                    root.widthBefore = appRoot.width;
                    appRoot.width = Kirigami.Units.gridUnit * 80;
                    // An installed application that can be started: its banner has two buttons,
                    // Remove and Launch (the paths above install and remove applications)
                    appRoot.currentTopLevel = appRoot.topInstalledComp;
                },
                () => {
                    let installed = null;
                    for (let row = 0; row < Math.min(page.model.rowCount(), 200) && installed === null; row++) {
                        const resource = page.model.data(page.model.index(row, 0), Discover.ResourcesProxyModel.ApplicationRole);
                        if (resource && resource.isInstalled && resource.canExecute && resource.type === Discover.AbstractResource.Application) {
                            installed = resource;
                        }
                    }
                    verify(installed !== null, "the Installed page lists an installed application that can be started");
                    root.bannerApplication = installed.url;
                    app.openApplication(root.bannerApplication);
                },
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of the application");
                    verify(page.application.isInstalled, "of an installed application");
                    const icon = findItem(page, item => item.source !== undefined && item.source === page.application.icon && item.width >= Kirigami.Units.iconSizes.huge && item.visible);
                    verify(icon !== null, "the banner shows the icon of the application");
                    // The banner: the coloured surface behind the icon, as wide as the page
                    let banner = icon.parent;
                    while (banner && !(banner.color !== undefined && banner.border !== undefined && banner.width >= page.width * 0.9)) {
                        banner = banner.parent;
                    }
                    verify(banner !== null, "the icon is on the banner");
                    const iconMiddle = icon.mapToItem(banner, icon.width / 2, 0).x;
                    verify(Math.abs(iconMiddle - banner.width / 2) <= 2, `the icon is in the middle of the banner: its middle is at ${iconMiddle}, the middle of the banner at ${banner.width / 2}`);
                    const button = findItem(page, item => item.objectName === "installOrRemoveButton" && item.visible);
                    verify(button !== null, "the banner has the Install or Remove button");
                    // The buttons are at the right, as on Main before lot 14: they end at the
                    // right edge of the middle column, the one of the information tiles
                    const tiles = findItem(page, item => item.objectName === "informationTiles");
                    verify(tiles !== null, "the page has the information tiles");
                    const rightEdge = item => item.mapToItem(page, item.width, 0).x;
                    verify(Math.abs(rightEdge(button) - rightEdge(tiles)) <= 2,
                           `the Install or Remove button ends at the right edge of the middle column, the one of the information tiles: ${rightEdge(button)} and ${rightEdge(tiles)}`);
                    const buttonAt = button.mapToItem(banner, 0, 0);
                    verify(buttonAt.x > iconMiddle + icon.width / 2, `it is at the right of the icon: ${buttonAt.x}, the icon ends at ${iconMiddle + icon.width / 2}`);
                    // The block of the buttons: beside the icon and the name, one under the other,
                    // as wide as each other, 14 grid units at least, the main one higher
                    const actions = findItem(page, item => item.objectName === "bannerActions" && item.visible);
                    verify(actions !== null, "the banner has the block of the buttons");
                    const actionsAt = actions.mapToItem(banner, 0, 0);
                    verify(Math.abs(actionsAt.y + actions.height / 2 - banner.height / 2) <= Kirigami.Units.gridUnit,
                           `the block is beside the icon and the name, in the middle of the height of the banner: its middle is at ${actionsAt.y + actions.height / 2} of ${banner.height}`);
                    const buttons = Array.from(actions.children).filter(child => child.visible && child.height > 0);
                    compare(buttons.length, 2, "the buttons of an installed application that has one source: Remove and Launch");
                    for (let index = 0; index < buttons.length; index++) {
                        compare(Math.round(buttons[index].width), Math.round(actions.width), `button ${index + 1} is as wide as the block`);
                        if (index > 0) {
                            verify(buttons[index].y >= buttons[index - 1].y + buttons[index - 1].height, `button ${index + 1} is under button ${index}`);
                        }
                    }
                    verify(actions.width >= Kirigami.Units.gridUnit * 14, `the block is at least 14 grid units wide: ${actions.width}`);
                    verify(buttons[0].height > buttons[1].height, `the main button is higher than the other: ${buttons[0].height} and ${buttons[1].height}`);
                    // The name is still in the middle of the banner
                    const name = findItem(banner, item => item.text === page.application.name && item.level === 1);
                    verify(name !== null, "the banner has the name of the application");
                    const nameMiddle = name.mapToItem(banner, name.width / 2, 0).x;
                    verify(Math.abs(nameMiddle - banner.width / 2) <= 2, `the name is in the middle of the banner: its middle is at ${nameMiddle}, the middle of the banner at ${banner.width / 2}`);
                    // Colours: the banner is not the plain background, and its text can be read
                    verify(!Qt.colorEqual(banner.color, page.Kirigami.Theme.backgroundColor), "the banner stands out from the background of the page");
                    verify(page.contrast(banner.color, Kirigami.Theme.textColor) >= 4.5, `the text of the banner has a contrast of at least 4.5 to 1: ${page.contrast(banner.color, Kirigami.Theme.textColor)}`);
                    // The same for the worst colours an icon can have, on the light and the dark Breeze
                    const light = { background: "#fcfcfc", text: "#232629" };
                    const dark = { background: "#1b1e20", text: "#fcfcfc" };
                    for (const scheme of [light, dark]) {
                        for (const accent of ["#000000", "#ffffff", "#ffff00", "#0000ff", "#ff0000", "#3daee9"]) {
                            const tinted = page.bannerTint(scheme.background, accent, scheme.text);
                            verify(page.contrast(tinted, scheme.text) >= 4.5, `contrast of ${scheme.text} on a banner tinted with ${accent} over ${scheme.background}: ${page.contrast(tinted, scheme.text)}`);
                        }
                    }
                    verify(Math.abs(page.contrast("#000000", "#ffffff") - 21) < 0.01, "the contrast of black on white is 21 to 1");
                    // Tab reaches the Install or Remove button before anything else of the page
                    page.forceActiveFocus(Qt.TabFocusReason);
                    let reached = false;
                    let tilesBefore = 0;
                    for (let presses = 0; presses < 30 && !reached; presses++) {
                        key(Qt.Key_Tab);
                        reached = appRoot.activeFocusItem === button;
                        if (typeName(appRoot.activeFocusItem) === "SoukInfoTile") {
                            tilesBefore++;
                        }
                    }
                    verify(reached, "Tab reaches the Install or Remove button");
                    compare(tilesBefore, 0, "before the information tiles");
                    // The page is opened again on a narrow window rather than made narrow:
                    // CarouselInlineView.qml of Discover reports binding loops when the window
                    // shrinks under an open page (the same on Main, docs/internal/STATE.md)
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
                () => {
                    // A narrow window: 468 pixels with the fonts of the bench
                    appRoot.width = Kirigami.Units.gridUnit * 26;
                    app.openApplication(root.bannerApplication);
                },
                () => {
                    compare(typeName(page), "SoukApplicationPage", "narrow window: page of the application");
                    // Narrow window: the buttons go under the name and take the width, as on Main
                    const banner = findItem(page, item => item.objectName === "applicationBanner");
                    const actions = findItem(page, item => item.objectName === "bannerActions" && item.visible);
                    verify(banner !== null && actions !== null, "narrow window: the banner still has the block of the buttons");
                    const name = findItem(banner, item => item.text === page.application.name && item.level === 1);
                    const actionsAt = actions.mapToItem(banner, 0, 0);
                    verify(actionsAt.y >= name.mapToItem(banner, 0, name.height).y, `narrow window: the block of the buttons is under the name: ${actionsAt.y}`);
                    verify(actions.width > banner.width - Kirigami.Units.gridUnit * 5, `narrow window: it takes the width: ${actions.width} of ${banner.width}`);
                    verify(Math.abs(actionsAt.x + actions.width / 2 - banner.width / 2) <= 2, "narrow window: in the middle");
                    const buttons = Array.from(actions.children).filter(child => child.visible && child.height > 0);
                    compare(buttons.length, 2, "narrow window: Remove and Launch");
                    compare(Math.round(buttons[0].width), Math.round(actions.width), "narrow window: Remove takes the width of the block");
                    compare(Math.round(buttons[1].width), Math.round(actions.width), "narrow window: Launch too");
                    verify(buttons[1].y >= buttons[0].y + buttons[0].height, "narrow window: Launch is under Remove");
                    const nameMiddle = name.mapToItem(banner, name.width / 2, 0).x;
                    verify(Math.abs(nameMiddle - banner.width / 2) <= 2, `narrow window: the name is still in the middle: ${nameMiddle} of ${banner.width}`);
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
                () => {
                    appRoot.width = Kirigami.Units.gridUnit * 80;
                    app.openApplication(root.bannerApplication);
                },
                () => {
                    compare(typeName(page), "SoukApplicationPage", "wide window again: page of the application");
                    const text = findItem(page, item => item.objectName === "applicationDescription");
                    verify(text !== null && text.visible, "the page has the description");
                    verify(text.width <= Kirigami.Units.gridUnit * 50, `wide window: the description is a column of limited width: ${text.width}`);
                    verify(typeof text.format === "function", "the description is formatted by the page");
                    // What AppStream gives: paragraphs and lists
                    const markup = text.format("<p>One &amp; two</p><ul><li>First</li><li>Second</li></ul><p>Three <em>four</em> <code>five</code></p>");
                    compare((markup.match(/<p /g) ?? []).length, 2, "two paragraphs stay two paragraphs");
                    compare((markup.match(/<li /g) ?? []).length, 2, "the two items of the list stay");
                    verify(markup.includes("<ul") && markup.includes("<em>four</em>") && markup.includes("<code>five</code>") && markup.includes("One &amp; two"), "with their list, emphasis and code: " + markup);
                    verify(markup.includes("margin-bottom") && markup.includes("line-height"), "each with room under it and between its lines");
                    // What a package without AppStream metadata gives: plain text, cut at 72 columns
                    const plain = text.format("First line of a package\ndescription, cut by hand.\n\nSecond paragraph, with < and &:\n- one item\n- another item\n  that goes on");
                    compare((plain.match(/<p /g) ?? []).length, 2, "plain text: a blank line makes a new paragraph");
                    verify(plain.includes("First line of a package description, cut by hand."), "the lines of a paragraph are joined: " + plain);
                    compare((plain.match(/<li /g) ?? []).length, 2, "lines that start with a dash make a list");
                    verify(plain.includes("another item that goes on"), "an item goes on over an indented line");
                    verify(plain.includes("&lt; and &amp;:"), "and the text stays text");
                    // Bad input: what a catalog should never have
                    const bad = text.format('<p onclick="x()">A<script>alert(1)</script><img src="http://example.org/spy.png"><a href="javascript:x()">B</a><a href="https://example.org/">C</a></p><table><tr><td>D</td></tr></table>');
                    verify(!/script|alert|onclick|<img|javascript|<table|<td/i.test(bad), "scripts, pictures, handlers and tables are left out: " + bad);
                    verify(bad.includes("A") && bad.includes("B") && bad.includes('<a href="https://example.org/">C</a>') && bad.includes("D"), "the text and the web links stay");
                    compare(text.format(""), "", "no description: nothing");
                    const huge = text.format("<p>" + "word ".repeat(40000) + "</p>");
                    verify(huge.length < 40000, `a description of 200000 characters is cut: ${huge.length}`);
                    verify(text.format("<p>unclosed <em>markup").includes("unclosed"), "markup that is not closed still shows its text");
                    // Lot 14, point 11: the page tells a description in English from one in the
                    // language of the session. The texts are those of Flathub for Firefox and
                    // for KMines in French (the catalog read on the bench, 2026-12-16).
                    verify(text.looksEnglish("<p>When it comes to your life online, you have a choice: accept the factory settings or put your privacy first. When you choose Firefox as your default browser, you're choosing to protect your data while supporting an independent tech company.</p>"),
                           "the description of Firefox on Flathub is in English");
                    verify(!text.looksEnglish("<p>KMines est un jeu dans le style du démineur. L'objectif est de révéler tous les carrés sans faire exploser de mine. Lorsqu'une mine explose, la partie est terminée.</p>"),
                           "the French description of KMines is not");
                    verify(!text.looksEnglish("<p>KMines ist ein klassisches Minesweeper-Spiel. Das Ziel ist es, alle Felder aufzudecken, ohne eine Mine auszulösen. Wenn eine Mine explodiert, ist das Spiel vorbei.</p>"),
                           "nor a German one");
                    verify(!text.looksEnglish("Browse the Web") && !text.looksEnglish(""), "a few words are not enough to tell: nothing is said");
                    verify(!text.looksEnglish("<p>" + "x ".repeat(100000) + "</p>"), "a text of 200000 characters without a word of English is not English either");
                    const translated = findItem(page, item => item.objectName === "translatedComment");
                    verify(translated !== null && !translated.visible, "in an English session the page adds no line above the description");
                    appRoot.width = root.widthBefore;
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            name: "The icon of an inline message can be found, so that a message about work in progress can turn it",
            steps: [
                () => {
                    root.inlineMessage = Qt.createQmlObject('import org.kde.kirigami as Kirigami; Kirigami.InlineMessage { visible: true; text: "test"; icon.name: "view-refresh"; width: 300 }', appRoot.contentItem);
                },
                () => {
                    const icons = Array.from(root.inlineMessage.contentItem?.children ?? []).filter(child => child instanceof Kirigami.Icon);
                    compare(icons.length, 1, "Kirigami icons among the children of the content of an InlineMessage (DiscoverInlineMessage.qml relies on it)");
                    root.inlineMessage.destroy();
                    root.inlineMessage = null;
                },
            ],
        },
        {
            // What preferInstalledSource() does with two real sources is checked on the real
            // backends (docs/internal/STATE.md); here: the message it shows and its keyboard path
            name: "An application installed from a plain package: the page says so, Tab and Space lead to that package",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topInstalledComp,
                () => {
                    root.otherResource = page.model.data(page.model.index(0, 0), Discover.ResourcesProxyModel.ApplicationRole);
                    verify(root.otherResource !== null && root.otherResource !== undefined, "a resource of the dummy backend to stand for the package");
                    app.openApplication("dummy://dummy.1");
                },
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of the application");
                    const message = findItem(page, item => item.objectName === "installedPackageMessage");
                    verify(message !== null, "the page has the message");
                    verify(!message.visible, "hidden while no other source has the application installed");
                    root.pageBefore = page;
                    page.installedPackage = root.otherResource;
                },
                () => {
                    const message = findItem(page, item => item.objectName === "installedPackageMessage");
                    verify(message.visible, "the message shows");
                    verify(message.text.indexOf(root.otherResource.packageName) >= 0, "it names the package: " + message.text);
                    page.forceActiveFocus(Qt.TabFocusReason);
                    let reached = false;
                    for (let presses = 0; presses < 30 && !reached; presses++) {
                        key(Qt.Key_Tab);
                        for (let item = appRoot.activeFocusItem; item && !reached; item = item.parent) {
                            reached = item === message;
                        }
                    }
                    verify(reached, "Tab reaches the button of the message");
                    key(Qt.Key_Space);
                },
                () => {
                    verify(page !== root.pageBefore, "Space opened another page");
                    compare(typeName(page), "SoukApplicationPage", "the page of the package");
                    compare(page.application, root.otherResource, "resource of that page");
                    root.pageBefore.installedPackage = null;
                },
            ],
        },
        {
            // Lot 16, point 5 (V1 audit, V1-UI-03): while Flatpak has no repository, its backend
            // lists one placeholder named "-", without an identifier and disabled. The Sources
            // page showed it as a source: a greyed switch drawn "on". The dummy backend has no
            // such row: the path makes the row of the page with what the model gives for it.
            name: "Sources: a row without an identifier (the \"-\" of Flatpak without a repository) is not shown, on the simple page and in the advanced settings; a source with one is",
            steps: [
                () => {
                    const component = Qt.createComponent("qrc:/qt/qml/org/kde/discover/qml/SoukSourceDelegate.qml");
                    verify(component.status === Component.Ready, `the row of a source loads: ${component.errorString()}`);
                    const backend = Discover.SourcesModel.sources[0];
                    const placeholder = { display: "-", enabled: false, sourcesBackend: backend };
                    const source = { display: "My Repository", sourceId: "my-repository", enabled: true, checkState: Qt.Checked, sourcesBackend: backend };
                    for (const advanced of [false, true]) {
                        const where = advanced ? "advanced settings" : "simple page";
                        const hidden = component.createObject(appRoot.contentItem, { index: 0, model: placeholder, backend, advanced });
                        verify(hidden !== null, "the row is made");
                        verify(!hidden.visible, `${where}: the row "-" without an identifier is not shown`);
                        hidden.destroy();
                        const shown = component.createObject(appRoot.contentItem, { index: 0, model: source, backend, advanced });
                        verify(shown.visible, `${where}: a source with an identifier is shown`);
                        compare(shown.text, "My Repository", "under its name");
                        shown.destroy();
                    }
                },
            ],
        },
        {
            // Lot 16, point 6 (V1 audit, V1-UI-04): the repositories of the distribution come from
            // PackageKit later than the rest; until then the page ended after the card of Flatpak.
            // Here the dummy backend plays the late one: without a source it "loads".
            name: "Sources: while the backend of the repositories has listed none, a sign of loading turns under the other cards; it goes once a repository is listed",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topSourcesComp,
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page of the sources");
                    const sign = findItem(page, item => item.objectName === "repositoriesLoading");
                    verify(sign !== null && !sign.visible && !page.repositoriesLoading, "no sign of loading when the repositories are listed");
                    const backend = Discover.SourcesModel.sources[0];
                    root.removedSources = [];
                    const model = backend.sources;
                    for (let row = 0; row < model.rowCount(); row++) {
                        root.removedSources.push(model.data(model.index(row, 0), Discover.AbstractSourcesBackend.IdRole));
                    }
                    verify(root.removedSources.length > 0, "the dummy backend has sources: " + root.removedSources.join(" "));
                    root.sourcesBackend = backend;
                    page.lateBackends = [backend.resourcesBackend.name];
                    for (const id of root.removedSources) {
                        backend.removeSource(id);
                    }
                },
                () => {
                    const sign = findItem(page, item => item.objectName === "repositoriesLoading");
                    verify(page.repositoriesLoading && sign.visible, "the backend lists no source yet: the sign of loading shows");
                    const turning = findItem(sign, item => item.running === true);
                    verify(turning !== null, "and it turns");
                    compare(findItem(sign, item => item.text !== undefined).text, i18ndc("plasma-discover", "State being fetched", "Loading…"), "with the word of Discover for it");
                    root.sourcesBackend.addSource(root.removedSources[0]);
                },
                () => {
                    verify(!page.repositoriesLoading && !findItem(page, item => item.objectName === "repositoriesLoading").visible, "a first source is listed: the sign is gone");
                    for (const id of root.removedSources.slice(1)) {
                        root.sourcesBackend.addSource(id);
                    }
                    page.lateBackends = ["packagekit-backend"];
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            name: "Sources: Tab reaches a source and Space toggles it",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topSourcesComp,
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page of the sources");
                    verify(!page.generalTab, "the Sources section");
                    key(Qt.Key_F, Qt.ControlModifier);
                    let source = null;
                    for (let presses = 0; presses < 20 && !source; presses++) {
                        key(Qt.Key_Tab);
                        const focused = appRoot.activeFocusItem;
                        if (focused && focused.objectName.startsWith("source-")) {
                            source = focused;
                        }
                    }
                    verify(source !== null, "Tab reaches the switch of a source");
                    root.sourceSwitch = source;
                    root.sourceWasChecked = source.checked;
                    key(Qt.Key_Space);
                },
                () => {
                    compare(root.sourceSwitch.checked, !root.sourceWasChecked, "state of the source after Space");
                    key(Qt.Key_Space);
                },
                () => compare(root.sourceSwitch.checked, root.sourceWasChecked, "state of the source after a second Space"),
            ],
        },
        {
            // The dummy backend gets sources named like those of Mageia 10 and of fwupd
            // (/etc/yum.repos.d of a mageia:10 image, /etc/fwupd/remotes.d): Mageia and the
            // firmware remote "lvfs" on, the rest off, as on a new Mageia 10.
            name: "Sources: one switch turns the four repositories of the non-free software and codecs on, one after the other, then off; a part alone is shown and aligned",
            steps: [
                () => {
                    appRoot.currentTopLevel = appRoot.topSourcesComp;
                    const backend = Discover.SourcesModel.sources[0];
                    for (const id of root.mageiaSources) {
                        verify(backend.addSource(id), "source added to the dummy backend: " + id);
                    }
                },
                () => {
                    for (const id of root.mageiaSources) {
                        if (!/^(mageia|updates)-x86_64$|^lvfs$|^vendor-directory$/.test(id)) {
                            setSource(id, false);
                        }
                    }
                },
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page of the sources");
                    compare(page.shownSections.map(section => section.id).join(","), "distribution,32bit,firmware", "cards of the groups");
                    compare(page.groupState("distribution"), "on", "Mageia and its updates");
                    compare(page.groupState("nonfree"), "off", "non-free software and codecs on a new system");
                    compare(page.groupState("32bit"), "off", "32-bit on a new system");
                    compare(page.groupState("firmware"), "on", "firmware");
                    compare(page.otherSourcesOn, 10, "sources of the advanced settings that are on (the ten DummySource)");
                    const info = findItem(page, item => item.objectName === "groupInfo-distribution" && item.visible);
                    verify(info !== null, "Mageia is shown as an information");
                    verify(findItem(page, item => item.objectName === "groupRepair-distribution" && item.visible) === null, "without a button while it is all on");
                    verify(findItem(page, item => item.objectName === "source-lvfs-testing" && item.visible) === null, "lvfs-testing is not on the main page");
                    verify(findItem(page, item => item.objectName === "source-DummySource0" && item.visible) === null, "nor are the sources without a group");
                    // count the refreshes the page asks for, instead of running one (15 s and a dialog on the dummy backend)
                    root.refreshRequests = 0;
                    page.refreshesLists = false;
                    page.refreshWanted.connect(() => root.refreshRequests++);
                    verify(tabTo("group-nonfree"), "Tab reaches the switch of the non-free software and codecs");
                    verify(!appRoot.activeFocusItem.checked, "it is off");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(page.groupState("nonfree"), "on", "the group after Space");
                    for (const id of ["mageia-x86_64-nonfree", "updates-x86_64-nonfree", "mageia-x86_64-tainted", "updates-x86_64-tainted"]) {
                        verify(page.sourceById(id).on, id + " is on");
                    }
                    compare(page.chainGroup, "", "the work is over");
                    compare(page.groupState("32bit-nonfree"), "off", "the 32-bit group was not touched");
                    compare(root.refreshRequests, 1, "refreshes asked for once the repositories are on");
                    compare(appRoot.activeFocusItem?.objectName, "group-nonfree", "the switch kept the focus");
                    verify(appRoot.activeFocusItem.checked, "and is checked");
                    setSource("updates-x86_64-tainted", false);
                },
                () => {
                    compare(page.groupState("nonfree"), "mixed", "one repository off: the group is mixed");
                    const groupSwitch = findItem(page, item => item.objectName === "group-nonfree");
                    verify(!groupSwitch.checked, "a mixed group is not shown as on");
                    verify(groupSwitch.description.length > groupSwitch.parent.group.description.length, "and its description says so: " + groupSwitch.description);
                    verify(tabTo("group-nonfree"), "Tab reaches the switch again");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(page.groupState("nonfree"), "on", "Space on a mixed group turns all of it on");
                    compare(root.refreshRequests, 2, "refreshes asked for");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(page.groupState("nonfree"), "off", "Space on a group that is on turns all of it off");
                    verify(!appRoot.activeFocusItem.checked, "the switch shows it");
                    compare(root.refreshRequests, 2, "no refresh after turning repositories off");
                    setSource("updates-x86_64", false);
                },
                () => {
                    compare(page.groupState("distribution"), "mixed", "updates of Mageia off");
                    verify(tabTo("groupRepair-distribution"), "a button shows, and Tab reaches it");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(page.groupState("distribution"), "on", "the button turned the updates of Mageia back on");
                },
            ],
        },
        {
            // Group switch lot: the dummy backend changes its sources at once and says nothing of
            // the end of a change; here the test holds back the second (or third) change of the
            // group and speaks for the backend, as PackageKit does (sourceChangeReported):
            // "working" for minutes, then "done"; "failed" (a password refused); or nothing.
            name: "Sources: a group waits for the end of each change, however long; when one is refused the group stops there, its line says how far it went, and Space goes on with the rest in the same direction",
            steps: [
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page of the sources");
                    compare(page.groupState("nonfree"), "off", "the non-free group is off");
                    // The safety net in 300 ms instead of 10 minutes: past it, a change that works still counts
                    page.chainQuietMs = 300;
                    Discover.SourcesModel.dataChanged.connect(root.holdChange);
                    root.holdAt = 1;
                    root.holdReport = "working";
                    verify(tabTo("group-nonfree"), "Tab reaches the switch of the non-free software and codecs");
                    key(Qt.Key_Space);
                },
                () => {
                    verify(root.heldId.length > 0, "the second change was held back");
                    compare(page.chainGroup, "nonfree", "the group works");
                    const groupSwitch = findItem(page, item => item.objectName === "group-nonfree");
                    verify(groupSwitch.busy, "the switch shows the work");
                    compare(groupSwitch.busyText, "2 of 4", "at the second repository");
                    // A message of the backend about another call does not stop a change that works
                    Discover.SourcesModel.sources[0].passiveMessage("a message about another call");
                },
                () => {
                    compare(page.chainGroup, "nonfree", `the group still waits, ${root.settle * 2} ms later, past the safety net of 300 ms`);
                    Discover.SourcesModel.sources[0].sourceChangeReported(root.heldId, "done");
                    setSource(root.heldId, true);
                },
                () => {
                    compare(page.chainGroup, "", "the work is over");
                    compare(page.groupState("nonfree"), "on", "the four repositories are on");
                    const groupSwitch = findItem(page, item => item.objectName === "group-nonfree");
                    verify(groupSwitch.checked && groupSwitch.description.indexOf("Stopped") < 0, "the switch is on, its line as usual: " + groupSwitch.description);
                    compare(appRoot.activeFocusItem?.objectName, "group-nonfree", "the switch kept the focus");
                    root.refreshRequests = 0;
                    // Turning off: the second change refused
                    root.heldId = "";
                    root.holdAt = 1;
                    root.holdReport = "failed";
                    key(Qt.Key_Space);
                },
                () => {
                    verify(root.heldId.length > 0, "the second change was refused");
                    compare(page.chainGroup, "", "the group stopped there");
                    compare(page.groupState("nonfree"), "mixed", "one repository is off, three are on");
                    const groupSwitch = findItem(page, item => item.objectName === "group-nonfree");
                    verify(!groupSwitch.checked && !groupSwitch.busy, "the switch shows the group as not on, without work");
                    verify(groupSwitch.description.indexOf("Stopped before the end: 1 of 4 repositories is off.") >= 0, "its line says how far it went: " + groupSwitch.description);
                    compare(appRoot.activeFocusItem?.objectName, "group-nonfree", "the switch kept the focus");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(page.groupState("nonfree"), "off", "Space went on with the rest: off, not on");
                    const groupSwitch = findItem(page, item => item.objectName === "group-nonfree");
                    verify(!groupSwitch.checked && groupSwitch.description.indexOf("Stopped") < 0, "the switch is off, its line as usual: " + groupSwitch.description);
                    // Turning on: the third change gets no word from the backend at all
                    root.heldId = "";
                    root.holdAt = 2;
                    root.holdReport = "";
                    key(Qt.Key_Space);
                },
                () => {
                    if (page.chainGroup !== "") {
                        return "again";
                    }
                    verify(root.heldId.length > 0, "the third change was held back");
                    compare(page.groupState("nonfree"), "mixed", "after the safety net, two are on");
                    const groupSwitch = findItem(page, item => item.objectName === "group-nonfree");
                    verify(groupSwitch.description.indexOf("Stopped before the end: 2 of 4 repositories are on.") >= 0, "its line says how far it went: " + groupSwitch.description);
                    compare(root.refreshRequests, 0, "no refresh of the lists after a group that stopped");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(page.groupState("nonfree"), "on", "Space went on with the rest: on");
                    compare(root.refreshRequests, 1, "the lists are refreshed once the group is on");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(page.groupState("nonfree"), "off", "and off again, for the next tests");
                    Discover.SourcesModel.dataChanged.disconnect(root.holdChange);
                    page.chainQuietMs = 10 * 60000;
                },
            ],
        },
        {
            name: "Sources: the 32-bit section has two switches, off on a new system; each one turns on its own repositories",
            steps: [
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page of the sources");
                    verify(tabTo("group-32bit"), "Tab reaches the 32-bit switch");
                    verify(!appRoot.activeFocusItem.checked, "off");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(page.groupState("32bit"), "on", "32-bit after Space");
                    verify(page.sourceById("mageia-i686").on && page.sourceById("updates-i686").on, "the 32-bit repository and its updates");
                    compare(page.groupState("32bit-nonfree"), "off", "the non-free 32-bit group is another switch");
                    verify(tabTo("group-32bit-nonfree"), "Tab reaches the second 32-bit switch");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(page.groupState("32bit-nonfree"), "on", "non-free 32-bit after Space");
                },
            ],
        },
        {
            name: "Sources: Tab and Space open the advanced settings, which list every source with a plain name and its technical name; Space toggles one",
            steps: [
                () => {
                    verify(tabTo("advancedSettings"), "Tab reaches the button of the advanced settings");
                    key(Qt.Key_Space);
                },
                () => {
                    compare(typeName(page), "SoukSourcesAdvancedPage", "page opened by the button");
                    compare(appRoot.pageStack.depth, 2, "on top of the Sources page");
                    const testing = findItem(page, item => item.objectName === "source-updates_testing-x86_64" && item.visible);
                    verify(testing !== null, "the testing repository is listed");
                    verify(testing.text !== "updates_testing-x86_64", "under a plain name: " + testing.text);
                    verify(testing.description.indexOf("updates_testing-x86_64") >= 0, "with its technical name: " + testing.description);
                    verify(findItem(page, item => item.objectName === "source-lvfs-testing" && item.visible) !== null, "and so is lvfs-testing");
                    verify(findItem(page, item => item.objectName === "source-DummySource0" && item.visible) !== null, "and a source nobody described");
                    verify(!testing.checked, "testing is off");
                    verify(tabTo("source-updates_testing-x86_64"), "Tab reaches it");
                    key(Qt.Key_Space);
                },
                () => {
                    const testing = findItem(page, item => item.objectName === "source-updates_testing-x86_64");
                    verify(testing.checked, "Space turned it on, alone");
                    key(Qt.Key_Space);
                },
                () => {
                    verify(!findItem(page, item => item.objectName === "source-updates_testing-x86_64").checked, "and off again");
                    // back to the Sources page, then leave the dummy backend as it was
                    appRoot.pageStack.goBack();
                },
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page after going back");
                    const backend = Discover.SourcesModel.sources[0];
                    for (const id of root.mageiaSources) {
                        backend.removeSource(id);
                    }
                },
                () => compare(page.shownSections.length, 0, "no group is left without their sources"),
            ],
        },
        {
            // Lot 12 (owner, 2026-12-12): the switch of the non-free repositories moved before the work
            // was over and nothing showed that it had started. SoukSwitchRow.qml is the line used for
            // the groups and for Flathub; the dummy backend changes its sources at once, so the line
            // is driven here as a slow backend would drive it.
            name: "A switch for something slow: it shows a sign of work at once, moves once at the end (both ways), stays put when the change is refused; Space asks",
            steps: [
                () => {
                    const component = Qt.createComponent("qrc:/qt/qml/org/kde/discover/qml/SoukSwitchRow.qml");
                    verify(component.status === Component.Ready, `the line loads: ${component.errorString()}`);
                    root.switchRow = component.createObject(appRoot.contentItem, { width: 400, text: "test", busyText: "2 of 4" });
                    verify(root.switchRow !== null, "the line is created");
                    root.switchRow.toggled.connect(() => root.switchAsked++);
                    root.switchAsked = 0;
                    root.switchRow.forceActiveFocus(Qt.TabFocusReason);
                },
                () => {
                    const sign = findItem(root.switchRow, item => item.objectName === "busySign");
                    verify(!root.switchRow.checked && !sign.visible, "off and idle at first");
                    key(Qt.Key_Space);
                    compare(root.switchAsked, 1, "times Space asked for the other state");
                    verify(!root.switchRow.checked, "asking moves nothing by itself");
                    // turning on: 4 repositories, one after the other
                    root.switchRow.busy = true;
                    verify(sign.visible, "the sign of work shows as soon as the work starts");
                    verify(findItem(sign, item => item.text === "2 of 4") !== null, "with the count next to it");
                    root.switchRow.on = true;
                    verify(!root.switchRow.checked, "the system says on before the end: the switch has not moved");
                    root.switchRow.busy = false;
                    verify(root.switchRow.checked && !sign.visible, "at the end it moves, and the sign goes");
                    // turning off: the group is no longer all on after the first repository
                    root.switchRow.busy = true;
                    root.switchRow.on = false;
                    verify(root.switchRow.checked, "turning off: still shown as on while the work lasts");
                    root.switchRow.busy = false;
                    verify(!root.switchRow.checked, "and off at the end");
                    // a change that is refused: nothing changed in the system
                    root.switchRow.busy = true;
                    root.switchRow.busy = false;
                    verify(!root.switchRow.checked, "a refused change leaves the switch where it was");
                    root.switchRow.destroy();
                    root.switchRow = null;
                },
            ],
        },
        {
            // The line of Flathub belongs to the Flatpak backend; for this test it is pointed at the
            // dummy backend, which adds and removes a source named "flathub" at once. The real thing
            // (a password, a download) is checked with tools/tests/real/flathub-switch.qml.
            name: "Sources: Flathub is one switch: Space asks where to install (for me only by default, also after \"for the whole computer\" was chosen) and Return adds it, Space removes it, Space and Return add it again; it is not listed a second time",
            steps: [
                () => {
                    appRoot.currentTopLevel = appRoot.topSourcesComp;
                },
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page of the sources");
                    verify(findItem(page, item => item.objectName === "flathub" && item.visible) === null, "no line of Flathub without the Flatpak backend");
                    page.flathubBackendName = "dummy-backend";
                },
                () => {
                    const row = findItem(page, item => item.objectName === "flathub" && item.visible);
                    verify(row !== null, "the line of Flathub shows");
                    verify(!row.checked, "off: there is no remote named flathub");
                    verify(tabTo("flathub"), "Tab reaches it");
                    key(Qt.Key_Space);
                },
                () => {
                    // Lot 12, point 12: where to install is asked first
                    const dialog = findItem(appRoot.overlay, item => item.objectName === "flatpakForMeOnly");
                    verify(dialog !== null && dialog.visible, "Space opened the question about where to install");
                    verify(dialog.checked, "\"For me only\" is chosen by default");
                    verify(dialog.activeFocus, "and has the keyboard focus");
                    verify(page.flathubSource === null, "nothing is added before the answer");
                    key(Qt.Key_Down);
                },
                () => {
                    const forAll = findItem(appRoot.overlay, item => item.objectName === "flatpakForAllUsers");
                    verify(forAll.checked, "Down chooses \"For the whole computer\"");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(page.flathubSource !== null, "Return added the remote");
                    verify(DiscoverApp.DiscoverSettings.flatpakForAllUsers, "for the whole computer");
                    compare(appRoot.activeFocusItem?.objectName, "flathub", "the switch kept the focus");
                    key(Qt.Key_Space);
                },
                () => {
                    verify(page.flathubSource === null, "Space removed the remote");
                    verify(!findItem(page, item => item.objectName === "flathub").checked, "the switch is off");
                    key(Qt.Key_Space);
                },
                () => {
                    // Lot 13, point 4 (owner, 2026-12-15): the question came back with the last
                    // answer, "For the whole computer", under a text that recommends the other one
                    const forMe = findItem(appRoot.overlay, item => item.objectName === "flatpakForMeOnly");
                    verify(forMe !== null && forMe.visible, "Space opened the question again");
                    verify(forMe.checked, "\"For me only\" is chosen again, although the last answer was \"For the whole computer\"");
                    verify(!findItem(appRoot.overlay, item => item.objectName === "flatpakForAllUsers").checked, "and the other choice is not");
                    verify(forMe.activeFocus, "and it has the keyboard focus");
                    key(Qt.Key_Down);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakForAllUsers").checked, "Down chooses \"For the whole computer\"");
                    key(Qt.Key_Up);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakForMeOnly").checked, "Up comes back to \"For me only\"");
                    key(Qt.Key_Return);
                },
                () => {
                    const row = findItem(page, item => item.objectName === "flathub");
                    verify(page.flathubSource !== null, "Return added the remote");
                    verify(!DiscoverApp.DiscoverSettings.flatpakForAllUsers, "for this user only");
                    verify(row.checked && !page.flathubAdding, "the switch is on and the work is over");
                    verify(findItem(page, item => item.objectName === "source-flathub" && item.visible) === null, "Flathub is not listed a second time under its switch");
                    // leave the dummy backend and the page as they were
                    Discover.SourcesModel.sources[0].removeSource("flathub");
                    page.flathubBackendName = "flatpak-backend";
                },
            ],
        },
        {
            // Lot 13, point 6 (owner, 2026-12-15): "Add Source…" was only in the advanced settings,
            // and the line of Flathub had a "View Applications" button judged useless. As above, the
            // card of Flatpak is pointed at the dummy backend, which adds a source under the text
            // it is given.
            name: "Sources: \"Add Source\" for Flatpak is on the simple page too: Tab and Space open it, typing and Return add the repository; the line of Flathub has no \"View Applications\" button",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topSourcesComp,
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page of the sources");
                    page.flathubBackendName = "dummy-backend";
                },
                () => {
                    verify(findItem(page, item => item.objectName === "flathub" && item.visible) !== null, "the line of Flathub shows");
                    verify(findItem(page, item => item.objectName === "viewApplications-flathub") === null, "the line of Flathub has no \"View Applications\" button");
                    verify(tabTo("addFlatpakRepo"), "Tab reaches \"Add Source\"");
                    key(Qt.Key_Space);
                },
                () => {
                    const field = findItem(appRoot.overlay, item => item.objectName === "flatpakRepoAddress");
                    verify(field !== null && field.visible, "the dialog shows, with a field for the address");
                    verify(field.activeFocus, "which has the keyboard focus");
                    type("my-project");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible) === null, "Return closed the dialog");
                    verify(findItem(page, item => item.objectName === "source-my-project" && item.visible) !== null, "and the repository is listed on the page");
                    // leave the dummy backend and the page as they were
                    Discover.SourcesModel.sources[0].removeSource("my-project");
                    page.flathubBackendName = "flatpak-backend";
                },
            ],
        },
        {
            // Lot 12, point 13. The dialog belongs to the Flatpak backend; here the advanced settings
            // are pointed at the dummy backend, which adds a source under the text it is given.
            name: "Advanced settings: \"Add Source\" for Flatpak asks for an address or a file; Tab and Space open it, typing and Return add the repository; a path becomes a file address",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topSourcesComp,
                () => page.openAdvancedSettings(),
                () => {
                    compare(typeName(page), "SoukSourcesAdvancedPage", "the advanced settings");
                    page.flatpakBackendName = "dummy-backend";
                },
                () => {
                    verify(tabTo("addSource-dummy-backend"), "Tab reaches \"Add Source\"");
                    key(Qt.Key_Space);
                },
                () => {
                    const field = findItem(appRoot.overlay, item => item.objectName === "flatpakRepoAddress");
                    verify(field !== null && field.visible, "the dialog shows, with a field for the address");
                    verify(field.activeFocus, "which has the keyboard focus");
                    const choose = findItem(appRoot.overlay, item => item.objectName === "flatpakRepoChooseFile");
                    verify(choose !== null && choose.visible && choose.activeFocusOnTab, "and a button to choose a file, that Tab reaches");
                    type("flathub-beta");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible) === null, "Return closed the dialog");
                    const added = findItem(page, item => item.objectName === "source-flathub-beta" && item.visible);
                    verify(added !== null, "and the repository is listed");
                    // what the dialog gives to the backend
                    const component = Qt.createComponent("qrc:/qt/qml/org/kde/discover/qml/SoukAddFlatpakRepoDialog.qml");
                    verify(component.status === Component.Ready, `the dialog loads: ${component.errorString()}`);
                    const dialog = component.createObject(appRoot, { displayName: "test", source: Discover.SourcesModel.sources[0] });
                    compare(dialog.addressFor(" https://example.org/a.flatpakrepo "), "https://example.org/a.flatpakrepo", "an address is kept");
                    compare(dialog.addressFor("/home/me/my repo.flatpakrepo"), "file:///home/me/my%20repo.flatpakrepo", "a path becomes a file address");
                    compare(dialog.addressFor("file:///home/me/a.flatpakrepo"), "file:///home/me/a.flatpakrepo", "a file address is kept");
                    compare(dialog.addressFor("   "), "", "nothing typed gives nothing");
                    dialog.destroy();
                    Discover.SourcesModel.sources[0].removeSource("flathub-beta");
                    page.flatpakBackendName = "flatpak-backend";
                    appRoot.pageStack.goBack();
                },
            ],
        },
        {
            // Lot 22, part A1 (reproduced on 28 Dec. 2026 with Return and with Enter): in a dialog,
            // Return did not press the button that had the focus, only Space did. Part A3: once the
            // dialog is closed the focus is where it was, or in the page when that item is gone:
            // here the Remove button was replaced by the progress of the task, then made again.
            name: "Dialogs: Return and Enter press the button that has the focus (\"Close\" of a task that was refused), a key held down does not; then the focus is in the row of the application, not in the search field, and nothing is kept of the dialog",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topInstalledComp,
                () => {
                    compare(typeName(page), "SoukInstalledPage", "page of the installed applications");
                    const view = page.flickable;
                    view.forceActiveFocus(Qt.TabFocusReason);
                    view.currentIndex = 0;
                    key(Qt.Key_Down);
                },
                () => {
                    const row = page.flickable.currentItem;
                    root.otherResource = row.application;
                    key(Qt.Key_Tab);
                    compare(appRoot.activeFocusItem?.objectName, "installOrRemoveButton", "Tab from the row goes to its Remove button");
                    key(Qt.Key_Space);
                },
                () => {
                    const task = Discover.TransactionModel.transactionFromResource(root.otherResource);
                    verify(task !== null, "Space started a task");
                    task.refused("Cannot remove 'Konsole'", "Konsole cannot be removed: plasma-workspace needs it. Nothing was removed.");
                    task.cancel();
                },
                () => {
                    verify(refusedExplanation() !== null, "the dialog is open");
                    compare(focusedButton(), "Close", "its button has the focus");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(refusedExplanation() === null, "Return on the button closes the dialog");
                    const focused = appRoot.activeFocusItem;
                    verify(rowOf(focused) === page.flickable.currentItem && focused.visualFocus, `the focus is back in the row of the application, with a frame: ${typeName(focused)} ${focused?.objectName ?? ""}`);
                    compare(focused.objectName, "installOrRemoveButton", "on its Remove button, which was made again");
                    verify(appRoot.dialogKeys.dialogItem === null && appRoot.dialogKeys.closingItem === null && !appRoot.dialogKeys.returning, "nothing is kept of the dialog");
                    key(Qt.Key_Space);
                },
                () => {
                    const task = Discover.TransactionModel.transactionFromResource(root.otherResource);
                    verify(task !== null, "Space started a task again");
                    task.refused("Cannot remove 'Konsole'", "Konsole cannot be removed: plasma-workspace needs it. Nothing was removed.");
                    task.cancel();
                },
                () => {
                    verify(refusedExplanation() !== null, "the dialog is open again");
                    compare(focusedButton(), "Close", "its button has the focus");
                    // A key that is held down: TestEvent cannot send one, so the event is given
                    // to the function that listens to Return and Enter in the dialogs
                    const held = { isAutoRepeat: true, accepted: false };
                    appRoot.dialogKeys.press(held);
                    verify(held.accepted, "a key held down on a button is taken");
                },
                () => {
                    verify(refusedExplanation() !== null, "and presses nothing: the dialog is still open");
                    key(Qt.Key_Enter, Qt.KeypadModifier);
                },
                () => {
                    verify(refusedExplanation() === null, "Enter on the button closes the dialog");
                    verify(root.otherResource.isInstalled, "the application is still installed");
                    verify(rowOf(appRoot.activeFocusItem) === page.flickable.currentItem, "the focus is back in the row of the application");
                },
            ],
        },
        {
            // Lot 22, part A2 (reproduced on 28 Dec. 2026): the question "Proceed / Cancel" that a
            // task asks (a removal that takes other packages away, a signature key that is missing, a
            // Flatpak that is no longer followed) could not be reached with the keyboard: the focus
            // stayed on the button behind it, 40 presses of Tab never reached its buttons, and Escape
            // did not close it. The question is asked here by a task of the dummy backend.
            name: "The question \"Proceed / Cancel\" of a task: the focus is on \"Cancel\" when it opens; Return on \"Cancel\" cancels the task and Escape too; Tab reaches \"Proceed\" and Enter goes on with the task, once; the focus then goes back to the page",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topInstalledComp,
                () => {
                    const view = page.flickable;
                    view.forceActiveFocus(Qt.TabFocusReason);
                    view.currentIndex = 0;
                    key(Qt.Key_Down);
                },
                () => {
                    root.watchedResource = page.flickable.currentItem.application;
                    verify(root.watchedResource.isInstalled, "the application of the row is installed: " + root.watchedResource.name);
                    key(Qt.Key_Tab);
                    compare(appRoot.activeFocusItem?.objectName, "installOrRemoveButton", "Tab from the row goes to its Remove button");
                    root.stateChanges = 0;
                    root.taskStatuses = [];
                    key(Qt.Key_Space);
                },
                () => {
                    root.watchedTask = Discover.TransactionModel.transactionFromResource(root.watchedResource);
                    verify(root.watchedTask !== null, "Space started a task");
                    root.watchedTask.proceedRequest("Confirm package removal", "Removing it also removes <b>other packages</b>.");
                },
                () => {
                    verify(dialogText("Removing it also removes <b>other packages</b>.") !== null, "the question shows");
                    verify(inOverlay(appRoot.activeFocusItem), "the focus is in the question: " + typeName(appRoot.activeFocusItem));
                    compare(focusedButton(), "Cancel", "on \"Cancel\", never on \"Proceed\"");
                    verify(tabToDialogButton("Proceed"), "Tab reaches \"Proceed\"");
                    verify(tabToDialogButton("Cancel"), "and \"Cancel\" again");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(dialogText("Removing it also removes <b>other packages</b>.") === null, "Return on \"Cancel\" closed the question");
                    compare(root.taskStatuses.join(","), String(Discover.Transaction.CancelledStatus), "the task was cancelled, and nothing else happened to it");
                    verify(root.watchedResource.isInstalled && root.stateChanges === 0, "the application is still installed");
                    verify(inPage(appRoot.activeFocusItem) && rowOf(appRoot.activeFocusItem) === page.flickable.currentItem, "the focus is back in the row: " + typeName(appRoot.activeFocusItem));
                    root.taskStatuses = [];
                    compare(appRoot.activeFocusItem.objectName, "installOrRemoveButton", "on its Remove button");
                    key(Qt.Key_Space);
                },
                () => {
                    root.watchedTask = Discover.TransactionModel.transactionFromResource(root.watchedResource);
                    verify(root.watchedTask !== null, "Space started a task again");
                    root.watchedTask.proceedRequest("Confirm package removal", "Removing it also removes <b>other packages</b>.");
                },
                () => {
                    compare(focusedButton(), "Cancel", "the question is back, the focus on \"Cancel\"");
                    key(Qt.Key_Escape);
                },
                () => {
                    verify(dialogText("Removing it also removes <b>other packages</b>.") === null, "Escape closed the question");
                    compare(root.taskStatuses.join(","), String(Discover.Transaction.CancelledStatus), "the task was cancelled");
                    verify(root.watchedResource.isInstalled && root.stateChanges === 0, "the application is still installed");
                    root.taskStatuses = [];
                    compare(appRoot.activeFocusItem?.objectName, "installOrRemoveButton", "the focus is back on the Remove button");
                    key(Qt.Key_Space);
                },
                () => {
                    root.watchedTask = Discover.TransactionModel.transactionFromResource(root.watchedResource);
                    verify(root.watchedTask !== null, "Space started a task a third time");
                    root.watchedTask.proceedRequest("Confirm package removal", "Removing it also removes <b>other packages</b>.");
                },
                () => {
                    compare(focusedButton(), "Cancel", "the question is back, the focus on \"Cancel\"");
                    verify(tabToDialogButton("Proceed"), "Tab reaches \"Proceed\"");
                    key(Qt.Key_Enter, Qt.KeypadModifier);
                },
                () => {
                    verify(dialogText("Removing it also removes <b>other packages</b>.") === null, "Enter on \"Proceed\" closed the question");
                    verify(!root.watchedResource.isInstalled, "the task went on: the application is removed");
                    compare(root.stateChanges, 1, "once: changes of state of the application");
                    verify(!root.taskStatuses.includes(Discover.Transaction.CancelledStatus), "and was not cancelled: " + root.taskStatuses.join(","));
                    const focused = appRoot.activeFocusItem;
                    verify(focused !== null && inPage(focused), "the row is gone: the focus is in the page, on " + typeName(focused));
                    verify(appRoot.dialogKeys.dialogItem === null && appRoot.dialogKeys.closingItem === null && !appRoot.dialogKeys.returning, "nothing is kept of the question");
                    root.watchedTask = null;
                    root.watchedResource = null;
                },
            ],
        },
        {
            // Lot 22, part A2, the same family: the other sheets of Emporium. The error a
            // distribution words itself (distroErrorMessageDialog), the error of an update
            // (the sheet of SoukUpdatesPage.qml) and the question a backend of sources asks
            // (sourceProceedDialog, which already took the focus).
            name: "The other sheets take the keyboard: the error of a distribution closes with Escape; the error of an update: Tab reaches \"See Technical Details\", Return shows them, Escape closes; the question of a source: Tab reaches its two buttons, Return on \"Cancel\" closes it",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topInstalledComp,
                () => {
                    root.otherResource = page.model.data(page.model.index(page.model.rowCount() - 1, 0), Discover.ResourcesProxyModel.ApplicationRole);
                    Discover.ResourcesModel.removeApplication(root.otherResource);
                },
                () => {
                    const task = Discover.TransactionModel.transactionFromResource(root.otherResource);
                    verify(task !== null, "a task runs");
                    task.distroErrorMessage("The distribution says: <b>boom</b>.");
                    task.cancel();
                },
                () => {
                    verify(dialogText("The distribution says: <b>boom</b>.") !== null, "the error of the distribution shows");
                    verify(inOverlay(appRoot.activeFocusItem), "the focus is in the sheet: " + typeName(appRoot.activeFocusItem));
                    // The link named nothing: "distroName()" for a property (the log said so)
                    const link = findItem(appRoot.overlay, item => item.visible && typeName(item) === "UrlButton");
                    verify(link !== null && link.text.length > 0 && link.text.includes(Discover.ResourcesModel.distroName), "its link names the distribution: " + link?.text);
                    key(Qt.Key_Escape);
                },
                () => {
                    verify(dialogText("The distribution says: <b>boom</b>.") === null, "Escape closed it");
                    appRoot.currentTopLevel = appRoot.topUpdateComp;
                },
                () => {
                    compare(typeName(page), "SoukUpdatesPage", "the Updates page");
                    page.updateModel.backend.passiveMessage("The update says: boom.");
                },
                () => {
                    verify(dialogText("There was an issue installing this update. Please try again later.") !== null, "the error of the update shows");
                    verify(inOverlay(appRoot.activeFocusItem), "the focus is in the sheet: " + typeName(appRoot.activeFocusItem));
                    verify(tabToDialogButton("See Technical Details"), "Tab reaches \"See Technical Details\"");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.visible && typeof item.text === "string" && item.text.includes("The update says: boom.")) !== null, "Return shows the details");
                    key(Qt.Key_Escape);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.visible && typeof item.text === "string" && item.text.includes("The update says: boom.")) === null, "Escape closed the sheet");
                    appRoot.currentTopLevel = appRoot.topSourcesComp;
                },
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page of the sources");
                    Discover.SourcesModel.sources[0].proceedRequest("Removing 'a source'", "Its applications will be removed too.");
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.visible && typeof item.text === "string" && item.text.includes("Its applications will be removed too.")) !== null, "the question of the source shows");
                    verify(inOverlay(appRoot.activeFocusItem), "the focus is in the sheet: " + typeName(appRoot.activeFocusItem));
                    verify(tabToDialogButton("Proceed"), "Tab reaches \"Proceed\"");
                    verify(tabToDialogButton("Cancel"), "and \"Cancel\"");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.visible && typeof item.text === "string" && item.text.includes("Its applications will be removed too.")) === null, "Return on \"Cancel\" closed it");
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 22 (found by the path above, in the order of this file): "Preferences" is the
            // file of the Sources page, and the pages of the menu stay alive once opened. Each
            // of them opened a sheet for one question of a backend, one over the other: the
            // answer to the first sheet left the others open, and the backend got an answer
            // per sheet.
            name: "Sources: a question of a backend is asked once, also when the Preferences page was opened before; Escape cancels it",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topPreferencesComp,
                () => {
                    compare(typeName(page), "SoukPreferencesPage", "the Preferences page");
                    appRoot.currentTopLevel = appRoot.topSourcesComp;
                },
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page of the sources");
                    Discover.SourcesModel.sources[0].proceedRequest("Removing 'a source'", "Its applications will be removed too.");
                },
                () => {
                    compare(sheetsWith("Its applications will be removed too."), 1, "sheets that ask the question");
                    key(Qt.Key_Escape);
                },
                () => {
                    compare(sheetsWith("Its applications will be removed too."), 0, "Escape closed the question: sheets left");
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 22, part A3 (V1 audit, UI-17; reproduced on 28 Dec. 2026): after the licenses,
            // Escape, then Tab went on from the search field. The same for the content rating; the
            // dummy application has none, so that dialog is opened by the script, from the tile of
            // the licenses.
            name: "Application page: after the licenses and after the content rating, Escape gives the focus back to the tile that opened them, with its frame, and Tab goes on from there",
            steps: [
                () => app.openApplication("dummy://dummy.1"),
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of the application");
                    const license = findItems(page, item => typeName(item) === "SoukInfoTile")[2];
                    verify(license.hasDetails && license.activeFocusOnTab, "the license tile has details and is a Tab stop");
                    let reached = false;
                    for (let presses = 0; presses < 40 && !reached; presses++) {
                        key(Qt.Key_Tab);
                        reached = appRoot.activeFocusItem === license;
                    }
                    verify(reached, "Tab reaches the license tile");
                    root.opener = license;
                    key(Qt.Key_Return);
                },
                () => {
                    verify(page.licensesDialog.visible, "Return on the tile opens the licenses");
                    key(Qt.Key_Escape);
                },
                () => {
                    verify(!page.licensesDialog.visible, "Escape closes the licenses");
                    verifyFocusBack(root.opener, "after the licenses");
                    page.contentRatingDialog.open();
                },
                () => {
                    verify(page.contentRatingDialog.visible, "the content rating is open");
                    key(Qt.Key_Escape);
                },
                () => {
                    verify(!page.contentRatingDialog.visible, "Escape closes the content rating");
                    verifyFocusBack(root.opener, "after the content rating");
                    key(Qt.Key_Tab);
                    const focused = appRoot.activeFocusItem;
                    verify(focused !== root.opener && focused !== searchField && inPage(focused), "Tab goes on from the tile, in the page: " + typeName(focused));
                    key(Qt.Key_Backtab, Qt.ShiftModifier);
                    verify(appRoot.activeFocusItem === root.opener, "and Shift+Tab goes back to it");
                },
            ],
        },
        {
            // Lot 22, parts A1 and A3, on the question about where Flathub goes
            // (flathubScopeDialog). Its two choices already took Return to mean "OK"; with the
            // focus on "Cancel", Return and Enter did nothing.
            name: "Sources: in the question about where to install, Return and Enter on \"Cancel\" cancel and add nothing, Return on \"OK\" adds Flathub; each time, and after Escape, the focus is back on the switch of Flathub with its frame, and Tab goes on from there",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topSourcesComp,
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page of the sources");
                    page.flathubBackendName = "dummy-backend";
                },
                () => {
                    verify(tabTo("flathub"), "Tab reaches the switch of Flathub");
                    root.opener = appRoot.activeFocusItem;
                    key(Qt.Key_Space);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakForMeOnly" && item.visible)?.activeFocus, "Space opened the question, the focus on its first choice");
                    verify(tabToDialogButton("Cancel"), "Tab reaches \"Cancel\"");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakForMeOnly" && item.visible) === null, "Return on \"Cancel\" closed the question");
                    verify(page.flathubSource === null && !page.flathubAdding, "and nothing was added");
                    verifyFocusBack(root.opener, "Return on \"Cancel\"");
                    key(Qt.Key_Space);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakForMeOnly" && item.visible) !== null, "Space opened the question again");
                    verify(tabToDialogButton("Cancel"), "Tab reaches \"Cancel\"");
                    key(Qt.Key_Enter, Qt.KeypadModifier);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakForMeOnly" && item.visible) === null, "Enter on \"Cancel\" closed the question");
                    verify(page.flathubSource === null && !page.flathubAdding, "and nothing was added");
                    verifyFocusBack(root.opener, "Enter on \"Cancel\"");
                    key(Qt.Key_Space);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakForMeOnly" && item.visible) !== null, "Space opened the question a third time");
                    key(Qt.Key_Escape);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakForMeOnly" && item.visible) === null, "Escape closed the question");
                    verify(page.flathubSource === null, "and nothing was added");
                    verifyFocusBack(root.opener, "Escape");
                    key(Qt.Key_Tab);
                    const focused = appRoot.activeFocusItem;
                    verify(focused !== root.opener && focused !== searchField && inPage(focused), "Tab goes on from the switch, in the page: " + typeName(focused));
                    key(Qt.Key_Backtab, Qt.ShiftModifier);
                    verify(appRoot.activeFocusItem === root.opener, "and Shift+Tab goes back to it");
                    key(Qt.Key_Space);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakForMeOnly" && item.visible) !== null, "Space opened the question a fourth time");
                    verify(tabToDialogButton("OK"), "Tab reaches \"OK\"");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(page.flathubSource !== null, "Return on \"OK\" added the remote");
                    verifyFocusBack(root.opener, "Return on \"OK\"");
                    // leave the dummy backend and the page as they were
                    Discover.SourcesModel.sources[0].removeSource("flathub");
                    page.flathubBackendName = "flatpak-backend";
                },
            ],
        },
        {
            // Lot 22, parts A1, A3 and A4, on "Add Source…" (SoukAddFlatpakRepoDialog.qml). A4
            // (V1 audit, UI-17; worse than the audit said): the dialog closed whatever the backend
            // answered, so that the red of a refused address was never seen. The dummy backend
            // takes any text; what the dialog itself cannot make an address of ("~/…") is refused.
            // The addresses the Flatpak backend refuses: FlatpakRepoAddressTest.
            name: "Sources: the dialog \"Add Source\": an address that is refused keeps the dialog open, the text in the field and the focus there, and a sentence under the field says what to do, also to a screen reader, until one types again; \"Add\" and \"Cancel\" answer to Return and to Enter; the focus is then back on \"Add Source\"",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topSourcesComp,
                () => {
                    compare(typeName(page), "SoukSourcesPage", "page of the sources");
                    page.flathubBackendName = "dummy-backend";
                },
                () => {
                    verify(tabTo("addFlatpakRepo"), "Tab reaches \"Add Source\"");
                    root.opener = appRoot.activeFocusItem;
                    key(Qt.Key_Space);
                },
                () => {
                    const field = findItem(appRoot.overlay, item => item.objectName === "flatpakRepoAddress");
                    verify(field !== null && field.visible && field.activeFocus, "the dialog shows, the focus in its field");
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakRepoProblem" && item.visible) === null, "no sentence about a problem yet");
                    type("~/a.flatpakrepo");
                    key(Qt.Key_Return);
                },
                () => {
                    const field = findItem(appRoot.overlay, item => item.objectName === "flatpakRepoAddress");
                    verify(field !== null && field.visible, "an address that is refused leaves the dialog open");
                    compare(field.text, "~/a.flatpakrepo", "the text is still in the field");
                    verify(field.activeFocus, "which has the focus");
                    const problem = findItem(appRoot.overlay, item => item.objectName === "flatpakRepoProblem");
                    verify(problem.visible && problem.text.length > 0 && problem.height > 0, "a sentence under the field says what to do: " + problem.text);
                    verify(problem.mapToItem(appRoot.overlay, 0, 0).y > field.mapToItem(appRoot.overlay, 0, 0).y, "under the field");
                    compare(field.Accessible.description, problem.text, "a screen reader is told with the field");
                    verify(findItem(page, item => (item.objectName ?? "").startsWith("source-") && item.objectName.includes("flatpakrepo")) === null, "nothing was added");
                    verify(tabToDialogButton("Add"), "Tab reaches \"Add\"");
                    key(Qt.Key_Return);
                },
                () => {
                    const field = findItem(appRoot.overlay, item => item.objectName === "flatpakRepoAddress");
                    verify(field !== null && field.visible, "\"Add\" with the same address: the dialog is still open");
                    verify(field.activeFocus, "and the focus went back to the field");
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakRepoProblem").visible, "the sentence still shows");
                    key(Qt.Key_Backspace);
                },
                () => {
                    const field = findItem(appRoot.overlay, item => item.objectName === "flatpakRepoAddress");
                    compare(field.text, "~/a.flatpakrep", "one character less");
                    verify(!findItem(appRoot.overlay, item => item.objectName === "flatpakRepoProblem").visible, "the sentence goes as soon as one types");
                    compare(field.Accessible.description, "", "for a screen reader too");
                    key(Qt.Key_Escape);
                },
                () => {
                    verify(findItem(appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible) === null, "Escape closed the dialog");
                    verifyFocusBack(root.opener, "Escape");
                },
                ...addSourceSteps("Add", "Return"),
                ...addSourceSteps("Add", "Enter"),
                ...addSourceSteps("Cancel", "Return"),
                ...addSourceSteps("Cancel", "Enter"),
                () => page.flathubBackendName = "flatpak-backend",
            ],
        },
        {
            // Lot 22, part B1 (V1 audit, UI-16; seen in the owner's VM on 28 Dec. 2026): at the
            // default width the search field is folded, the list of the page gets the focus, and
            // its first row was chosen and tinted before any key was pressed. A list now only
            // chooses its first row when the keyboard brought the focus to it
            // (ApplicationsListPage.qml, SoukDialogKeys.qml); a row chosen with the arrows keeps
            // its tint, the only sign of the row once the focus is on its button.
            name: "Lists: opened with the mouse, the Installed page and the results of a search choose and tint no row; Down chooses the first row, tinted, and the tint stays when Tab goes to its button; a list that the keyboard brought the focus to chooses its first row",
            steps: [
                () => {
                    // The width of the owner's window: the tabs in the header, the search field
                    // folded into a button (936 pixels by default, in French)
                    root.widthBefore = appRoot.width;
                    appRoot.width = appRoot.header.fullMinimumWidth - 20;
                    appRoot.currentTopLevel = appRoot.topInstalledComp;
                },
                () => {
                    // The page is kept between two visits, with the row an earlier path chose
                    page.flickable.currentIndex = -1;
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
                () => {
                    verify(appRoot.tabsInHeader && !appRoot.header.searchFieldShown, "the tabs are in the header and the search field is folded");
                    const tab = findItem(appRoot.header, item => item.visible && item.action === appRoot.tabActions[1]);
                    verify(tab !== null, "the tab of the Installed page is in the header");
                    verify(events.mouseClick(tab, tab.width / 2, tab.height / 2, Qt.LeftButton, Qt.NoModifier, -1), "a click on it");
                },
                () => {
                    compare(typeName(page), "SoukInstalledPage", "the click opened the Installed page");
                    const view = page.flickable;
                    verify(view.activeFocus, "the list of the page has the focus");
                    compare(view.currentIndex, -1, "no row is chosen");
                    const rows = findItems(page, item => typeName(item) === "SoukInstalledDelegate" && item.visible);
                    verify(rows.length > 3, "the rows show");
                    const tinted = rows.filter(row => row.highlighted || !Qt.colorEqual(row.background.color, row.Kirigami.Theme.backgroundColor));
                    compare(tinted.length, 0, "rows that are tinted");
                    key(Qt.Key_Down);
                },
                () => {
                    const view = page.flickable;
                    compare(view.currentIndex, 0, "Down chooses the first row");
                    const row = view.currentItem;
                    verify(row.highlighted && !Qt.colorEqual(row.background.color, row.Kirigami.Theme.backgroundColor), "which is tinted");
                    key(Qt.Key_Down);
                },
                () => {
                    const view = page.flickable;
                    compare(view.currentIndex, 1, "Down again: the second row");
                    key(Qt.Key_Tab);
                },
                () => {
                    const view = page.flickable;
                    const row = view.currentItem;
                    compare(appRoot.activeFocusItem?.objectName, "installOrRemoveButton", "Tab goes to the button of the row");
                    verify(rowOf(appRoot.activeFocusItem) === row, "of the second row");
                    verify(row.highlighted && !Qt.colorEqual(row.background.color, row.Kirigami.Theme.backgroundColor), "which keeps its tint");
                    verify(findItems(page, item => typeName(item) === "SoukInstalledDelegate" && item.visible && item.highlighted).length === 1, "and is the only one");
                    // The keyboard is in use now: a list that gets the focus chooses its first row
                    view.currentIndex = -1;
                    key(Qt.Key_E, Qt.AltModifier);
                },
                () => {
                    compare(typeName(page), "SoukBrowsingPage", "Alt+E: the Explore page");
                    key(Qt.Key_I, Qt.AltModifier);
                },
                () => {
                    compare(typeName(page), "SoukInstalledPage", "Alt+I: the Installed page again");
                    verify(page.flickable.activeFocus, "its list has the focus");
                    compare(page.flickable.currentIndex, 0, "with the keyboard in use, the list that gets the focus chooses its first row");
                    verify(page.flickable.currentItem.highlighted, "which is tinted");
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
                () => {
                    // The same for a list of Discover, the results of a search: the button of the
                    // search is clicked, a word typed, and Return folds the field, which gives
                    // the focus to the page
                    const button = findItem(appRoot.header, item => item.visible && typeName(item) === "ToolButton" && item.icon.name === "search");
                    verify(button !== null, "the button of the search is in the header");
                    verify(events.mouseClick(button, button.width / 2, button.height / 2, Qt.LeftButton, Qt.NoModifier, -1), "a click on it");
                },
                () => {
                    verify(searchField.visible && searchField.activeFocus, "the click showed the search field, with the focus");
                    verify(!appRoot.dialogKeys.byKeyboard, "the mouse moved the focus last");
                    type("dummy");
                    key(Qt.Key_Return);
                },
                () => {
                    compare(typeName(page), "ApplicationsListPage", "Return: the results");
                    if (page.busy) {
                        return "again";
                    }
                    verify(page.count > 0, "the search found applications");
                    verify(page.flickable.activeFocus, "the field is folded and the list of the results has the focus");
                    compare(page.flickable.currentIndex, -1, "no row is chosen");
                    compare(findItems(page, item => typeName(item) === "ApplicationDelegate" && item.visible && item.highlighted).length, 0, "rows that are highlighted");
                    key(Qt.Key_Down);
                },
                () => {
                    compare(page.flickable.currentIndex, 0, "Down chooses the first row");
                    verify(page.flickable.currentItem.highlighted, "which is highlighted");
                    appRoot.width = root.widthBefore;
                    appRoot.currentTopLevel = appRoot.topBrowsingComp;
                },
            ],
        },
        {
            // Lot 22, parts B2 and B3 (V1 audit, UI-16). B2: the title of the Installed page said
            // Discover's word ("Installé(s)" in French) under a tab that said Emporium's
            // ("Installées"). B3: "Rechercher dans « Installé(s) »…" needed 209 pixels in a
            // field that had 184, and was cut.
            name: "Installed: the page is named as its tab; the search field names the page when that text fits, says \"Search…\" when it does not, and a screen reader always gets the long text",
            steps: [
                () => {
                    appRoot.width = 1280;
                    appRoot.currentTopLevel = appRoot.topInstalledComp;
                },
                () => {
                    compare(typeName(page), "SoukInstalledPage", "the Installed page");
                    const tab = appRoot.plainText(appRoot.tabActions[1].text);
                    compare(page.name, tab, "the name of the page is the word of its tab");
                    verify(page.title.startsWith(tab + " "), "and its title starts with it: " + page.title);
                    verify(appRoot.header.searchFieldShown && searchField.visible, "the search field shows");
                    const room = searchField.width - searchField.leftPadding - searchField.rightPadding;
                    const longText = i18n("Search in '%1'…", page.name);
                    compare(searchField.Accessible.name, longText, "a screen reader gets the text that names the page");
                    verify(searchField.placeholderText === longText || searchField.placeholderText === i18n("Search…"), "the field shows it, or \"Search…\": " + searchField.placeholderText);
                    compare(searchField.placeholderText === longText, searchField.longPlaceholderFits, "the long text only when it fits");
                    root.pageName = page.name;
                    page.name = "A page with a name far too long for a search field";
                },
                () => {
                    const longText = i18n("Search in '%1'…", page.name);
                    const room = searchField.width - searchField.leftPadding - searchField.rightPadding;
                    verify(!searchField.longPlaceholderFits, `a text that does not fit (${room} pixels of room)`);
                    compare(searchField.placeholderText, i18n("Search…"), "is replaced by the plain text of Discover");
                    compare(searchField.Accessible.name, longText, "and a screen reader still gets the long one");
                    page.name = "Abc";
                },
                () => {
                    compare(searchField.placeholderText, i18n("Search in '%1'…", "Abc"), "a text that fits is shown");
                    page.name = root.pageName;
                    appRoot.width = Kirigami.Units.gridUnit * 52;
                },
            ],
        },
        {
            // Lot 22, part B4 (review of 7 Dec. 2026, RUN-10 and CODE-27, still open in the V1
            // audit, UI-18). RUN-10: "emporium --mode search" on a narrow window showed two search
            // fields, the one of the header and the one SearchPage.qml of Discover adds to its
            // title. CODE-27: the button of the menu was "checkable", which a screen reader reads
            // as a box to tick.
            name: "The page of the search mode has one search field on a narrow window, the one of the header, which searches in it; the button of the menu is a button, not a box to tick, drawn pressed while its menu is open; Return on an entry of the menu opens its page, Escape closes the menu",
            steps: [
                () => {
                    root.widthBefore = appRoot.width;
                    appRoot.width = 480;
                    app.openMode("Search");
                },
                () => {
                    verify(page.searchPage === true, "the page of the search mode: " + typeName(page));
                    const fields = findEverywhere(item => item.objectName === "searchField" && item.visible);
                    compare(fields.length, 1, "search fields that show at 480 pixels");
                    verify(fields[0] === searchField, "the one of the header");
                    search("dummy 4");
                },
                () => {
                    if (page.busy) {
                        return "again";
                    }
                    compare(page.search, "dummy 4", "the field of the header searches in the page");
                    verify(page.count > 0, "which lists what was found");
                    compare(findEverywhere(item => item.objectName === "searchField" && item.visible).length, 1, "still one search field");
                    appRoot.width = root.widthBefore;
                    appRoot.currentTopLevel = appRoot.topInstalledComp;
                },
                () => {
                    const button = findItem(appRoot.header, item => item.objectName === "menuButton");
                    verify(button !== null && button.visible, "the button of the menu shows");
                    verify(!button.checkable, "it is not a box to tick");
                    compare(button.Accessible.role, Accessible.ButtonMenu, "a screen reader is told that it opens a menu");
                    verify(!button.down, "it is not drawn pressed");
                    button.forceActiveFocus(Qt.TabFocusReason);
                    key(Qt.Key_Space);
                },
                () => {
                    const button = findItem(appRoot.header, item => item.objectName === "menuButton");
                    verify(findEverywhere(item => item.visible && typeName(item).includes("MenuItem")).length >= 4, "Space opened its menu");
                    verify(button.down, "it is drawn pressed while the menu is open");
                    // Part A1: a menu keeps what it does with Return (SoukDialogKeys.qml listens
                    // to the item of the menu too, and only presses plain buttons)
                    key(Qt.Key_Down);
                },
                () => {
                    verify(typeName(appRoot.activeFocusItem).includes("MenuItem"), "Down goes to an entry of the menu: " + typeName(appRoot.activeFocusItem));
                    key(Qt.Key_Return);
                },
                () => {
                    verify(findEverywhere(item => item.visible && typeName(item).includes("MenuItem")).length === 0, "Return on the entry closed the menu");
                    verify([appRoot.topPreferencesComp, appRoot.topSourcesComp, appRoot.topShortcutsComp, appRoot.topAboutComp].includes(appRoot.currentTopLevel),
                           "and opened its page: " + typeName(page));
                    const button = findItem(appRoot.header, item => item.objectName === "menuButton");
                    button.forceActiveFocus(Qt.TabFocusReason);
                    key(Qt.Key_Space);
                },
                () => {
                    verify(findEverywhere(item => item.visible && typeName(item).includes("MenuItem")).length >= 4, "Space opened the menu again");
                    key(Qt.Key_Escape);
                },
                () => {
                    const button = findItem(appRoot.header, item => item.objectName === "menuButton");
                    verify(findEverywhere(item => item.visible && typeName(item).includes("MenuItem")).length === 0, "Escape closed the menu");
                    verify(!button.down, "the button is no longer drawn pressed");
                    verify(appRoot.activeFocusItem === button && button.visualFocus, "and has the focus again, with its frame");
                },
            ],
        },
        {
            // Lot 22, part C (V1 audit, UI-15 and UI-19).
            // C2: a text that comes second (a summary, a version) was in the colour of what is
            // off, 4.21 to 1 on white and 3.69 on the window in Breeze Light; the name of a
            // license was green, orange or red (2.87, 2.83, 4.26). The colour scheme of the run
            // is Breeze Light; the other cases are computed in docs/internal/STATE.md.
            // C1: the icons of the fonts are black on nothing, lost on a dark background.
            name: "Colours: every text of a card, of a row and of a tile of Installed has a contrast of 4.5 to 1 at least; the kind of a license is on an icon, on the tile and in the dialog, and its name in the colour of the text; a light plate shows behind the icon of a font on a dark background only",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topBrowsingComp,
                () => {
                    verifyReadable("SoukAppCard", "the cards of Explore");
                    appRoot.currentTopLevel = appRoot.topInstalledComp;
                },
                () => {
                    verify(!page.tiles, "Installed, as a list");
                    verifyReadable("SoukInstalledDelegate", "the rows of Installed");
                    // A row that is chosen is tinted: its texts are still readable on the tint
                    page.flickable.currentIndex = 0;
                },
                () => {
                    const row = page.flickable.currentItem;
                    verify(row.highlighted && !Qt.colorEqual(row.background.color, row.Kirigami.Theme.backgroundColor), "the first row is chosen, and tinted");
                    const weak = textsOn(row).filter(entry => entry.contrast < 4.5);
                    verify(weak.length === 0, `texts of a tinted row under 4.5 to 1: ${weak.map(entry => `"${entry.text}" ${entry.contrast.toFixed(2)}`).join(", ")}`);
                    verify(findItems(page, item => item.objectName === "iconPlate").length > 0, "the icons of the rows have a plate behind them");
                    verify(findItems(page, item => item.objectName === "iconPlate" && item.visible).length === 0, "which does not show: no font here, and a light scheme");
                    page.flickable.currentIndex = -1;
                    DiscoverApp.DiscoverSettings.installedPageTiles = true;
                },
                () => {
                    verifyReadable("SoukInstalledTile", "the tiles of Installed");
                    DiscoverApp.DiscoverSettings.installedPageTiles = false;
                    app.openApplication("dummy://dummy.1");
                },
                () => {
                    compare(typeName(page), "SoukApplicationPage", "page of the application");
                    verify(page.application.hasCategory("dummy") && !page.application.hasCategory("Fonts"), "the page can ask an application for its categories");
                    const tile = findItem(page, item => item.objectName === "licenseTile");
                    verify(tile !== null && tile.visible, "the tile of the license shows");
                    verify(tile.iconColor.a > 0 && Qt.colorEqual(tile.iconColor, page.colorForLicenseType(page.licenseType)), "the colour of the kind of license is on its icon");
                    const value = findItem(tile, item => item.visible && item.text === tile.value);
                    verify(value !== null && Qt.colorEqual(value.color, tile.Kirigami.Theme.textColor), "and its name is in the colour of the text: " + value?.color);
                    verify(contrast(value.color, tile.background.color) >= 4.5, "which can be read: " + contrast(value.color, tile.background.color).toFixed(2));
                    compare(page.iconForLicenseType("free"), "license", "free software: a sheet with a seal");
                    for (const kind of ["non-free", "proprietary", "unknown", "unclassified"]) {
                        verify(page.iconForLicenseType(kind) !== page.iconForLicenseType("free"), `${kind}: another icon than free software`);
                    }
                    tile.forceActiveFocus(Qt.TabFocusReason);
                    key(Qt.Key_Return);
                },
                () => {
                    verify(page.licensesDialog.visible, "Return on the tile opens the licenses");
                    const names = findItems(appRoot.overlay, item => item.objectName === "licenseName" && item.visible);
                    const kinds = findItems(appRoot.overlay, item => item.objectName === "licenseKind" && item.visible);
                    verify(names.length > 0 && kinds.length === names.length, `each license has an icon for its kind: ${names.length} names, ${kinds.length} icons`);
                    verify(names.every(name => Qt.colorEqual(name.color, name.Kirigami.Theme.textColor)), "the names are in the colour of the text");
                    verify(kinds.every(kind => kind.isMask && kind.color.a > 0), "the icons carry the colour");
                    key(Qt.Key_Escape);
                },
                () => {
                    verify(!page.licensesDialog.visible, "Escape closes the licenses");
                    // The plate: for a font and on a dark surface only
                    const cases = [
                        { background: "#141618", text: "#fcfcfc", font: true, shows: true, what: "a font, dark" },
                        { background: "#141618", text: "#fcfcfc", font: false, shows: false, what: "an application, dark" },
                        { background: "#ffffff", text: "#232629", font: true, shows: false, what: "a font, light" },
                        { background: "#ffffff", text: "#232629", font: false, shows: false, what: "an application, light" },
                    ];
                    for (const one of cases) {
                        const plate = makePlate(one.background, one.text, one.font);
                        compare(plate.visible, one.shows, `the plate shows (${one.what})`);
                        if (one.shows) {
                            verify(Qt.colorEqual(plate.color, one.text), "in the colour of the text, which is light there: " + plate.color);
                            verify(contrast(plate.color, "#000000") >= 7, "black letters can be read on it");
                            verify(plate.width > plate.parent.width && plate.z < 0, "under the icon, a little larger");
                        }
                    }
                    const none = Qt.createComponent("qrc:/qt/qml/org/kde/discover/qml/SoukIconPlate.qml").createObject(root.plates[0], { application: null });
                    verify(!none.visible, "no plate without an application");
                    for (const surface of root.plates) {
                        surface.destroy();
                    }
                    root.plates = [];
                },
            ],
        },
        {
            // Lot 12 (owner, 2026-12-12: the version showed, "Based on KDE Discover" was not seen:
            // it was only in the credits, at the bottom of the page)
            name: "About: \"Based on KDE Discover\" and its version are at the top of the page, under the name of the program",
            steps: [
                () => app.openMode("About"),
                () => {
                    compare(typeName(page), "SoukAboutPage", "the About page");
                    const basedOn = findItem(page, item => item.objectName === "basedOn");
                    verify(basedOn !== null && basedOn.visible, "the line shows");
                    verify(/KDE Discover \d+\.\d+/.test(basedOn.text), "it names KDE Discover and a version: " + basedOn.text);
                    const top = basedOn.mapToItem(page, 0, 0).y;
                    verify(top > 0 && top < page.height / 2, "in the upper half of the page, without scrolling: y = " + top);
                },
            ],
        },
        {
            // Last: the dummy backend answers a refresh with a message, shown in a dialog
            // Lot 14, point 10 (owner: the window of the shortcuts was "very spartan"): a page in
            // the style of Preferences, the shortcuts in groups, the keys drawn as keys
            name: "F5 refreshes from any page; the menu has Preferences, Sources, Keyboard Shortcuts and About; Ctrl+Alt+, opens the page of the shortcuts: groups, keys drawn as keys, and every shortcut the program declares is on it",
            steps: [
                () => {
                    appRoot.currentTopLevel = appRoot.topInstalledComp;
                    const entries = appRoot.header.menuActions.map(action => action.objectName);
                    compare(entries.join(","), "preferences,sources,shortcuts,about", "entries of the menu");
                    key(Qt.Key_Comma, Qt.ControlModifier | Qt.AltModifier);
                },
                () => {
                    compare(typeName(page), "SoukShortcutsPage", "Ctrl+Alt+, opens the page of the keyboard shortcuts");
                    const groups = findItems(page, item => item.objectName === "shortcutGroup" && item.visible);
                    verify(groups.length >= 3, "the shortcuts are in groups: " + groups.map(group => group.title).join(", "));
                    const rows = findItems(page, item => item.objectName === "shortcutRow" && item.visible);
                    const listed = rows.map(row => row.keys);
                    verify(rows.length >= 8 && rows.every(row => row.text.length > 0 && row.keys.length > 0), "each row says what its keys do: " + listed.join(", "));
                    const preferences = rows.find(row => row.keys === "Ctrl+Shift+,");
                    verify(preferences !== undefined, "Preferences is listed with Ctrl+Shift+,");
                    compare(findItems(preferences, item => item.objectName === "keyCap" && item.visible).map(cap => cap.text).join(" "), "Ctrl Shift ,",
                            "its keys are drawn one by one, as keys");
                    // Every shortcut the program declares (the actions of the window with a
                    // shortcut, the Shortcut objects of the window and of its header) is listed
                    const declared = root.declaredShortcuts();
                    verify(declared.length >= 5, "the program declares its shortcuts: " + declared.join(", "));
                    const missing = declared.filter(keys => !listed.includes(keys));
                    compare(missing.join(", "), "", `every shortcut the program declares is on the page (declared: ${declared.join(", ")}; listed: ${listed.join(", ")})`);
                    // And the tabs, by Alt and their letter
                    const tabs = Array.from(appRoot.tabActions).map(action => appRoot.mnemonicKeys(action.text));
                    verify(tabs.length >= 3 && tabs.every(keys => listed.includes(keys)), "the tabs are listed with their Alt key: " + tabs.join(", "));
                    key(Qt.Key_E, Qt.AltModifier);
                },
                () => {
                    compare(appRoot.currentTopLevel, appRoot.topBrowsingComp, "Alt+E leaves the page for Explore");
                    key(Qt.Key_Comma, Qt.ControlModifier | Qt.AltModifier);
                },
                () => {
                    compare(typeName(page), "SoukShortcutsPage", "Ctrl+Alt+, opens it again");
                },
                () => {
                    root.messages = [];
                    key(Qt.Key_F5);
                },
                () => {
                    verify(root.messages.some(message => message.includes("Checking for updates")), "F5 starts a refresh (the dummy backend says so)");
                    key(Qt.Key_Escape);
                },
            ],
        },
        {
            // Lot 22, part A1, on the dialog of a message of a backend ("Update Issue"). After the
            // refresh above: the message is sent as a backend sends one.
            name: "The dialog \"Update Issue\": Tab reaches \"See Technical Details\", Return shows them; again with Enter; Escape closes it",
            steps: [
                () => appRoot.currentTopLevel = appRoot.topInstalledComp,
                () => Discover.ResourcesModel.passiveMessage("The backend says: boom."),
                () => {
                    verify(dialogText("There was an issue during the update or installation process. Please try again later.") !== null, "the dialog shows");
                    verify(dialogText("The backend says: boom.") === null, "without the details");
                    verify(tabToDialogButton("See Technical Details"), "Tab reaches \"See Technical Details\"");
                    key(Qt.Key_Return);
                },
                () => {
                    verify(dialogText("The backend says: boom.") !== null, "Return on the button shows the details");
                    key(Qt.Key_Escape);
                },
                () => {
                    verify(dialogText("The backend says: boom.") === null, "Escape closes the dialog");
                    Discover.ResourcesModel.passiveMessage("The backend says: boom.");
                },
                () => {
                    verify(tabToDialogButton("See Technical Details"), "the dialog again: Tab reaches \"See Technical Details\"");
                    key(Qt.Key_Enter, Qt.KeypadModifier);
                },
                () => {
                    verify(dialogText("The backend says: boom.") !== null, "Enter on the button shows the details");
                    key(Qt.Key_Escape);
                },
                () => verify(dialogText("The backend says: boom.") === null, "Escape closes the dialog"),
            ],
        },
    ]

    // Sources named like those of Mageia 10 and of fwupd, for the dummy backend
    readonly property var mageiaSources: [
        "mageia-x86_64", "updates-x86_64", "mageia-x86_64-nonfree", "updates-x86_64-nonfree", "mageia-x86_64-tainted", "updates-x86_64-tainted",
        "mageia-i686", "updates-i686", "mageia-i686-nonfree", "updates-i686-nonfree", "mageia-i686-tainted", "updates-i686-tainted",
        "updates_testing-x86_64", "backports-x86_64", "mageia-x86_64-debuginfo", "lvfs", "lvfs-testing", "vendor-directory",
    ]

    // Turn a source of the Sources page on or off through the model, as its switch does
    function setSource(id: string, on: bool): void {
        const source = page.sourceById(id);
        verify(source !== null, "the source exists: " + id);
        Discover.SourcesModel.setData(Discover.SourcesModel.index(source.index, 0), on ? Qt.Checked : Qt.Unchecked, Qt.CheckStateRole);
    }

    // Press Tab until the item with this object name has the focus
    function tabTo(objectName: string): bool {
        for (let presses = 0; presses < 300; presses++) {
            if (appRoot.activeFocusItem?.objectName === objectName) {
                return true;
            }
            key(Qt.Key_Tab);
        }
        return appRoot.activeFocusItem?.objectName === objectName;
    }

    // Press Tab until the button with this text has the focus (a button of a page takes the name
    // of its action, with "&" before a letter)
    function tabToButton(text: string): bool {
        for (let presses = 0; presses < 60; presses++) {
            if ((appRoot.activeFocusItem?.text ?? "").replace("&", "") === text) {
                return true;
            }
            key(Qt.Key_Tab);
        }
        return false;
    }

    property int refreshRequests: 0

    // Group switch lot: the change number holdAt of the group being changed (0: the first) is
    // held back when the dummy backend makes it: the source goes back as it was, and the test
    // says for the backend holdReport ("working", "failed", or "": nothing), as PackageKit does
    property int holdAt: -1
    property string holdReport: ""
    property string heldId: ""
    function holdChange(topLeft: var, bottomRight: var, roles: var): void {
        if (root.holdAt < 0 || page.chainGroup === "" || page.chainDone !== root.holdAt) {
            return;
        }
        const id = Discover.SourcesModel.data(topLeft, Discover.AbstractSourcesBackend.IdRole);
        const on = Discover.SourcesModel.data(topLeft, Qt.CheckStateRole) !== Qt.Unchecked;
        if (id !== page.chainWaitingFor || on !== page.chainWanted) {
            return;
        }
        root.holdAt = -1;
        root.heldId = id;
        setSource(id, !on);
        if (root.holdReport.length > 0) {
            Discover.SourcesModel.sources[0].sourceChangeReported(id, root.holdReport);
        }
    }

    property Item sourceSwitch: null
    property bool sourceWasChecked: false

    // Applications of the selection found before it is replaced
    property int selectionFound: 0
    property int installedTriggers: 0
    Connections {
        target: root.appRoot?.tabActions[1] ?? null
        function onTriggered() {
            root.installedTriggers++;
        }
    }

    // Messages of the backends: the dummy backend sends one when it refreshes
    property var messages: []
    Connections {
        target: Discover.ResourcesModel
        function onPassiveMessage(message) {
            root.messages.push(message);
        }
    }

    // --- runner --------------------------------------------------------------

    property int testIndex: 0
    property int stepIndex: 0
    property int passed: 0
    property int failed: 0
    property int retries: 0
    readonly property int maxRetries: 20

    function finishTest(error: string): void {
        const test = tests[testIndex];
        if (error) {
            failed++;
            console.log(`interactions: FAIL: ${test.name}: ${error}`);
        } else {
            passed++;
            console.log(`interactions: PASS: ${test.name}`);
        }
        testIndex++;
        stepIndex = 0;
    }

    function advance(): void {
        if (testIndex >= tests.length) {
            console.log(`interactions: ${passed} passed, ${failed} failed`);
            Qt.quit();
            return;
        }
        const test = tests[testIndex];
        try {
            // A step that returns "again" waits for something: it runs again
            // after the next pause, at most maxRetries times
            if (test.steps[stepIndex]() === "again") {
                if (++retries > maxRetries) {
                    throw new Error(`still waiting after ${maxRetries} tries`);
                }
            } else {
                retries = 0;
                stepIndex++;
                if (stepIndex >= test.steps.length) {
                    finishTest("");
                }
            }
        } catch (error) {
            retries = 0;
            finishTest(`step ${stepIndex + 1}: ${error.message}`);
        }
        stepTimer.restart();
    }

    Timer {
        id: stepTimer
        interval: root.settle
        onTriggered: root.advance()
    }

    // Give the dummy backend time to load its applications, then start.
    Timer {
        interval: 5000
        running: true
        onTriggered: {
            root.appRoot.requestActivate();
            root.advance();
        }
    }
}
