/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * Lot 14, second pass, points 3 and 4, first half ("Lot 14 acceptance test,
 * second pass", docs/internal/STATE.md): the state of the owner's VM of
 * 17 Dec., by the gestures of a user on the simple Sources page, as
 * tools/tests/real/add-flathub-beta-simple.qml does on the bench:
 *
 * 1. the switch of Flathub, answered "For me only";
 * 2. "Add Source…" of the card "Flatpak", the address of Flathub Beta, "Add".
 *
 * Expected: both lines show on the page, without a restart; no password
 * window. Nothing is removed: lot14-source-menu.qml, the next start of the
 * program, reads the menu of the sources. Starting state: no Flathub, no
 * Flathub Beta.
 *
 *   tools/vm-acceptance.sh lot14-add-beta      in the VM
 *   tools/check-real.sh vm-lot14-add-beta      on the bench
 */
VmScenario {
    id: root

    readonly property string address: "https://dl.flathub.org/beta-repo/flathub-beta.flatpakrepo"
    property bool answered: false

    maximumMinutes: 20

    // What the Flatpak backend lists, whatever the page shows
    function remotes(): var {
        const model = Discover.SourcesModel;
        const rows = [];
        for (let row = 0; row < Math.min(model.rowCount(), 200); row++) {
            const index = model.index(row, 0);
            const id = model.data(index, Discover.AbstractSourcesBackend.IdRole);
            const backend = model.data(index, Discover.SourcesModel.SourcesBackend);
            if (id && backend?.resourcesBackend?.name === "flatpak-backend") {
                rows.push(id);
            }
        }
        return rows;
    }

    // The lines of the page, looked up at each use: never kept across a wait (VmScenario.qml)
    function flathubLine(): Item {
        return root.findItem(root.page, item => item.objectName === "flathub" && item.visible);
    }

    function betaLine(): Item {
        return root.findItem(root.page, item => item.objectName === "source-flathub-beta" && item.visible && item.height > 0);
    }

    function addBeta(): void {
        root.check(!root.remotes().includes("flathub-beta") && root.betaLine() === null, `before the address is typed, no remote is named flathub-beta: ${root.remotes().join(", ")}`);
        const button = root.findItem(root.page, item => item.objectName === "addFlatpakRepo" && item.visible);
        if (!root.check(button !== null, 'the card "Flatpak" of the Sources page has the button "Add Source…"')) {
            root.end();
            return;
        }
        button.clicked();
        root.waitFor(() => root.findItem(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible) !== null, 20, "the dialog asks for an address", asked => {
            const field = root.findItem(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible);
            if (!root.check(asked && field !== null, "the button opens the dialog that asks for an address or a file")) {
                root.end();
                return;
            }
            field.text = root.address;
            root.shot("add-source-dialog", () => {
                root.say("typing " + root.address);
                root.findItem(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible).accepted();
                root.waitFor(() => root.remotes().includes("flathub-beta") && root.betaLine() !== null, 180, "the line of Flathub Beta shows", shown => {
                    root.check(shown, `the backend lists flathub-beta and the page shows its line, without a restart: ${root.remotes().join(", ")}`);
                    root.shot("sources-with-beta", () => root.end());
                });
            });
        });
    }

    onBegin: {
        root.windows(0, 0);
        root.appRoot.currentTopLevel = root.appRoot.topSourcesComp;
        root.waitFor(() => root.flathubLine() !== null, 60, "the line of Flathub shows", ok => {
            if (!root.check(ok && root.typeName(root.page) === "SoukSourcesPage", "the simple Sources page shows the line of Flathub") || !root.check(!root.flathubLine().checked, "Flathub is off at the start")) {
                root.end();
                return;
            }
            root.flathubLine().clicked();
            root.waitFor(() => root.page.flathubScopeDialog?.visible ?? false, 30, "the page asks where to install", asked => {
                if (root.check(asked, "the page asks where Flatpak applications go")) {
                    const choice = root.findItem(root.appRoot.overlay, item => item.objectName === "flatpakForMeOnly");
                    root.say(`answering "${choice?.text}"`);
                    choice.checked = true;
                    root.page.flathubScopeDialog.accept();
                    root.answered = true;
                }
                let since = 0;
                root.waitFor(() => {
                    const line = root.flathubLine();
                    const done = line !== null && line.checked && !line.busy;
                    since = done ? (since || Date.now()) : 0;
                    return done && Date.now() - since > 3000;
                }, 400, "Flathub is on", on => {
                    root.check(on && root.remotes().includes("flathub"), `Flathub is on and the backend lists it: ${root.remotes().join(", ")}`);
                    root.shot("sources-flathub-on", () => root.addBeta());
                });
            });
        });
    }
}
