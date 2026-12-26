/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * The work of first-launch.qml, busy-at-start.qml and
 * group-slow.qml (first-launch refresh lot, docs/internal/STATE.md), of
 * group-long-change.qml (group switch lot) and of group-catalog.qml (lot 20): the pages a person
 * opens while packagekitd downloads the package lists, started by Emporium
 * or by another program. On PackageKit 1.3.5 (dnf5) the refresh runs in the
 * main loop of packagekitd, which answers no D-Bus call until it is over;
 * tools/check-real.sh makes it last with a repository served slowly
 * (slow-repo.py).
 *
 * The steps, each one waiting "waitSeconds" at most (the steps 1 to 3 that
 * "steps" names, in its order):
 *   1. the Installed page lists applications; while it has none it says it
 *      is still looking, never "Nothing found" (1 s of it is a failure);
 *   2. the page of KMines opens with its buttons;
 *   3. the Sources page shows the switch "Non-free software and codecs";
 *   4. with "groupSwitch": that switch clicked on, then off, each time the
 *      count going from "1 of 4" to "4 of 4" and the switch moving once; at
 *      the end the sources that are on are those of the start;
 *   5. the refresh is over (nothing fetching for 3 s), then 5 s more for a
 *      late message;
 *   6. with "exploreAtEnd": the selection of Explore shows its cards again, as
 *      many as before the first step, each one with a name (lot 20: the
 *      catalogue changed meanwhile, and every name was looked up again).
 * Every error message Emporium shows is a line "ERROR:" (what feeds the
 * window "Update Issue", the messages of the sources and of the tasks, the
 * error page). With "expectRefreshError" at least one is expected, and none
 * may be "Did not receive a reply" (a real error of the refresh is shown,
 * criterion 3); otherwise none is expected. Ends with "RESULT: PASS" and code
 * 0, or "RESULT: FAIL" and code 1 (Verdict.qml).
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot
    readonly property Item page: appRoot?.pageStack.currentItem ?? null

    property string tag: "refresh-pages:"
    property bool expectRefreshError: false
    property bool groupSwitch: false
    property int waitSeconds: 240
    // With groupSwitch: how long a click may work, at most. The page waits for the end of each
    // change however long it lasts (group switch lot); on a runner of the CI whose mirror sent
    // 50 to 100 KiB/s (20 Dec.), the second click of group-slow needed about 390 s, the forced
    // refresh included: 300 s were not enough. The run itself stops after 25 minutes.
    property int groupClickSeconds: 900
    // With groupSwitch: the second click waits for a refresh of the lists that has
    // downloaded for that long (the refresh the page starts once the repositories
    // are on); 0: at once
    property int offDuringRefreshMs: 0
    // Step 6: the selection of Explore, looked up again at the end
    property bool exploreAtEnd: false
    property var cardsAtStart: []
    // The steps 1 to 3, in this order (step 4 follows step 3, then come the steps 5 and 6)
    property var steps: ["installed", "application", "sources"]

    property double startedAt: Date.now()
    property var errors: []
    // The Installed page said "Nothing found" since then (0: it does not)
    property double nothingFoundSince: 0
    property bool nothingFoundFailed: false
    property string sourcesAtStart: ""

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

    function recordError(where: string, text: string): void {
        const message = `${where}: ${text}`;
        root.errors = root.errors.concat([message]);
        root.say("ERROR: " + message);
    }

    // The sources that are on, as SwitchWatch.qml writes them
    function sources(): string {
        const model = Discover.SourcesModel;
        const on = [];
        for (let index = 0; index < model.rowCount(); index++) {
            const modelIndex = model.index(index, 0);
            const id = model.data(modelIndex, Discover.AbstractSourcesBackend.IdRole);
            if (id && model.data(modelIndex, Qt.CheckStateRole) !== Qt.Unchecked) {
                on.push(id);
            }
        }
        return on.join(" ");
    }

    // Runs a step; a script error fails the scenario instead of leaving it waiting
    function guarded(step: var, argument: var): void {
        try {
            step(argument);
        } catch (error) {
            verdict.check(false, `the step ran without a script error: ${error}`);
            verdict.end();
        }
    }

    // waitFor(condition, seconds, what, then): then(true) once condition() holds,
    // or then(false) after that many seconds
    function waitFor(condition: var, seconds: real, what: string, then: var): void {
        waiter.createObject(root, { condition: condition, seconds: seconds, what: what, then: then });
    }

    // The next of the steps 1 to 3, or step 5 when none is left
    function nextStep(): void {
        const step = root.steps.length > 0 ? root.steps[0] : "";
        root.steps = root.steps.slice(1);
        if (step === "installed") {
            root.installed();
        } else if (step === "application") {
            root.application();
        } else if (step === "sources") {
            root.sourcesPage();
        } else {
            root.refreshOver();
        }
    }

    function installed(): void {
        root.say("step 1: the Installed page");
        root.appRoot.currentTopLevel = root.appRoot.topInstalledComp;
        watchInstalled.start();
        root.waitFor(() => root.typeName(root.page) === "SoukInstalledPage" && (root.page.model?.rowCount() ?? 0) > 0, root.waitSeconds, "the Installed page lists applications", ok => {
            watchInstalled.stop();
            verdict.check(ok, `the Installed page lists applications: ${root.page?.model?.rowCount() ?? 0}`);
            verdict.check(!root.nothingFoundFailed, "the Installed page never said \"Nothing found\" while it had no application");
            root.nextStep();
        });
    }

    function application(): void {
        root.say("step 2: the page of KMines");
        app.openApplication("appstream://org.kde.kmines");
        root.waitFor(() => root.typeName(root.page) === "SoukApplicationPage" && root.findItem(root.page, item => item.objectName === "bannerActions" && item.visible) !== null,
                     root.waitSeconds, "the page of KMines is open with its buttons", ok => {
            verdict.check(ok, "the page of KMines opens with its buttons: " + root.typeName(root.page));
            root.nextStep();
        });
    }

    function sourcesPage(): void {
        root.say("step 3: the Sources page");
        root.appRoot.currentTopLevel = root.appRoot.topSourcesComp;
        root.waitFor(() => root.typeName(root.page) === "SoukSourcesPage" && root.findItem(root.page, item => item.objectName === "group-nonfree" && item.visible) !== null,
                     root.waitSeconds, "the Sources page shows the switch of the non-free repositories", ok => {
            verdict.check(ok, "the Sources page shows the switch \"Non-free software and codecs\"");
            if (ok && root.groupSwitch) {
                root.sourcesAtStart = root.sources();
                root.say("sources on at the start: " + root.sourcesAtStart);
                root.group(1);
            } else {
                root.nextStep();
            }
        });
    }

    // Looked up at each use, never kept across a wait (lot 17, point 5)
    function groupRow(): Item {
        return root.findItem(root.page, item => item.objectName === "group-nonfree" && item.visible);
    }

    // Click number "click" (1: on, 2: off) on the switch of the non-free repositories
    function group(click: int): void {
        const row = root.groupRow();
        if (!verdict.check(row !== null, `click ${click}: the page shows the switch`)) {
            root.nextStep();
            return;
        }
        const wanted = click === 1;
        verdict.check(row.checked === !wanted, `click ${click}: before it the switch is ${row.checked ? "ON" : "off"}`);
        groupWatch.counts = [];
        groupWatch.start();
        root.say(`step 4: click ${click} on "${row.text}"`);
        row.clicked();
        root.waitFor(() => root.groupRow()?.busy === false && root.groupRow()?.checked === wanted, root.groupClickSeconds, `the switch is ${wanted ? "ON" : "off"} and idle`, ok => {
            groupWatch.stop();
            const numbers = groupWatch.counts.map(text => parseInt(text.match(/\d+/)?.[0] ?? "0"));
            verdict.check(ok, `click ${click}: the switch moved to ${wanted ? "ON" : "off"} once the work was over`);
            verdict.check(numbers.join(",") === "1,2,3,4", `click ${click}: the count went from 1 to 4: saw "${groupWatch.counts.join('", "')}"`);
            if (click === 1 && root.offDuringRefreshMs > 0) {
                root.waitFor(() => quiet.since === 0, 30, "a refresh of the lists runs", running => {
                    verdict.check(running, "a refresh of the lists runs once the repositories are on");
                    const at = Date.now() + root.offDuringRefreshMs;
                    root.waitFor(() => Date.now() >= at, root.offDuringRefreshMs / 1000 + 1, `${root.offDuringRefreshMs / 1000} s of that refresh`, () => {
                        verdict.check(quiet.since === 0, `the refresh still runs ${root.offDuringRefreshMs / 1000} s later, at the second click`);
                        root.group(2);
                    });
                });
            } else if (click === 1) {
                root.group(2);
            } else {
                const now = root.sources();
                verdict.check(now === root.sourcesAtStart, `the sources that are on are those of the start: "${now}"`);
                root.nextStep();
            }
        });
    }

    function refreshOver(): void {
        root.say("step 5: the end of the refresh");
        root.waitFor(() => quiet.since > 0 && Date.now() - quiet.since > 3000, root.waitSeconds, "nothing is fetching for 3 s", ok => {
            verdict.check(ok, "the refresh of the lists is over");
            lateMessages.start();
        });
    }

    // The names on the cards of the selection of Explore, in order
    function cards(): var {
        const names = [];
        const look = item => {
            if (root.typeName(item) === "SoukAppCard" && item.visible) {
                names.push(item.application?.name ?? "");
            }
            for (const child of item.children) {
                look(child);
            }
        };
        if (root.typeName(root.page) === "SoukBrowsingPage") {
            look(root.page);
        }
        return names;
    }

    function explore(): void {
        root.say("step 6: the selection of Explore");
        root.appRoot.currentTopLevel = root.appRoot.topBrowsingComp;
        root.waitFor(() => root.cards().length >= root.cardsAtStart.length && root.cards().length > 0, 60, `the selection of Explore has its ${root.cardsAtStart.length} cards`, () => {
            const names = root.cards();
            root.say(`${names.length} card(s): ${names.join(", ")}`);
            verdict.check(names.length > 0 && names.every(name => name.length > 0), `every card of the selection has a name (${names.length})`);
            verdict.check(names.slice().sort().join() === root.cardsAtStart.slice().sort().join(), `the selection has the cards of the start (${root.cardsAtStart.length}): ${names.length}`);
            root.conclude();
        });
    }

    function conclude(): void {
        if (root.expectRefreshError) {
            verdict.check(root.errors.length > 0, `Emporium showed the error of the refresh: ${root.errors.length} message(s)`);
            for (const message of root.errors) {
                verdict.check(!message.includes("Did not receive a reply"), `the message is not "Did not receive a reply": ${message}`);
            }
        } else {
            verdict.check(root.errors.length === 0, `Emporium showed no error message: ${root.errors.length}${root.errors.length > 0 ? " (" + root.errors[0] + ")" : ""}`);
        }
        root.say("END");
        verdict.end();
    }

    Verdict {
        id: verdict
        tag: root.tag
    }

    // --- The error messages ------------------------------------------------------

    ErrorWatch {
        onSeen: (where, message) => root.recordError(where, message)
    }

    // --- Watches -------------------------------------------------------------------

    // What the Installed page shows while it has no application: "Nothing found" is the
    // property "nothingFound" of the item that holds that message in ApplicationsListPage.qml
    Timer {
        id: watchInstalled

        interval: 250
        repeat: true
        onTriggered: {
            if (root.typeName(root.page) !== "SoukInstalledPage") {
                return;
            }
            const rows = root.page.model?.rowCount() ?? 0;
            const holder = root.findItem(root.page, item => typeof item.nothingFound === "boolean");
            const nothingFound = holder?.nothingFound ?? false;
            if (!nothingFound) {
                if (root.nothingFoundSince > 0) {
                    root.say(`the Installed page no longer says "Nothing found" (${rows} rows, busy: ${root.page.model.busy})`);
                }
                root.nothingFoundSince = 0;
                return;
            }
            if (root.nothingFoundSince === 0) {
                root.nothingFoundSince = Date.now();
                root.say("the Installed page says \"Nothing found\"");
            } else if (!root.nothingFoundFailed && Date.now() - root.nothingFoundSince >= 1000) {
                root.nothingFoundFailed = true;
            }
        }
    }

    // The count of the switch of a group, each text once in the order seen
    Timer {
        id: groupWatch

        property var counts: []

        interval: 50
        repeat: true
        onTriggered: {
            const row = root.groupRow();
            const text = row?.busy ? row.busyText : "";
            if (text && groupWatch.counts[groupWatch.counts.length - 1] !== text) {
                groupWatch.counts = groupWatch.counts.concat([text]);
                root.say(`the switch says "${text}"`);
            }
        }
    }

    // Since when no backend fetches (0: one does now)
    Timer {
        id: quiet

        property double since: 0
        property string last: ""

        interval: 250
        repeat: true
        running: true
        onTriggered: {
            const fetching = Discover.ResourcesModel.fetchingUpdatesProgress < 100;
            const now = `fetching: ${fetching} (${Discover.ResourcesModel.fetchingUpdatesProgress} %)`;
            if (now !== quiet.last) {
                quiet.last = now;
                root.say(now);
            }
            if (fetching) {
                quiet.since = 0;
            } else if (quiet.since === 0) {
                quiet.since = Date.now();
            }
        }
    }

    Timer {
        id: lateMessages
        interval: 5000
        onTriggered: root.exploreAtEnd ? root.explore() : root.conclude()
    }

    Component {
        id: waiter

        Timer {
            id: waiting

            property var condition
            property real seconds
            property string what
            property var then
            property double since: Date.now()

            interval: 250
            repeat: true
            running: true
            onTriggered: {
                let ok = false;
                try {
                    const condition = waiting.condition;
                    ok = condition();
                } catch (error) {
                    ok = false;
                }
                if (!ok && Date.now() - waiting.since < waiting.seconds * 1000) {
                    return;
                }
                waiting.stop();
                root.say(`${ok ? "" : "NOT "}${waiting.what} (after ${((Date.now() - waiting.since) / 1000).toFixed(1)} s)`);
                root.guarded(waiting.then, ok);
                waiting.destroy();
            }
        }
    }

    // The backends need a moment before the first step
    Timer {
        interval: 8000
        running: true
        onTriggered: {
            root.startedAt = Date.now();
            if (!root.exploreAtEnd) {
                root.nextStep();
                return;
            }
            // 13 entries of the selection have a card without Flathub (selection-cards.qml)
            root.waitFor(() => root.cards().length >= 13, root.waitSeconds, "the selection of Explore has 13 cards at the start", ok => {
                root.cardsAtStart = root.cards();
                verdict.check(ok, `the selection of Explore has its cards at the start: ${root.cardsAtStart.length}`);
                root.nextStep();
            });
        }
    }

    // The longest a run may last
    Timer {
        interval: 25 * 60000
        running: true
        onTriggered: {
            verdict.check(false, "the scenario ended within 25 minutes");
            verdict.end();
        }
    }
}
