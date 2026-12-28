/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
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
 * not exist. It prints the remotes Emporium lists after each step.
 * Expected, and checked by the script (code 1 otherwise): the address adds
 * "flathub-beta", named "Flathub Beta" (with "(user)" when remotes go to the
 * user's installation); removing it takes it off the list; the file adds it
 * again; the path that does not exist adds nothing, and since lot 22 the
 * backend refuses it at once (FlatpakRepoAddress.h): the dialog says what to
 * do and the backend says nothing later. Lines start with "add-repo:".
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

    function listed(): bool {
        return root.remotes().split(", ").some(row => row.startsWith(root.remote + " ("));
    }

    Verdict {
        id: verdict
        tag: "add-repo:"
    }

    // What the dialog said about the last address: "" when the backend took it
    property string problem: ""

    function add(text: string): void {
        const component = Qt.createComponent("qrc:/qt/qml/org/kde/discover/qml/SoukAddFlatpakRepoDialog.qml");
        const dialog = component.createObject(root.appRoot, { displayName: "Flatpak", source: root.flatpakSources() });
        dialog.open();
        const field = root.find(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress");
        field.text = text;
        console.log("add-repo: typing", text, "-> the backend is given", dialog.addressFor(text));
        // What "Add" and Return do (lot 22): the dialog only closes once the backend took the address
        dialog.tryToAdd();
        root.problem = dialog.problem;
        console.log("add-repo: the dialog", root.problem.length > 0 ? "stays open (the backend refused) and says: " + root.problem : "closed (the backend took it)");
        dialog.close();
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
            root.messages = root.messages.concat([message]);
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
                verdict.check(!root.listed(), `at the start no remote is named ${root.remote}`);
                root.add(root.address);
                break;
            case 2:
                verdict.check(root.listed(), `the address added the remote ${root.remote}`);
                verdict.check(/flathub-beta \("Flathub Beta( \(user\))?"\)/.test(root.remotes()), 'it is named "Flathub Beta": ' + root.remotes());
                console.log("add-repo: removing", root.remote, "->", root.flatpakSources().removeSource(root.remote));
                break;
            case 3:
                verdict.check(!root.listed(), "removing it took it off the list");
                root.add(root.file);
                break;
            case 4:
                verdict.check(root.listed(), `the file ${root.file} added the remote again`);
                console.log("add-repo: removing", root.remote, "->", root.flatpakSources().removeSource(root.remote));
                break;
            case 5:
                verdict.check(!root.listed(), "removing it took it off the list again");
                root.messages = [];
                root.add("/tmp/does-not-exist.flatpakrepo");
                verdict.check(root.problem.length > 0, "a path that does not exist is refused at once: the dialog stays open and says what to do: " + root.problem);
                break;
            case 6:
                verdict.check(!root.listed(), "a path that does not exist adds nothing");
                verdict.check(root.messages.length === 0, "and the backend said nothing later: " + root.messages.join(" / "));
                break;
            default:
                running = false;
                verdict.end();
            }
        }
    }
}
