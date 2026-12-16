/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.discover as Discover

/*
 * For a test bench with the real backends (a mageia:10 container), never run
 * by tools/check.sh.
 *
 *   emporium --test tools/tests/real/update-rpm.qml --backends packagekit-backend
 *
 * To be run with at least one update of an RPM pending (tools/check-real.sh,
 * scenario rpm-update, leaves exactly one). It opens the Updates page,
 * presses "Update All" and watches the line of the tasks at the bottom of
 * the window until the update ends. Owner's acceptance test of 2026-12-15:
 * "Tâches (0 %)" stayed at 0 % from the start to the end. Expected (checked
 * by the script, code 1 otherwise): the line shows a percentage and its bar
 * together, or neither with a sign that turns (lot 14: no bar while the
 * percentage is not known); the update ends and nothing is left to update.
 * Lines start with "update-rpm:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property string tag: "update-rpm:"
    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    property double startedAt: 0
    property int stage: 0
    property int waited: 0
    property string lastLine: ""
    property int samples: 0
    property int samplesWithoutPercentage: 0
    property int samplesWithPercentage: 0
    property var contradictions: []
    // How many times "Refresh" had to be pressed for the page to list the update (see stage 0)
    property int refreshed: 0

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

    Verdict {
        id: verdict
        tag: root.tag
    }

    // The page is opened once the number of updates is known: the backend has
    // then loaded its catalog and asked PackageKit for the updates
    Timer {
        interval: 500
        running: true
        repeat: true
        property int waited: 0
        onTriggered: {
            if (Discover.ResourcesModel.updatesCount === 0 && ++waited < 240) {
                return;
            }
            stop();
            root.startedAt = Date.now();
            console.log(root.tag, `${Discover.ResourcesModel.updatesCount} update(s) known after ${waited / 2} s: opening the Updates page`);
            app.openMode("Update");
            tick.start();
        }
    }

    Timer {
        id: tick

        interval: 50
        repeat: true
        onTriggered: {
            root.waited++;
            if (root.waited > 20 * 300) {
                root.say("GIVING UP after 5 minutes at stage " + root.stage);
                verdict.check(false, "the update ended within 5 minutes (stopped at stage " + root.stage + ")");
                tick.stop();
                verdict.end();
                return;
            }
            const tasks = Discover.TransactionModel.count;
            switch (root.stage) {
            case 0: {
                // The first action of the page is "Update All" once the updates are listed
                const action = root.page?.actions[0] ?? null;
                if (!action || !action.enabled || !action.visible || root.page.state !== "has-updates") {
                    // Said every 10 seconds: when the page never gets ready, the log tells why
                    if (root.waited % 200 === 0) {
                        root.say(`waiting for the updates: page state "${root.page?.state}", ${Discover.ResourcesModel.updatesCount} update(s) known, first action "${action?.text}" ${action?.enabled ? "on" : "off"}`);
                        // A known defect, not the one this script is about: a page opened while
                        // the backend was still adding applications lists nothing, and stays on
                        // "Up to date" although the update is known (docs/internal/STATE.md,
                        // lot 13, point 2, "Found, not fixed"). What a person would do then:
                        // press "Refresh", the only action of the page in that state.
                        if (root.page?.state === "uptodate" && Discover.ResourcesModel.updatesCount > 0 && action?.enabled) {
                            root.refreshed++;
                            root.say(`the page says "Up to date" although ${Discover.ResourcesModel.updatesCount} update(s) are known: pressing "${action.text}" (${root.refreshed})`);
                            action.trigger();
                        }
                    }
                    return;
                }
                root.say(`the Updates page is ready ("${root.page.title}"); pressing "${action.text}"`);
                action.trigger();
                root.stage = 1;
                return;
            }
            case 1: {
                // The line of the tasks, at the bottom of the window: a label and a bar
                const view = root.findItem(root.appRoot.footer, item => item.objectName === "tasksProgress");
                if (!view || tasks === 0) {
                    if (root.samples > 0 && tasks === 0 && root.page.state !== "progressing") {
                        root.stage = 2;
                        end.start();
                    }
                    return;
                }
                // Lot 14: while the percentage is not known the bar is not drawn and a sign turns
                // next to the label; lot 13 drew a bar without a value
                const label = root.findItem(view, item => item instanceof QQC2.Label);
                const bar = root.findItem(view, item => item.objectName === "tasksBar");
                const sign = root.findItem(view, item => item.objectName === "tasksBusy");
                const withPercentage = /[0-9]/.test(label.text);
                const line = `"${label.text}", ${bar.visible ? "bar at " + Math.round(bar.value * 100) + " %" : "no bar"}, sign ${sign.visible ? "turning" : "off"}, Cancel ${root.page.actions[0]?.enabled ? "on" : "off"}`;
                if (line !== root.lastLine) {
                    root.lastLine = line;
                    root.say(line);
                }
                root.samples++;
                if (withPercentage) {
                    root.samplesWithPercentage++;
                } else {
                    root.samplesWithoutPercentage++;
                }
                if ((withPercentage !== bar.visible || sign.visible === bar.visible) && !root.contradictions.includes(line)) {
                    root.contradictions = root.contradictions.concat([line]);
                }
                return;
            }
            }
        }
    }

    Timer {
        id: end

        // The list of updates is asked again after the update
        interval: 8000
        onTriggered: {
            tick.stop();
            root.say(`END: page state "${root.page.state}", ${root.samples} samples, ${root.samplesWithPercentage} with a percentage, ${root.samplesWithoutPercentage} without; "Refresh" pressed ${root.refreshed} time(s) before the update was listed`);
            verdict.check(root.samples > 0, "the line of the tasks was seen while the update ran");
            verdict.check(root.contradictions.length === 0,
                          `the line shows a percentage and its bar together, or neither and a sign that turns: ${root.contradictions.length === 0 ? "always" : root.contradictions.join(" | ")}`);
            verdict.check(root.page.state !== "has-updates" && root.page.state !== "progressing", `nothing is left to update: the page is in the state "${root.page.state}"`);
            verdict.end();
        }
    }
}
