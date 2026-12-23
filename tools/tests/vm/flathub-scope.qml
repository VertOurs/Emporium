/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

/*
 * Gesture 4 of "Point 8 of the quality lot" (docs/internal/STATE.md): on the
 * Sources page, Flathub on with "For me only" (no password window), off,
 * then on with "For the whole computer" (one window: the remote goes to the
 * installation of the system, org.freedesktop.Flatpak.configure-remote,
 * docs/POLKIT.md). While that window is open the window of Emporium may not
 * answer (known limit, lot 12, point 4): the picture of the window shows it.
 * Starting state: no Flathub. The host checks at the end that the remote is
 * in the installation of the system and not in the one of the user.
 *
 *   tools/vm-acceptance.sh flathub-scope      in the VM
 *   tools/check-real.sh vm-flathub-scope      on the bench
 */
VmScenario {
    id: root

    property bool answered: false

    maximumMinutes: 25

    // The line of Flathub, looked up at each use: never kept across a wait (VmScenario.qml)
    function line(): Item {
        return root.findItem(root.page, item => item.objectName === "flathub" && item.visible);
    }

    // A click on the switch; when the page asks where Flatpak applications go,
    // the answer is the choice named (objectName in SoukSourcesPage.qml)
    function click(choice: string): void {
        root.answered = false;
        const row = root.line();
        root.say(`click on "${row.text}" (${row.checked ? "on" : "off"})`);
        row.clicked();
        if (choice.length > 0) {
            root.waitFor(() => root.page.flathubScopeDialog?.visible ?? false, 30, "the page asks where to install", asked => {
                if (!root.check(asked, "the page asks where Flatpak applications go")) {
                    return;
                }
                const answer = root.findItem(root.appRoot.overlay, item => item.objectName === choice);
                root.say(`answering "${answer?.text}"`);
                answer.checked = true;
                root.page.flathubScopeDialog.accept();
                root.answered = true;
            });
        }
    }

    // Settled: the switch shows the state wanted and the line is no longer at work
    function settled(on: bool, seconds: real, what: string, then: var): void {
        let since = 0;
        root.waitFor(() => {
            const row = root.line();
            const done = row !== null && row.checked === on && !row.busy;
            since = done ? (since || Date.now()) : 0;
            return done && Date.now() - since > 3000;
        }, seconds, what, then);
    }

    onBegin: {
        root.windows(1, 1);
        root.appRoot.currentTopLevel = root.appRoot.topSourcesComp;
        root.waitFor(() => root.line() !== null, 60, "the line of Flathub shows", ok => {
            if (!root.check(ok, "the Sources page shows the line of Flathub") || !root.check(!root.line().checked, "Flathub is off at the start")) {
                root.end();
                return;
            }
            root.click("flatpakForMeOnly");
            root.settled(true, 400, "Flathub is on, for me only", forMe => {
                root.check(forMe && root.answered, "Flathub is on, answered \"For me only\", without a password window");
                root.shot("flathub-for-me", () => {
                    root.click("");
                    root.settled(false, 120, "Flathub is off", off => {
                        root.check(off, "Flathub is off again");
                        root.click("flatpakForAllUsers");
                        root.password("type", word => root.check(word === "typed", `"For the whole computer" opened a password window and the password was typed: ${word}`));
                        root.settled(true, 400, "Flathub is on, for the whole computer", forAll => {
                            root.check(forAll && root.answered, "Flathub is on, answered \"For the whole computer\"");
                            root.shot("flathub-for-all", () => {
                                root.hostCheck("flathub-system", word => {
                                    root.check(word === "yes", `Flathub is in the installation of the system, not of the user: ${word}`);
                                    root.end();
                                });
                            });
                        });
                    });
                });
            });
        });
    }
}
