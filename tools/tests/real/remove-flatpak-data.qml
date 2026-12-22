/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

/*
 * For a test bench with the real Flatpak backend and Flathub, never run by
 * tools/check.sh: this script really removes an application and deletes the
 * directory of its settings.
 *
 *   emporium --test tools/tests/real/remove-flatpak-data.qml --backends flatpak-backend
 *
 * Start it with KColorChooser installed from Flathub and a directory
 * ~/.var/app/org.kde.kcolorchooser (what the application leaves once it was
 * started). It opens the page of KColorChooser and presses Remove. Expected,
 * and checked by the script (code 1 otherwise): the page then shows the
 * message "KColorChooser is no longer installed, but its settings and data
 * are still on this computer." with one button, "Delete"; pressing it makes
 * the message go away. The texts are printed as the page shows them: in
 * French, tools/check-real.sh expects the sentences of the owner's
 * acceptance test, and it checks that the directory is gone. Lines start
 * with "remove-data:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property string application: "appstream://org.kde.kcolorchooser"
    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    // Looked up again at each tick, never kept (lot 17, point 5)
    property Item control: null
    property Item message: null
    function currentControl(): Item {
        return root.findItem(root.page, item => item.cancelAction !== undefined && item.listener !== undefined && item.application);
    }
    function currentMessage(): Item {
        return root.findItem(root.page, item => root.typeName(item) === "FlatpakRemoveData" && item.visible);
    }
    property int stage: 0
    property int waited: 0
    property bool atWork: false

    function typeName(item: var): string {
        return item ? item.toString().replace(/_QMLTYPE_.*|\(.*/, "") : "";
    }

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

    function giveUp(what: string): void {
        tick.stop();
        verdict.check(false, what);
        verdict.end();
    }

    Verdict {
        id: verdict
        tag: "remove-data:"
    }

    Timer {
        interval: 5000
        running: true
        onTriggered: {
            app.openApplication(root.application);
            tick.start();
        }
    }

    Timer {
        id: tick

        interval: 100
        repeat: true
        onTriggered: {
            if (++root.waited > 10 * 180) {
                root.giveUp("the removal and the message took less than 3 minutes (stopped at stage " + root.stage + ")");
                return;
            }
            if (root.stage > 0) {
                root.control = root.currentControl();
                root.message = root.currentMessage();
                if (!root.control) {
                    return;
                }
            }
            switch (root.stage) {
            case 0: {
                const button = root.findItem(root.page, item => item.objectName === "installOrRemoveButton");
                if (!button || !button.enabled || !button.visible) {
                    return;
                }
                root.control = button.parent;
                const resource = root.control.application;
                console.log(`remove-data: page of ${resource.name} (${resource.displayOrigin}), installed: ${resource.isInstalled}, has data: ${resource.hasData}; button "${button.text}"`);
                if (!verdict.check(resource.isInstalled && resource.hasData, "at the start the application is installed and has left data")) {
                    tick.stop();
                    verdict.end();
                    return;
                }
                verdict.check(button.text === i18n("Remove"), `the button of an installed Flatpak says "${i18n("Remove")}": "${button.text}"`);
                root.control.click();
                root.stage = 1;
                return;
            }
            case 1: {
                const listener = root.control.listener;
                if (listener.isActive) {
                    root.atWork = true;
                    return;
                }
                if (!root.atWork || root.control.application.isInstalled) {
                    return;
                }
                console.log("remove-data: the application is removed");
                root.stage = 2;
                root.waited = 0;
                return;
            }
            case 2: {
                // The message needs the answer of a query to show
                if (!root.message && root.waited < 10 * 20) {
                    return;
                }
                if (!verdict.check(root.message !== null, "the page shows the message about the data left behind")) {
                    tick.stop();
                    verdict.end();
                    return;
                }
                const name = root.control.application.name;
                const sentence = i18ndc("emporium", "@info %1 is the name of an application", "%1 is no longer installed, but its settings and data are still on this computer.", name);
                const verb = i18ndc("emporium", "@action:button deletes the settings and the data that a removed Flatpak application left behind", "Delete");
                // Lot 13, point 5: right under the header, above the tiles (it was under the screenshots)
                const tiles = root.findItem(root.page, item => item.objectName === "informationTiles");
                verdict.check(tiles !== null && root.message.mapToItem(null, 0, 0).y < tiles.mapToItem(null, 0, 0).y, "the message is above the tiles (Version, License)");
                console.log("remove-data: the message says:", root.message.text);
                verdict.check(root.message.text === sentence, `the message is "${sentence}"`);
                const actions = root.message.actions;
                console.log("remove-data: its button says:", actions.length > 0 ? actions[0].text : "(none)");
                verdict.check(actions.length === 1 && actions[0].text === verb && actions[0].enabled, `it has one button, "${verb}"`);
                if (actions.length > 0) {
                    actions[0].trigger();
                }
                root.stage = 3;
                root.waited = 0;
                return;
            }
            case 3: {
                const gone = !root.control.application.hasData && !root.message;
                if (!gone && root.waited < 10 * 10) {
                    return;
                }
                tick.stop();
                verdict.check(!root.control.application.hasData, "after the button the application has no data left");
                verdict.check(!root.message, "and the message is gone");
                verdict.end();
                return;
            }
            }
        }
    }
}
