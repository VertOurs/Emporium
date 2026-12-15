/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real Flatpak backend, never run by
 * tools/check.sh: this script really adds and removes a Flatpak remote.
 *
 *   emporium --test tools/tests/real/add-flatpak-repo.qml --backends flatpak-backend
 *
 * It uses the dialog of the advanced settings (SoukAddFlatpakRepoDialog.qml)
 * three times: with the address below, then, after removing the remote, with
 * the path of a .flatpakrepo file (download it first: curl -o
 * /tmp/flathub-beta.flatpakrepo <the address>), then with a path that does
 * not exist. It prints the remotes Emporium lists after each step. Lines
 * start with "add-repo:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property string address: "https://dl.flathub.org/beta-repo/flathub-beta.flatpakrepo"
    readonly property string file: "/tmp/flathub-beta.flatpakrepo"
    readonly property string remote: "flathub-beta"

    property int step: 0
    property var messages: []

    function flatpakSources(): var {
        for (const backend of Discover.SourcesModel.sources) {
            if (backend.resourcesBackend?.name === "flatpak-backend") {
                return backend;
            }
        }
        return null;
    }

    function remotes(): string {
        const model = Discover.SourcesModel;
        const rows = [];
        for (let row = 0; row < model.rowCount(); row++) {
            const index = model.index(row, 0);
            const id = model.data(index, Discover.AbstractSourcesBackend.IdRole);
            if (id) {
                rows.push(`${id} ("${model.data(index, Qt.DisplayRole)}")`);
            }
        }
        return rows.join(", ");
    }

    function add(text: string): void {
        const component = Qt.createComponent("qrc:/qt/qml/org/kde/discover/qml/SoukAddFlatpakRepoDialog.qml");
        const dialog = component.createObject(root.appRoot, { displayName: "Flatpak", source: root.flatpakSources() });
        dialog.open();
        const field = root.find(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress");
        field.text = text;
        console.log("add-repo: typing", text, "-> the backend is given", dialog.addressFor(text));
        dialog.accept();
        console.log("add-repo: the dialog", dialog.opened ? "stays open (the backend refused)" : "closed (the backend took it)");
        if (dialog.opened) {
            dialog.close();
        }
    }

    function find(item: Item, accept: var): Item {
        if (!item) {
            return null;
        }
        if (accept(item)) {
            return item;
        }
        for (const child of item.children) {
            const found = find(child, accept);
            if (found) {
                return found;
            }
        }
        return null;
    }

    Connections {
        target: Discover.ResourcesModel
        function onPassiveMessage(message) {
            console.log("add-repo: message of the backend:", message);
        }
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        triggeredOnStart: false
        onTriggered: {
            root.step++;
            console.log("add-repo: step", root.step, "- remotes:", root.remotes());
            switch (root.step) {
            case 1:
                root.add(root.address);
                break;
            case 2:
                console.log("add-repo: removing", root.remote, "->", root.flatpakSources().removeSource(root.remote));
                break;
            case 3:
                root.add(root.file);
                break;
            case 4:
                root.add("/tmp/does-not-exist.flatpakrepo");
                break;
            case 5:
                console.log("add-repo: removing", root.remote, "->", root.flatpakSources().removeSource(root.remote));
                break;
            default:
                Qt.quit();
            }
        }
    }
}
