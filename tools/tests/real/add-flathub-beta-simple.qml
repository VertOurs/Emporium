/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real backends, never run by tools/check.sh: this
 * script really adds Flatpak remotes, and leaves them.
 *
 *   emporium --test tools/tests/real/add-flathub-beta-simple.qml --backends packagekit-backend,flatpak-backend
 *
 * First half of the scenario source-menu-flathub-beta of
 * tools/check-real.sh (lot 14 fixes, point 1; owner's acceptance test of
 * 2026-12-17: "Flathub Beta a disparu de la fiche alors qu'il était présent
 * avant"). It puts the remotes in the state of the owner's VM, by the
 * gestures of a user on the simple Sources page:
 *
 *   1. the switch of Flathub, answered "For me only" (skipped, and said so,
 *      when Flathub is already on);
 *   2. "Add Source…" of the card "Flatpak", the address of Flathub Beta
 *      below, "Add": the same path as add-repo-simple-page.qml.
 *
 * Expected, and checked by the script (code 1 otherwise): Flathub is on
 * after the switch; no remote is named flathub-beta before the address is
 * typed; the backend then lists it and the page shows its line. The script
 * removes nothing: tools/check-real.sh starts the program again
 * (source-menu.qml), looks where the remote went (the installation of the
 * user or of the system) and puts the remotes back. Lines start with
 * "add-beta:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property string address: "https://dl.flathub.org/beta-repo/flathub-beta.flatpakrepo"
    readonly property string remote: "flathub-beta"
    readonly property Item page: appRoot?.pageStack.currentItem ?? null

    // "start", "flathub", "address", "beta", "end"
    property string stage: "start"
    property int waited: 0
    property int idle: 0
    property bool answered: false
    property double startedAt: Date.now()

    function say(text: string): void {
        console.log("add-beta:", ((Date.now() - startedAt) / 1000).toFixed(1), text);
    }

    function typeName(object: QtObject): string {
        return object ? object.toString().replace(/_QMLTYPE_.*|\(.*/, "") : "null";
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

    // What the Flatpak backend lists, whatever the page shows
    function remotes(): var {
        const model = Discover.SourcesModel;
        const rows = [];
        for (let row = 0; row < model.rowCount(); row++) {
            const index = model.index(row, 0);
            const id = model.data(index, Discover.AbstractSourcesBackend.IdRole);
            const backend = model.data(index, Discover.SourcesModel.SourcesBackend);
            if (id && backend?.resourcesBackend?.name === "flatpak-backend") {
                rows.push(id);
            }
        }
        return rows;
    }

    function line(): Item {
        return root.find(root.page, item => item.objectName === "source-" + root.remote && item.visible && item.height > 0);
    }

    function giveUp(what: string): void {
        tick.stop();
        verdict.check(false, what);
        verdict.end();
    }

    Verdict {
        id: verdict
        tag: "add-beta:"
    }

    Connections {
        target: Discover.ResourcesModel
        function onPassiveMessage(message) {
            root.say("message of the backend: " + message);
        }
    }

    // The backends need a moment
    Timer {
        interval: 8000
        running: true
        onTriggered: {
            root.appRoot.currentTopLevel = root.appRoot.topSourcesComp;
            tick.start();
        }
    }

    Timer {
        id: tick

        interval: 500
        repeat: true
        onTriggered: {
            root.waited++;
            const flathub = root.find(root.page, item => item.objectName === "flathub" && item.visible);
            switch (root.stage) {
            case "start":
                if (!flathub) {
                    if (root.waited > 120) {
                        root.giveUp(`the Sources page shows the line of Flathub within a minute (page: ${root.typeName(root.page)})`);
                    }
                    return;
                }
                verdict.check(root.typeName(root.page) === "SoukSourcesPage", "the simple Sources page is open: " + root.typeName(root.page));
                root.waited = 0;
                if (flathub.checked) {
                    root.say("Flathub is already on (" + root.remotes().join(", ") + "): its switch is left as it is");
                    root.stage = "address";
                } else {
                    root.say("Flathub is off: click on its switch");
                    root.stage = "flathub";
                    flathub.clicked();
                }
                return;
            case "flathub": {
                // The page asks where Flatpak applications go: "For me only", as in the owner's VM
                const question = root.page.flathubScopeDialog;
                if (question && question.visible && !root.answered) {
                    root.answered = true;
                    const choice = root.find(root.appRoot.overlay, item => item.objectName === "flatpakForMeOnly");
                    root.say(`asked where to install; answering "${choice.text}"`);
                    choice.checked = true;
                    question.accept();
                    return;
                }
                // On, and no longer at work, for three seconds
                root.idle = flathub && flathub.checked && !flathub.busy ? root.idle + 1 : 0;
                if (root.idle >= 6) {
                    verdict.check(root.answered, "the page asked where to install, answered \"For me only\"");
                    verdict.check(root.remotes().includes("flathub"), "the switch of Flathub is on and the backend lists flathub: " + root.remotes().join(", "));
                    root.waited = 0;
                    root.stage = "address";
                } else if (root.waited > 2 * 400) {
                    root.giveUp("the switch of Flathub is on within 400 seconds");
                }
                return;
            }
            case "address": {
                verdict.check(!root.remotes().includes(root.remote) && root.line() === null, `before the address is typed no remote is named ${root.remote}: ${root.remotes().join(", ")}`);
                const button = root.find(root.page, item => item.objectName === "addFlatpakRepo" && item.visible);
                if (!verdict.check(button !== null, 'the card "Flatpak" of the Sources page has the button "Add Source…"')) {
                    root.giveUp("the address could be typed");
                    return;
                }
                button.clicked();
                const field = root.find(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible);
                if (!verdict.check(field !== null, "the button opens the dialog that asks for an address or a file")) {
                    root.giveUp("the address could be typed");
                    return;
                }
                field.text = root.address;
                root.say("typing " + root.address);
                field.accepted();
                root.waited = 0;
                root.stage = "beta";
                return;
            }
            case "beta":
                if (root.remotes().includes(root.remote) && root.line() !== null) {
                    verdict.check(true, `the backend lists ${root.remote} and the page shows its line, "${root.line().text}", after ${root.waited / 2} s: ${root.remotes().join(", ")}`);
                    root.waited = 0;
                    root.stage = "end";
                } else if (root.waited > 2 * 180) {
                    root.giveUp(`the backend lists ${root.remote} and the page shows its line within 180 seconds (${root.remotes().join(", ")})`);
                }
                return;
            default:
                // A moment for what the backend still writes, then the end; nothing is removed
                if (root.waited >= 10) {
                    stop();
                    root.say("END - remotes left as they are: " + root.remotes().join(", "));
                    verdict.end();
                }
            }
        }
    }
}
