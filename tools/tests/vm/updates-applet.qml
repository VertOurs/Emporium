/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtTest
import org.kde.discover as Discover

/*
 * Gesture 7 of "Point 8 of the quality lot" (docs/internal/STATE.md), with
 * one RPM update pending (the host puts rootcerts back to an older version):
 *
 * 1. A picture of the whole screen with the panel: whether Mageia's update
 *    applet shows the update is judged by the owner on it (a script cannot
 *    read the panel).
 * 2. The Updates tab, F5: it lists rootcerts (checked).
 * 3. "Update All": no password window (org.freedesktop.packagekit.system-update
 *    is "yes", docs/POLKIT.md); a picture of the line of the tasks while it
 *    works; at the end nothing is left to update, and the host checks that
 *    dnf has no update of rootcerts pending.
 *
 *   tools/vm-acceptance.sh updates-applet      in the VM
 *   tools/check-real.sh vm-updates-applet      on the bench
 */
VmScenario {
    id: root

    Item {
        // Inside the window, so that the key events go to it
        parent: root.appRoot?.contentItem ?? null

        TestEvent {
            id: events
        }
    }

    function rootcertsListed(): bool {
        return root.findItem(root.page, item => typeof item.text === "string" && /rootcerts/i.test(item.text) && item.visible) !== null;
    }

    function listed(ok: bool): void {
        root.check(ok, `after F5 the Updates page lists rootcerts: page state "${root.page?.state}", ${Discover.ResourcesModel.updatesCount} update(s) known`);
        root.shot("updates-listed", () => {
            const action = root.page?.actions[0] ?? null;
            if (!root.check(ok && action !== null && action.enabled, `the first action of the page can be pressed: "${action?.text}"`)) {
                root.end();
                return;
            }
            root.say(`pressing "${action.text}"`);
            action.trigger();
            root.waitFor(() => Discover.TransactionModel.count > 0, 60, "the update started", started => {
                root.check(started, "the update started");
                root.shot("updates-progress", () => {
                    root.waitFor(() => Discover.TransactionModel.count === 0 && root.page.state !== "progressing" && root.page.state !== "has-updates",
                                 900, "the update is over", over => {
                        root.check(over, `the update is over and nothing is left to update: page state "${root.page.state}"`);
                        root.shot("updates-done", () => {
                            root.hostCheck("rootcerts-up-to-date", word => {
                                root.check(word === "yes", `dnf has no update of rootcerts pending any more: ${word}`);
                                root.end();
                            });
                        });
                    });
                });
            });
        });
    }

    onBegin: {
        root.windows(0, 0);
        root.judge("Capture « panel » : l'applet de mises à jour de Mageia, dans le tableau de bord, montre-t-il la mise à jour en attente ?");
        root.judge("Capture « updates-progress » : la ligne des tâches pendant la mise à jour (sans pourcentage tant qu'il n'est pas connu, V2).");
        root.shot("panel", () => {
            app.openMode("Update");
            root.waitFor(() => root.typeName(root.page) === "SoukUpdatesPage", 30, "the Updates page is open", open => {
                root.check(open, "the Updates page opens: " + root.typeName(root.page));
                const sent = events.keyClick(Qt.Key_F5, Qt.NoModifier, -1);
                root.say(`F5: ${sent ? "sent" : "NOT sent"}`);
                root.waitFor(() => root.page.state === "has-updates" && root.rootcertsListed(), 300, "the update of rootcerts is listed", ok => root.listed(ok));
            });
        });
    }
}
