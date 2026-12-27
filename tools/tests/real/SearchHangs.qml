/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * The work of refresh-hangs.qml and updates-list-hangs.qml (lot 21, part C1,
 * docs/internal/STATE.md; V1 audit, CPP-01): packagekitd accepts a search,
 * then says nothing more. tools/check-real.sh stops it with a signal (SIGSTOP)
 * in the middle of the search and sets the limit of a search to "limitSeconds"
 * (EMPORIUM_SEARCH_LIMIT_S). On Main nothing ended that search: "Fetching
 * updates…" for ever, and every other call waited behind the refresh.
 *
 * The steps, and what is checked:
 *   1. the Updates page lists the updates that are known; with "askFirst" a
 *      check is asked for, as F5 does. The line "search under way" tells
 *      tools/check-real.sh that the next search is the one to stop;
 *   2. the search ends by itself, not before the limit and at most 15 s after
 *      it: the page still lists the same updates, says above them that it
 *      could not check, has no sign that turns, and "Refresh" can be
 *      pressed;
 *   3. for "silentSeconds" more, longer than the 25 s a D-Bus call waits: the
 *      calls that waited were made and get no answer; no more than one error
 *      message for all of them when the user asked, none otherwise;
 *   4. the line "packagekitd may go on" (SIGCONT): the search given up ends
 *      well after all, the message goes, and the updates are listed, once.
 *      With "askWhileSilent" a check was asked for just before: the late end of
 *      the old search must not be taken for the end of the new one;
 *   5. a check that is asked for works, and the page is as at the start.
 * Ends with "RESULT: PASS" and code 0, or "RESULT: FAIL" and code 1
 * (Verdict.qml).
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot
    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    readonly property bool onUpdates: typeName(page) === "SoukUpdatesPage"

    property string tag: "search-hangs:"
    // A check is asked for before the search that is stopped
    property bool askFirst: false
    property int limitSeconds: 10
    property int silentSeconds: 0
    // A check is asked for while packagekitd is still silent: it waits, and then runs next to
    // the late end of the search that was given up
    property bool askWhileSilent: false

    readonly property double startedAt: Date.now()
    readonly property bool fetching: Discover.ResourcesModel.fetchingUpdatesProgress < 100
    property var errors: []
    property var known: []
    property int stage: 0
    property double stageSince: Date.now()
    // Since when the page has said something else, 0 while it searches
    property double quietSince: 0
    // How many searches began since the stage began: a list may last less than a turn of the clock
    property int searches: 0
    onFetchingChanged: {
        if (fetching) {
            searches++;
        }
    }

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

    function listed(): var {
        const names = [];
        const model = root.page?.updateModel ?? null;
        for (let row = 0; model && row < model.rowCount(); row++) {
            names.push(String(model.data(model.index(row, 0), Qt.DisplayRole)));
        }
        return names.sort();
    }

    function sayingFailed(): bool {
        const accept = item => item.objectName === "checkFailedMessage";
        return (root.findItem(root.page, accept) ?? root.findItem(root.page?.header ?? null, accept))?.visible ?? false;
    }

    function refreshAction(): var {
        return Array.from(root.page?.actions ?? []).find(action => (action.text ?? "").replace("&", "") === "Refresh") ?? null;
    }

    function describe(): string {
        return `state "${root.page?.state}", ${root.listed().length} update(s), the page says that the check failed: ${root.sayingFailed()}, ${root.errors.length} error message(s)`;
    }

    function next(what: string): void {
        root.stage++;
        root.stageSince = Date.now();
        root.searches = 0;
        root.say(`stage ${root.stage}: ${what}; ${root.describe()}`);
    }

    function end(): void {
        clock.stop();
        verdict.end();
    }

    // What the page must be with the list that was known, once a check could not be made (failed)
    // or was
    function look(when: string, failed: bool): void {
        const names = root.listed();
        verdict.check(root.page?.state === "has-updates", `${when}: the page shows its list: state "${root.page?.state}"`);
        verdict.check(names.join(" ") === root.known.join(" "), `${when}: the same updates as before are listed: ${names.length} of ${root.known.length}`);
        verdict.check(app.updatesCheckFailed === failed && root.sayingFailed() === failed, `${when}: the page says ${failed ? "" : "no longer "}that it could not check for updates: ${root.sayingFailed()}`);
        verdict.check(!root.fetching && !app.updatesSearching && root.findItem(root.page, item => item.objectName === "updatesLoading" && item.visible) === null, `${when}: nothing turns any more`);
        const refresh = root.refreshAction();
        verdict.check(refresh !== null && refresh.enabled && Discover.ResourcesModel.updateAction.enabled, `${when}: "Refresh" can be pressed: ${refresh?.enabled ?? "no such button"}`);
    }

    function ask(): void {
        root.say("a check is asked for, as F5 does");
        Discover.ResourcesModel.updateAction.trigger();
    }

    Verdict {
        id: verdict
        tag: root.tag
    }

    ErrorWatch {
        onSeen: (where, message) => {
            root.errors = root.errors.concat([`${where}: ${message}`]);
            root.say(`ERROR: ${where}: ${message}`);
        }
    }

    Timer {
        id: clock

        interval: 200
        running: true
        repeat: true
        onTriggered: {
            const now = Date.now();
            const since = (now - root.stageSince) / 1000;
            const searching = root.onUpdates && (root.page.state === "fetching" || root.fetching);
            root.quietSince = searching || !root.onUpdates ? 0 : root.quietSince > 0 ? root.quietSince : now;
            const quiet = root.quietSince > 0 ? (now - root.quietSince) / 1000 : 0;

            switch (root.stage) {
            case 0:
                if (root.appRoot && !root.onUpdates) {
                    root.appRoot.currentTopLevel = root.appRoot.topUpdateComp;
                }
                // The updates the lists on the disk know: read before the page says them
                if (root.onUpdates && root.page.updateModel.rowCount() > 0) {
                    root.known = root.listed();
                }
                if (root.askFirst ? root.known.length > 0 && quiet > 3 : root.known.length > 0 && root.fetching) {
                    root.next("search under way");
                    if (root.askFirst) {
                        root.ask();
                    }
                } else if (since > 120) {
                    verdict.check(false, "the updates that are known are listed within 2 minutes");
                    root.end();
                }
                return;
            case 1:
                if (since > root.limitSeconds - 2 && quiet > 1) {
                    verdict.check(since >= root.limitSeconds - 1, `the search was not given up before its limit of ${root.limitSeconds} s: ${since.toFixed(1)} s`);
                    root.look("at the limit", true);
                    verdict.check(root.errors.length <= (root.askFirst ? 1 : 0), `error messages, at the limit: ${root.errors.length}, at most ${root.askFirst ? 1 : 0} expected`);
                    root.next("the search was given up");
                } else if (since > root.limitSeconds + 20) {
                    verdict.check(false, `the search ended within ${root.limitSeconds + 20} s: ${root.describe()}`);
                    root.end();
                }
                return;
            case 2:
                if (since < root.silentSeconds) {
                    return;
                }
                verdict.check(root.errors.length <= (root.askFirst ? 1 : 0), `${root.silentSeconds} s later, error messages for all the calls: ${root.errors.length}, at most ${root.askFirst ? 1 : 0} expected`);
                verdict.check(root.searches === 0, `the page did not search again meanwhile: ${root.searches}`);
                if (root.askWhileSilent) {
                    root.ask();
                }
                root.next("packagekitd may go on");
                return;
            case 3:
                if (!app.updatesCheckFailed && root.searches > 0 && quiet > 3) {
                    if (!root.askWhileSilent) {
                        verdict.check(root.searches === 1, `the updates are listed once: ${root.searches}`);
                    }
                    root.look("once packagekitd went on", false);
                    root.next("the late end was welcome");
                    root.ask();
                } else if (since > 60) {
                    verdict.check(false, `the late end of the search is taken within 60 s: ${root.describe()}`);
                    root.end();
                }
                return;
            case 4:
                if ((root.searches > 0 && quiet > 3) || since > 60) {
                    verdict.check(root.searches > 0 && quiet > 3, `a check asked for afterwards runs and ends: ${root.searches} search(es)`);
                    root.look("after the next check", false);
                    verdict.check(root.errors.length <= (root.askFirst ? 1 : 0), `error messages in all: ${root.errors.length}, at most ${root.askFirst ? 1 : 0} expected`);
                    root.end();
                }
                return;
            }
        }
    }
}
