/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import "../real"

/*
 * The base of the scenarios of tools/tests/vm/, played in the owner's Mageia
 * VM by tools/vm-acceptance.sh, and on the bench by tools/check-real.sh
 * (scenarios "vm-…"): the steps, the checks (Verdict.qml) and the
 * requests to the host (VmHost.qml, which describes them).
 *
 * Every check is one verdict.check() and the script ends with end(): "vm:
 * RESULT: PASS" and code 0, or "RESULT: FAIL" and code 1 (Verdict.qml).
 */
Item {
    id: scenario

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot
    readonly property Item page: appRoot?.pageStack.currentItem ?? null

    // The backends need a moment before the first step
    property int startDelay: 8000
    // The longest a scenario may last, in minutes: past it, it fails and ends
    property int maximumMinutes: 15
    property double startedAt: Date.now()

    // Emitted once, after startDelay: the first step of the scenario
    signal begin()

    function say(text: string): void {
        console.log("vm:", ((Date.now() - startedAt) / 1000).toFixed(1), text);
    }

    function check(ok: bool, what: string): bool {
        return verdict.check(ok, what);
    }

    function end(): void {
        watchdog.stop();
        verdict.end();
    }

    // Runs a step; a script error fails the scenario instead of leaving it waiting
    function guarded(step: var, argument: var): void {
        try {
            step(argument);
        } catch (error) {
            verdict.check(false, `the step ran without a script error: ${error}`);
            scenario.end();
        }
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

    // The Install or Remove button of the page of an application (InstallApplicationButton.qml:
    // it holds the button, or the progress and Cancel while a task runs), looked up at each use
    // (lot 17, point 5). Never keep an item of a page across a wait: the page may be rebuilt
    // meanwhile (PackageKit that answers late), the item is destroyed and the next line reads
    // null (maximized-remove, 22 Dec.)
    function installControl(): Item {
        return scenario.findItem(scenario.page, item => item.cancelAction !== undefined && item.listener !== undefined && item.application);
    }

    function countItems(item: Item, accept: var): int {
        if (!item) {
            return 0;
        }
        let count = accept(item) ? 1 : 0;
        for (const child of item.children) {
            count += countItems(child, accept);
        }
        return count;
    }

    function typeName(object: var): string {
        return object ? object.toString().replace(/_QML.*|\(.*/, "") : "null";
    }

    // waitFor(condition, seconds, what, then): then(true) once condition() holds,
    // or then(false) after that many seconds (the caller decides what to check)
    function waitFor(condition: var, seconds: real, what: string, then: var): void {
        waiter.createObject(scenario, { condition: condition, seconds: seconds, what: what, then: then });
    }

    function ask(request: string, then: var): void {
        host.ask(request, then);
    }

    function shot(name: string, then: var): void {
        host.shot(name, then);
    }

    function password(verb: string, then: var): void {
        host.password(verb, then);
    }

    function hostCheck(name: string, then: var): void {
        host.hostCheck(name, then);
    }

    function windows(minimum: int, maximum: int): void {
        host.windows(minimum, maximum);
    }

    function judge(text: string): void {
        host.judge(text);
    }

    Verdict {
        id: verdict
        tag: "vm:"
    }

    VmHost {
        id: host
        startedAt: scenario.startedAt
        onFailed: what => {
            verdict.check(false, what);
            scenario.end();
        }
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
                scenario.say(`${ok ? "" : "NOT "}${waiting.what} (after ${((Date.now() - waiting.since) / 1000).toFixed(1)} s)`);
                scenario.guarded(waiting.then, ok);
                waiting.destroy();
            }
        }
    }

    Timer {
        interval: scenario.startDelay
        running: true
        onTriggered: {
            scenario.startedAt = Date.now();
            scenario.guarded(() => scenario.begin(), null);
        }
    }

    Timer {
        id: watchdog

        interval: scenario.maximumMinutes * 60000
        running: true
        onTriggered: {
            verdict.check(false, `the scenario ended within ${scenario.maximumMinutes} minutes`);
            verdict.end();
        }
    }
}
