/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * The work of group-switch.qml and flathub-switch.qml: on the Sources page,
 * click the line named "line" "clicks" times, each click once the line has
 * been idle for "pause" milliseconds, and print every change of what the
 * line shows (switch, sign of work, count, description) and of the sources.
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    // objectName of the line of the Sources page
    property string line: ""
    property int clicks: 2
    property int pause: 4000
    property string tag: "switch:"
    // The answer given when the line of Flathub asks where to install
    property bool forAllUsers: false

    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    property Item row: null
    property double startedAt: Date.now()
    property string lastLine: ""
    property int done: 0
    property double idleSince: 0
    property int waited: 0
    property bool answered: false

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

    function say(text: string): void {
        console.log(root.tag, ((Date.now() - startedAt) / 1000).toFixed(2), text);
    }

    function sources(): string {
        const model = Discover.SourcesModel;
        const on = [];
        let count = 0;
        for (let index = 0; index < model.rowCount(); index++) {
            const modelIndex = model.index(index, 0);
            const id = model.data(modelIndex, Discover.AbstractSourcesBackend.IdRole);
            if (id) {
                count++;
                if (model.data(modelIndex, Qt.CheckStateRole) !== Qt.Unchecked) {
                    on.push(id);
                }
            }
        }
        return `${on.length} of ${count} sources on: ${on.join(" ")}`;
    }

    Timer {
        interval: 8000
        running: true
        onTriggered: {
            root.startedAt = Date.now();
            root.appRoot.currentTopLevel = root.appRoot.topSourcesComp;
            tick.start();
        }
    }

    Timer {
        id: tick

        interval: 50
        repeat: true
        onTriggered: {
            if (++root.waited > 20 * 400) {
                root.say("GIVING UP after 400 seconds");
                Qt.quit();
                return;
            }
            if (!root.row) {
                root.row = root.findItem(root.page, item => item.objectName === root.line && item.visible);
                if (!root.row) {
                    return;
                }
                root.idleSince = Date.now();
            }
            const sign = root.findItem(root.row, item => item.objectName === "busySign");
            const count = root.row.busyText ? ", count " + root.row.busyText : "";
            const signText = sign?.visible ? " (sign shown" + count + ")" : "";
            const description = root.row.description.split("\n").join(" / ");
            const line = `switch ${root.row.checked ? "ON" : "off"}, ${root.row.busy ? "BUSY" : "idle"}${signText} | ${description} | ${root.sources()}`;
            if (line !== root.lastLine) {
                root.lastLine = line;
                root.say(line);
            }
            const question = root.page.flathubScopeDialog;
            if (question && question.visible && !root.answered) {
                root.answered = true;
                const choice = root.findItem(root.appRoot.overlay, item => item.objectName === (root.forAllUsers ? "flatpakForAllUsers" : "flatpakForMeOnly"));
                root.say(`asked where to install; answering "${choice.text}"`);
                choice.checked = true;
                question.accept();
                root.idleSince = Date.now();
                return;
            }
            if (root.row.busy) {
                root.idleSince = Date.now();
                return;
            }
            if (Date.now() - root.idleSince < root.pause) {
                return;
            }
            if (root.done >= root.clicks) {
                root.say("END");
                Qt.quit();
                return;
            }
            root.done++;
            root.answered = false;
            root.idleSince = Date.now();
            root.say(`click ${root.done} on "${root.row.text}"`);
            root.row.clicked();
        }
    }
}
