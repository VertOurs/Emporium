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
 * 2. The Updates tab, F5, then the end of the refresh that F5 starts:
 *    nothing fetching (Discover.ResourcesModel.fetchingUpdatesProgress at
 *    100), no task, the page in the state "has-updates" with rootcerts in
 *    its model, all of it for 5 s without a change (checked). The model,
 *    not the rows drawn: with many updates the row of rootcerts may never be
 *    made (first full run, 18 Dec.). Not the first "has-updates" after F5:
 *    on the second full run (19 Dec.) the scenario read rootcerts in the
 *    list of before the refresh, 0.2 s after F5; the refresh then emptied
 *    the list (the page said "Up to date", only "Refresh" left), and the
 *    first action of the page, pressed as "Update All", was "Refresh". The
 *    page does not say "fetching" during that refresh: its state follows
 *    ResourcesUpdatesModel.isFetching, which does not change then
 *    (PackageKitBackend::refreshCache() emits fetchingChanged before the
 *    refresher exists, as in KDE v6.5.6; read in the source, not seen at
 *    run time), hence fetchingUpdatesProgress.
 *    When the page says that nothing is to update while rootcerts is
 *    pending (a state "now-uptodate", "uptodate", "medium", "low" or
 *    "unknown"), a picture and a point to judge, not a failure: the states
 *    are those of UpdatesPage.qml of KDE, unchanged; nothing of Emporium is
 *    changed here.
 * 3. "Update All", found by what it is (the action of the page whose icon is
 *    "update-none" and that has "hasErrors", SoukUpdatesPage.qml), not by
 *    its place among the actions of the page; missing or disabled: a failed
 *    check that says the state and the actions, and the end. Pressed only
 *    when the model holds nothing but rootcerts and the packages of the
 *    same name family ("rootcerts-…", which the host's downgrade of
 *    rootcerts may take along): with any other update it would update the
 *    VM for real in the middle of a run, so the scenario fails without
 *    pressing it. The host checks the same before starting Emporium
 *    (tools/vm-acceptance.sh, updates_alone). Then: no password window
 *    (org.freedesktop.packagekit.system-update is "yes", docs/POLKIT.md); a
 *    picture of the line of the tasks while it works; at the end nothing is
 *    left to update, and the host checks that dnf has no update of rootcerts
 *    pending.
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

    // What the page showed since it was opened (observe())
    property string lastSeen: ""
    property double f5At: 0
    property real upToDateFrom: -1
    property real upToDateTo: -1
    property var upToDateStates: []
    property bool updatePressed: false
    property double settledSince: 0
    readonly property var nothingToUpdate: ["now-uptodate", "uptodate", "medium", "low", "unknown"]

    function seconds(): real {
        return (Date.now() - root.startedAt) / 1000;
    }

    // 100 when no backend fetches; the PackageKit backend gives the
    // percentage of its refresh while it runs (PackageKitBackend.cpp)
    function fetching(): int {
        return Discover.ResourcesModel.fetchingUpdatesProgress;
    }

    // The package names of the updates in the model of the Updates page
    function updateNames(): var {
        const model = root.page?.updateModel ?? null;
        const names = [];
        if (!model) {
            return names;
        }
        for (let row = 0; row < model.rowCount(); row++) {
            const resource = model.data(model.index(row, 0), Discover.UpdateModel.ResourceRole);
            names.push(resource ? String(resource.packageName || resource.name) : "?");
        }
        return names;
    }

    function rootcertsListed(): bool {
        return root.updateNames().includes("rootcerts");
    }

    function pageState(): string {
        return String(root.page?.state ?? "");
    }

    // Each change of what the page shows, in the log; and when the page says
    // that nothing is to update while rootcerts is pending (the host made it
    // pending before the start), the times and a picture
    function observe(): void {
        if (root.typeName(root.page) !== "SoukUpdatesPage" || root.updatePressed) {
            return;
        }
        const state = root.pageState();
        const seen = `page state "${state}", ${root.updateNames().length} update(s) in the model, ${root.fetching() < 100 ? "fetching (" + root.fetching() + " %)" : "nothing fetching"}, ${Discover.TransactionModel.count} task(s)`;
        if (seen !== root.lastSeen) {
            root.lastSeen = seen;
            root.say("now: " + seen);
        }
        if (!root.nothingToUpdate.includes(state)) {
            return;
        }
        const now = root.seconds();
        if (!root.upToDateStates.includes(state)) {
            root.upToDateStates = root.upToDateStates.concat([state]);
        }
        if (root.upToDateFrom < 0) {
            root.upToDateFrom = now;
            root.say(`the page says that nothing is to update (state "${state}") while rootcerts is pending: a picture, and a point to judge`);
            root.shot("updates-said-uptodate", word => root.say(`picture of the page that says nothing is to update: "${word}"`));
        }
        root.upToDateTo = now;
    }

    // The point to judge, once, when the page said that nothing is to update
    function judgeUpToDate(): void {
        if (root.upToDateFrom < 0) {
            return;
        }
        const f5 = root.f5At > 0 ? `F5 à ${((root.f5At - root.startedAt) / 1000).toFixed(1)} s` : "avant F5";
        root.judge(`Capture « updates-said-uptodate » : l'onglet Mises à jour n'a listé aucune mise à jour (états : ${root.upToDateStates.join(", ")}) de ${root.upToDateFrom.toFixed(1)} s à ${root.upToDateTo.toFixed(1)} s (${f5}) alors que la mise à jour de rootcerts était en attente. À juger : peut-être le comportement de KDE (mêmes états dans UpdatesPage.qml de KDE) ; Emporium n'est pas corrigé ici.`);
    }

    // The refresh started by F5 is seen: something fetches, or the page says so
    function refreshSeen(): bool {
        root.observe();
        return root.fetching() < 100 || root.pageState() === "fetching" || root.pageState() === "progressing";
    }

    // The refresh is over and the update of rootcerts is listed, for 5 s
    // without a change of any of these
    function settled(): bool {
        root.observe();
        const now = root.fetching() === 100 && Discover.TransactionModel.count === 0 && root.pageState() === "has-updates"
            && root.page.readyToUpdate === true && root.rootcertsListed();
        if (!now) {
            root.settledSince = 0;
            return false;
        }
        if (root.settledSince === 0) {
            root.settledSince = Date.now();
        }
        return Date.now() - root.settledSince >= 5000;
    }

    // "Update All" of SoukUpdatesPage.qml among the actions of the page, by
    // what it is: its icon "update-none" and its property hasErrors ("Refresh"
    // has the icon "view-refresh" and no hasErrors, "Cancel" "dialog-cancel")
    function updateAction(): var {
        const actions = root.page?.actions ?? [];
        for (let i = 0; i < actions.length; i++) {
            const action = actions[i];
            if (action && action.icon?.name === "update-none" && typeof action.hasErrors === "boolean") {
                return action;
            }
        }
        return null;
    }

    function actionTexts(): string {
        const actions = root.page?.actions ?? [];
        const texts = [];
        for (let i = 0; i < actions.length; i++) {
            texts.push(`"${actions[i]?.text}" (${actions[i]?.icon?.name})`);
        }
        return texts.join(", ") || "none";
    }

    function listed(ok: bool): void {
        const names = root.updateNames();
        root.check(ok, `after F5 and the end of the refresh, the model of the Updates page holds rootcerts, 5 s without a change: page state "${root.pageState()}", ${names.length} update(s) in it, ${Discover.ResourcesModel.updatesCount} known, ${root.fetching() < 100 ? "still fetching (" + root.fetching() + " %)" : "nothing fetching"}, ${Discover.TransactionModel.count} task(s)`);
        root.judgeUpToDate();
        root.shot("updates-listed", () => {
            // Everything again right before the press: the picture took a moment
            const now = root.updateNames();
            const others = now.filter(name => !/^rootcerts(-.+)?$/.test(name));
            if (!root.check(others.length === 0, `no update but rootcerts is listed, so "Update All" updates nothing else: ${others.length} other(s)${others.length > 0 ? " (" + others.slice(0, 20).join(", ") + ")" : ""}`)) {
                root.say(`"Update All" is NOT pressed: it would update the VM for real; update the VM and take the snapshot again`);
                root.end();
                return;
            }
            if (!ok) {
                root.say(`"Update All" is NOT pressed: the refresh is not over, or rootcerts is not listed`);
                root.end();
                return;
            }
            const action = root.updateAction();
            if (!root.check(action !== null, `the action "Update All" is among the actions of the page (icon "update-none"): page state "${root.pageState()}", actions: ${root.actionTexts()}`)) {
                root.end();
                return;
            }
            if (!root.check(action.enabled && action.visible && root.pageState() === "has-updates" && now.includes("rootcerts"),
                            `the action "${action.text}" can be pressed: enabled ${action.enabled}, visible ${action.visible}, page state "${root.pageState()}", rootcerts in the model: ${now.includes("rootcerts")}`)) {
                root.end();
                return;
            }
            root.say(`pressing "${action.text}" (icon "${action.icon.name}")`);
            root.updatePressed = true;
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
            root.waitFor(() => {
                root.observe();
                return root.typeName(root.page) === "SoukUpdatesPage";
            }, 30, "the Updates page is open", open => {
                root.check(open, "the Updates page opens: " + root.typeName(root.page));
                root.observe();
                const sent = events.keyClick(Qt.Key_F5, Qt.NoModifier, -1);
                root.f5At = Date.now();
                root.say(`F5: ${sent ? "sent" : "NOT sent"}`);
                root.waitFor(() => root.refreshSeen(), 20, "the refresh started by F5 is seen", seen => {
                    if (!seen) {
                        root.say("no sign of the refresh within 20 s after F5 (it may have been over before the first look): its end is waited for all the same");
                    }
                    root.waitFor(() => root.settled(), 300, "the refresh is over and the update of rootcerts is listed, 5 s without a change", ok => root.listed(ok));
                });
            });
        });
    }
}
