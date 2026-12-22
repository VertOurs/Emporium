/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "refresh-offline" of tools/check-real.sh,
 * which prepares the starting state. It changes nothing on the system.
 *
 *   emporium --test tools/tests/real/refresh-offline.qml --backends packagekit-backend
 *
 * Lot 16, point 7 (V1 audit, V1-UI-05; the owner's decision). The first
 * start after more than an hour, without network (the scenario sends every
 * download of dnf to a port nobody listens on), with one update that was
 * known before (rootcerts). Emporium forces a refresh of the lists at its
 * start; that refresh fails. On Main the window "Update Issue" opened
 * although nobody asked for anything, and the Updates page said "Up to
 * date".
 *
 * Expected, and checked by the script:
 *   1. once the refresh of the start is over: no error message was shown
 *      (what feeds the window "Update Issue", the error page); the Updates
 *      page still lists rootcerts, and says above the list that it could not
 *      check for updates;
 *   2. then a refresh the user asks for (what F5 and "Check for Updates"
 *      do): this time its error is shown, and it is not "Did not receive a
 *      reply"; the page still lists rootcerts and still says that it could
 *      not check.
 * Ends with "RESULT: PASS" and code 0, or "RESULT: FAIL" and code 1
 * (Verdict.qml). Lines start with "refresh-offline:".
 *
 * It replaces refresh-error.qml (first-launch refresh lot, criterion 3:
 * "the error of the refresh of the start is shown"), which the owner's
 * decision of lot 16 reverses for a refresh nobody asked for.
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot
    readonly property Item page: appRoot?.pageStack.currentItem ?? null

    readonly property string tag: "refresh-offline:"
    readonly property double startedAt: Date.now()
    property var errors: []
    property int stage: 0
    // Since when nothing fetches (0: something does)
    property double quietSince: 0
    property bool fetchingSeen: false
    property int errorsAtStart: 0

    function say(text: string): void {
        console.log(root.tag, ((Date.now() - root.startedAt) / 1000).toFixed(1), text);
    }

    function typeName(object: var): string {
        return object ? object.toString().replace(/_QML.*|\(.*/, "") : "null";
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

    function recordError(where: string, message: string): void {
        root.errors.push(`${where}: ${message}`);
        root.say(`ERROR: ${where}: ${String(message).replace(/\s+/g, " ").slice(0, 300)}`);
    }

    // The names of the updates the page lists
    function listed(): var {
        const names = [];
        const model = root.page?.updateModel ?? null;
        if (model) {
            for (let row = 0; row < model.rowCount(); row++) {
                names.push(String(model.data(model.index(row, 0), Qt.DisplayRole)));
            }
        }
        return names;
    }

    function fetching(): bool {
        return Discover.ResourcesModel.fetchingUpdatesProgress < 100;
    }

    // What the page says now
    function look(when: string): void {
        const names = root.listed();
        const message = root.findItem(root.page, item => item.objectName === "checkFailedMessage");
        const header = root.page?.header ?? null;
        const above = message ?? root.findItem(header, item => item.objectName === "checkFailedMessage");
        root.say(`${when}: page state "${root.page?.state}", ${names.length} update(s) listed (${names.slice(0, 5).join(", ")}), the check failed: ${app.updatesCheckFailed}, the message above the list shows: ${above?.visible ?? false}, footer "${root.page?.footerLabel ?? ""}"`);
        verdict.check(app.updatesCheckFailed, `${when}: Emporium knows that the check could not be made`);
        verdict.check(names.includes("rootcerts"), `${when}: the update that was known, rootcerts, is still listed: ${names.join(", ")}`);
        verdict.check(root.page?.state === "has-updates", `${when}: the page shows the list, not "Up to date": state "${root.page?.state}"`);
        verdict.check(above !== null && above.visible && above.text.length > 0, `${when}: above the list, the page says that it could not check for updates: "${above?.text ?? ""}"`);
    }

    Verdict {
        id: verdict
        tag: root.tag
    }

    // What feeds the window "Update Issue" and the error page
    Connections {
        target: Discover.ResourcesModel
        function onPassiveMessage(message: string): void {
            root.recordError("Update Issue", message);
        }
    }
    Connections {
        target: app
        ignoreUnknownSignals: true
        function onOpenErrorPage(errorMessage, errorExplanation, buttonText, buttonIcon, buttonUrl): void {
            root.recordError("Error page", `${errorMessage} ${errorExplanation}`);
        }
    }

    Timer {
        interval: 250
        running: true
        repeat: true
        onTriggered: {
            const elapsed = Date.now() - root.startedAt;
            if (elapsed > 15 * 60 * 1000) {
                verdict.check(false, "the scenario ended within 15 minutes (stopped at stage " + root.stage + ")");
                stop();
                verdict.end();
                return;
            }
            if (root.fetching()) {
                root.fetchingSeen = true;
                root.quietSince = 0;
            } else if (root.quietSince === 0) {
                root.quietSince = Date.now();
            }
            const quiet = root.quietSince > 0 && Date.now() - root.quietSince > 5000;
            switch (root.stage) {
            case 0:
                root.appRoot.currentTopLevel = root.appRoot.topUpdateComp;
                root.stage = 1;
                return;
            case 1:
                // The refresh of the start has run and is over: the program knows it failed
                if (root.typeName(root.page) !== "SoukUpdatesPage" || !quiet || !app.updatesCheckFailed) {
                    return;
                }
                root.errorsAtStart = root.errors.length;
                verdict.check(root.errors.length === 0, `the refresh of the start failed and no error message was shown: ${root.errors.length}${root.errors.length > 0 ? " (" + root.errors[0].slice(0, 120) + ")" : ""}`);
                root.look("after the start");
                root.say("asking for a refresh, as F5 does");
                root.fetchingSeen = false;
                root.quietSince = 0;
                Discover.ResourcesModel.updateAction.trigger();
                root.stage = 2;
                return;
            case 2:
                // The refresh that was asked for is over: its error has been shown
                if (!quiet || (!root.fetchingSeen && root.errors.length === root.errorsAtStart && Date.now() - root.quietSince < 60000)) {
                    return;
                }
                const shown = root.errors.slice(root.errorsAtStart);
                verdict.check(shown.length > 0, `the refresh the user asked for failed and its error was shown: ${shown.length} message(s)`);
                for (const message of shown) {
                    verdict.check(!message.includes("Did not receive a reply"), `the message is not "Did not receive a reply": ${message.slice(0, 160)}`);
                }
                root.look("after the refresh that was asked for");
                stop();
                verdict.end();
                return;
            }
        }
    }
}
