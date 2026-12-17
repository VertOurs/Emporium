/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * The work of group-switch.qml and of the flathub-switch scripts: on the
 * Sources page, click the line named "line" "clicks" times, each click once
 * the line has been idle for "pause" milliseconds, and print every change of
 * what the line shows (switch, sign of work, count, description) and of the
 * sources. The script checks what docs/TESTING.md expects of a switch for
 * something slow and ends with "RESULT: PASS" and code 0, or "RESULT: FAIL"
 * and code 1.
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    // objectName of the line of the Sources page
    property string line: ""
    property int clicks: 2
    property int pause: 4000
    property string tag: "switch:"
    // The answer given when the line of Flathub asks where to install
    property bool forAllUsers: false

    // What the script expects.
    // The switch at the start: "on", "off", or "" when it is not checked
    property string expectedStart: ""
    // The count next to the sign of work goes from 1 to this number ("1 of 4"… "4 of 4"); 0: no count
    property int expectedCount: 0
    // The sign of work shows right after each click (a group of repositories), or only
    // after the clicks that turn the line on (Flathub: removing the remote takes no time)
    property bool busyWhenTurningOff: true
    // The page asks where to install each time the line is turned on
    property bool expectedQuestion: false
    // After the last click, the sources that are on are the ones of the start
    property bool expectedSameSourcesAtEnd: false
    // After the last click, a new search for expectedApplicationWords finds applications of
    // this origin; "": not checked
    property string expectedApplicationsFrom: ""
    property string expectedApplicationWords: "kcolorchooser"
    // Called with a function to call once done, before the verdict: the scenarios of
    // tools/tests/vm/ take a picture there; null: the verdict comes at once
    property var beforeEnd: null

    // Emitted right after each click, with its number (1 for the first)
    signal lineClicked(int number)

    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    property Item row: null
    property double startedAt: Date.now()
    property string lastLine: ""
    property int done: 0
    property double idleSince: 0
    property int waited: 0
    property bool answered: false

    // What was seen since the last click
    property bool checkedAtClick: false
    property bool clickPending: false
    property bool busySeen: false
    property bool signSeen: false
    property bool movedWhileBusy: false
    property var countsSeen: []
    property string sourcesAtStart: ""
    property var query: null
    property int queryWaited: 0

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

    function sources(): string {
        const model = Discover.SourcesModel;
        const on = [];
        let count = 0;
        for (let index = 0; index < model.rowCount(); index++) {
            const modelIndex = model.index(index, 0);
            const id = model.data(modelIndex, Discover.AbstractSourcesBackend.IdRole);
            if (id) {
                count++;
                if (model.data(modelIndex, Qt.CheckStateRole) !== Qt.Unchecked) {
                    on.push(id);
                }
            }
        }
        return `${on.length} of ${count} sources on: ${on.join(" ")}`;
    }

    // What the click that has just settled did, against what is expected
    function judgeClick(): void {
        const click = `click ${root.done}`;
        const turnedOn = !root.checkedAtClick;
        verdict.check(root.row.checked === turnedOn,
                      `${click}: the switch moved to ${turnedOn ? "ON" : "off"} once the work was over`);
        verdict.check(!root.movedWhileBusy, `${click}: the switch did not move while the line was busy`);
        if (turnedOn || root.busyWhenTurningOff) {
            verdict.check(root.busySeen && root.signSeen, `${click}: the sign of work showed`);
        }
        if (root.expectedCount > 0) {
            // "1 of 4", "2 of 4"…: the first number of each text, in the order seen
            const numbers = root.countsSeen.map(text => parseInt(text.match(/\d+/)?.[0] ?? "0"));
            const wanted = Array.from({ length: root.expectedCount }, (unused, index) => index + 1);
            verdict.check(numbers.join(",") === wanted.join(","),
                          `${click}: the count went from 1 to ${root.expectedCount}: saw "${root.countsSeen.join('", "')}"`);
        }
        if (root.expectedQuestion && turnedOn) {
            verdict.check(root.answered, `${click}: the page asked where to install`);
        }
    }

    function conclude(): void {
        root.say("END");
        const hook = root.beforeEnd;
        if (hook) {
            hook(() => verdict.end());
        } else {
            verdict.end();
        }
    }

    function finish(): void {
        if (root.expectedSameSourcesAtEnd) {
            const now = root.sources();
            verdict.check(now === root.sourcesAtStart, `the sources that are on are those of the start: "${now}"`);
        }
        if (root.expectedApplicationsFrom.length > 0) {
            // What a search asks for; the answer takes a moment
            root.query = Qt.createQmlObject(`import org.kde.discover as Discover; Discover.ResourcesProxyModel { allBackends: true; originFilter: "${root.expectedApplicationsFrom}"; search: "${root.expectedApplicationWords}" }`, root);
            waitForQuery.start();
            return;
        }
        root.conclude();
    }

    Verdict {
        id: verdict
        tag: root.tag
    }

    Timer {
        id: waitForQuery

        interval: 500
        repeat: true
        onTriggered: {
            root.queryWaited++;
            const valid = root.query.count.valid;
            if ((!valid || root.query.count.number === 0) && root.queryWaited < 120) {
                return;
            }
            stop();
            const found = valid ? root.query.count.number : 0;
            verdict.check(found > 0, `a search for "${root.expectedApplicationWords}" finds applications of "${root.expectedApplicationsFrom}": ${found}`);
            root.conclude();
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
            if (++root.waited > 20 * 400) {
                root.say("GIVING UP after 400 seconds");
                stop();
                verdict.check(false, `the ${root.clicks} clicks were done within 400 seconds (${root.done} done${root.row ? "" : ", the line never showed"})`);
                verdict.end();
                return;
            }
            if (!root.row) {
                root.row = root.findItem(root.page, item => item.objectName === root.line && item.visible);
                if (!root.row) {
                    return;
                }
                root.idleSince = Date.now();
                root.sourcesAtStart = root.sources();
                if (root.expectedStart.length > 0) {
                    verdict.check(root.row.checked === (root.expectedStart === "on"),
                                  `at the start the switch is ${root.expectedStart}: it is ${root.row.checked ? "ON" : "off"}`);
                }
            }
            const sign = root.findItem(root.row, item => item.objectName === "busySign");
            const count = root.row.busyText ? ", count " + root.row.busyText : "";
            const signText = sign?.visible ? " (sign shown" + count + ")" : "";
            const description = root.row.description.split("\n").join(" / ");
            const line = `switch ${root.row.checked ? "ON" : "off"}, ${root.row.busy ? "BUSY" : "idle"}${signText} | ${description} | ${root.sources()}`;
            if (line !== root.lastLine) {
                root.lastLine = line;
                root.say(line);
            }
            if (root.clickPending && root.row.busy) {
                root.busySeen = true;
                root.signSeen = root.signSeen || (sign?.visible ?? false);
                if (root.row.checked !== root.checkedAtClick) {
                    root.movedWhileBusy = true;
                }
                if (root.row.busyText && root.countsSeen[root.countsSeen.length - 1] !== root.row.busyText) {
                    root.countsSeen = root.countsSeen.concat([root.row.busyText]);
                }
            }
            const question = root.page.flathubScopeDialog;
            if (question && question.visible && !root.answered) {
                root.answered = true;
                const choice = root.findItem(root.appRoot.overlay, item => item.objectName === (root.forAllUsers ? "flatpakForAllUsers" : "flatpakForMeOnly"));
                root.say(`asked where to install; answering "${choice.text}"`);
                choice.checked = true;
                question.accept();
                root.idleSince = Date.now();
                return;
            }
            if (root.row.busy) {
                root.idleSince = Date.now();
                return;
            }
            if (Date.now() - root.idleSince < root.pause) {
                return;
            }
            if (root.clickPending) {
                root.clickPending = false;
                root.judgeClick();
            }
            if (root.done >= root.clicks) {
                stop();
                root.finish();
                return;
            }
            root.done++;
            root.answered = false;
            root.idleSince = Date.now();
            root.checkedAtClick = root.row.checked;
            root.clickPending = true;
            root.busySeen = false;
            root.signSeen = false;
            root.movedWhileBusy = false;
            root.countsSeen = [];
            root.say(`click ${root.done} on "${root.row.text}"`);
            root.row.clicked();
            root.lineClicked(root.done);
        }
    }
}
