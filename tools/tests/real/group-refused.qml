/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "group-refused" of tools/check-real.sh (group
 * switch lot, criterion 3), where polkit says no to the second change of the
 * first click and to the second change of the third click, as when the
 * password window is closed or a wrong password typed.
 *
 * On the Sources page it clicks the switch "Non-free software and codecs"
 * four times, each click once the line has been idle for 3 s, and prints
 * every change of the line. Expected, and checked by the script (code 1
 * otherwise), from a group that is off:
 *   1. on: "1 of 4", "2 of 4", then the group stops: the line is idle, the
 *      group is mixed (the switch off), and the line says "Stopped before the
 *      end: 1 of 4 repositories is on";
 *   2. on again: the group goes on with the rest, "2 of 4" to "4 of 4": the
 *      switch on, the line without "Stopped";
 *   3. off: "1 of 4", "2 of 4", then the group stops, mixed, "Stopped before
 *      the end: 1 of 4 repositories is off";
 *   4. off again (not on): "2 of 4" to "4 of 4", the switch off;
 * at the end the sources that are on are those of the start; the only error
 * messages are the two refusals, from PackageKit (never "Did not receive a
 * reply"). Lines start with "group-refused:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot
    readonly property Item page: appRoot?.pageStack.currentItem ?? null

    readonly property string tag: "group-refused:"
    // What each click asks and is expected to do
    readonly property var clicks: [
        { wanted: true, counts: "1,2", stops: true },
        { wanted: true, counts: "2,3,4", stops: false },
        { wanted: false, counts: "1,2", stops: true },
        { wanted: false, counts: "2,3,4", stops: false },
    ]

    property double startedAt: Date.now()
    // The line, looked up again at each tick (lot 17, point 5): a page made again while the
    // script waits destroys it, and the next line would read null
    property Item row: null
    property bool rowSeen: false
    property int done: 0
    property var errors: []
    property var countsSeen: []
    property string lastLine: ""
    property double idleSince: 0
    property double clickedAt: 0
    property string sourcesAtStart: ""

    function say(text: string): void {
        console.log(root.tag, ((Date.now() - root.startedAt) / 1000).toFixed(1), text);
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

    function recordError(where: string, text: var): void {
        const message = `${where}: ${String(text ?? "").replace(/<[^>]*>/g, " ").replace(/\s+/g, " ").trim().slice(0, 300)}`;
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

    function nonfreeState(): string {
        return root.page && typeof root.page.groupState === "function" ? root.page.groupState("nonfree") : "";
    }

    // What the click that has just settled did, against what is expected
    function judge(): void {
        const click = root.clicks[root.done - 1];
        const name = `click ${root.done} (${click.wanted ? "on" : "off"}${root.done % 2 === 0 ? ", again" : ""})`;
        const numbers = root.countsSeen.map(text => parseInt(text.match(/\d+/)?.[0] ?? "0"));
        verdict.check(numbers.join(",") === click.counts, `${name}: the count went ${click.counts.split(",").join(", ")} (of 4): saw "${root.countsSeen.join('", "')}"`);
        const description = root.row.description;
        if (click.stops) {
            const expected = `Stopped before the end: 1 of 4 repositories is ${click.wanted ? "on" : "off"}.`;
            verdict.check(root.nonfreeState() === "mixed", `${name}: the group stopped with a part of it changed (mixed): ${root.nonfreeState()}`);
            verdict.check(!root.row.checked, `${name}: the switch shows the group as not on`);
            verdict.check(description.includes(expected), `${name}: the line says "${expected}": "${description.split("\n").join(" / ")}"`);
            verdict.check(root.errors.length === (root.done === 1 ? 1 : 2), `${name}: the refusal is shown, one message: ${root.errors.length} in all`);
        } else {
            const state = click.wanted ? "on" : "off";
            verdict.check(root.nonfreeState() === state, `${name}: the group went on with the rest, to the end: ${root.nonfreeState()}`);
            verdict.check(root.row.checked === click.wanted, `${name}: the switch is ${click.wanted ? "ON" : "off"}`);
            verdict.check(!description.includes("Stopped"), `${name}: the line no longer says it stopped: "${description.split("\n").join(" / ")}"`);
        }
    }

    function conclude(): void {
        const now = root.sources();
        verdict.check(now === root.sourcesAtStart, `the sources that are on are those of the start: "${now}"`);
        verdict.check(root.errors.length === 2, `two error messages, the two refusals: ${root.errors.length}`);
        for (const message of root.errors) {
            verdict.check(message.startsWith("Sources: ") && !message.includes("Did not receive a reply"), `the message is the refusal, from PackageKit: ${message}`);
        }
        root.say("END");
        verdict.end();
    }

    Verdict {
        id: verdict
        tag: root.tag
    }

    // --- The error messages, as RefreshPages.qml collects them ---------------------

    Connections {
        target: Discover.ResourcesModel
        function onPassiveMessage(message: string): void {
            root.recordError("Update Issue", message);
        }
    }

    Instantiator {
        model: Discover.SourcesModel.sources

        delegate: Connections {
            required property Discover.AbstractSourcesBackend modelData

            target: modelData
            function onPassiveMessage(message: string): void {
                root.recordError("Sources", message);
            }
        }
    }

    Connections {
        target: app
        ignoreUnknownSignals: true
        function onOpenErrorPage(errorMessage, errorExplanation, buttonText, buttonIcon, buttonUrl): void {
            root.recordError("Error page", `${errorMessage} ${errorExplanation}`);
        }
    }

    // --- The clicks ------------------------------------------------------------------

    // The count next to the switch, each text once in the order seen, while the line is busy.
    // Read at each change of the line, not every 50 ms: a change that polkit refuses at once
    // shows its count for a few milliseconds only.
    function countSeen(): void {
        const text = root.row?.busy ? root.row.busyText : "";
        if (text && root.countsSeen[root.countsSeen.length - 1] !== text) {
            root.countsSeen = root.countsSeen.concat([text]);
        }
    }
    Connections {
        target: root.row
        function onBusyChanged(): void {
            root.countSeen();
        }
        function onBusyTextChanged(): void {
            root.countSeen();
        }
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
            root.row = root.findItem(root.page, item => item.objectName === "group-nonfree" && item.visible);
            if (!root.row) {
                if (!root.rowSeen && Date.now() - root.startedAt > 240000) {
                    tick.stop();
                    verdict.check(false, "the Sources page shows the switch \"Non-free software and codecs\" within 240 s");
                    verdict.end();
                }
                return;
            }
            if (!root.rowSeen) {
                root.rowSeen = true;
                root.sourcesAtStart = root.sources();
                root.say("sources on at the start: " + root.sourcesAtStart);
                verdict.check(root.nonfreeState() === "off" && !root.row.checked, `at the start the group is off: ${root.nonfreeState()}`);
                root.idleSince = Date.now();
            }
            const line = `switch ${root.row.checked ? "ON" : "off"}, ${root.row.busy ? "BUSY " + root.row.busyText : "idle"} | ${root.row.description.split("\n").join(" / ")} | group ${root.nonfreeState()}`;
            if (line !== root.lastLine) {
                root.lastLine = line;
                root.say(line);
            }
            if (root.row.busy) {
                root.idleSince = Date.now();
                if (Date.now() - root.clickedAt > 300000) {
                    tick.stop();
                    verdict.check(false, `click ${root.done} was over within 300 s`);
                    verdict.end();
                }
                return;
            }
            if (Date.now() - root.idleSince < 3000) {
                return;
            }
            if (root.done > 0 && root.clickedAt > 0) {
                root.clickedAt = 0;
                root.judge();
            }
            if (root.done >= root.clicks.length) {
                tick.stop();
                lateMessages.start();
                return;
            }
            root.done++;
            root.countsSeen = [];
            root.clickedAt = Date.now();
            root.idleSince = Date.now();
            root.say(`click ${root.done} on "${root.row.text}"`);
            root.row.clicked();
        }
    }

    // A message that comes late
    Timer {
        id: lateMessages
        interval: 5000
        onTriggered: root.conclude()
    }

    // The longest a run may last
    Timer {
        interval: 20 * 60000
        running: true
        onTriggered: {
            verdict.check(false, "the scenario ended within 20 minutes");
            verdict.end();
        }
    }
}
