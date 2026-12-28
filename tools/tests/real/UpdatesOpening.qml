/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * The work of updates-during-refresh.qml, updates-at-start.qml and
 * updates-busy.qml (lot 20, docs/internal/STATE.md): the Updates page opened
 * while the updates are searched for. The owner, 25 Dec. 2026: the window
 * froze until the search was over, and only then did the page appear.
 *
 * tools/check-real.sh makes the search last: packagekitd 1.3.5 (dnf5) answers
 * no D-Bus call while it downloads the lists of a repository served slowly
 * (slow-repo.py), for Emporium or for another program.
 *
 * The script opens the page as a click on its entry does (currentTopLevel),
 * and keeps a heartbeat: a timer of 50 ms that notes the longest gap between
 * two of its turns, which is how long the window was frozen, and what the
 * page says; each change of its state is also noted when it happens.
 * Expected, and checked:
 *   - the click gives the hand back in less than 1 s, and no gap lasts more
 *     than 5 s (the bench shows ordinary gaps of up to 1.6 s);
 *   - from the click to the end of the search the page says that it searches:
 *     state "fetching", a sign that turns, with its text and its name for
 *     a screen reader; never "Up to date", a date or a list before;
 *   - that search lasted "searchSeconds" at least after the click: otherwise
 *     the run proves nothing;
 *   - at the end, the list of the updates or "Up to date", and no sign;
 *   - no error message (ErrorWatch.qml).
 * Without "searchExpected" (updates-flatpak-alone.qml) nothing has to be
 * searched for: the page may say so for a moment, and then says what it knows.
 * That scenario also asks, with "progressAtEnd", that the progress of the
 * search is then 100 (lot 22, part E): it stayed at 0.
 * With "visitExplore" the page is left for Explore 3 s after the click and
 * opened again 3 s later, during the search: the same is expected of these
 * two clicks and of the second opening.
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot
    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    readonly property bool onUpdates: typeName(page) === "SoukUpdatesPage"

    // Prefix of the lines printed
    property string tag: "updates-opening:"
    // The click comes that long after the start of the script…
    property int clickAfterMs: 1000
    // …or, when not 0, once updates have been searched for that long without a stop
    property int clickAfterFetchingMs: 0
    property bool visitExplore: false
    property int searchSeconds: 20
    property bool searchExpected: true
    // Lot 22, part E: when not negative, what the progress of the search for updates must be at
    // the end (Discover.ResourcesModel.fetchingUpdatesProgress, 0 to 100)
    property int progressAtEnd: -1

    readonly property int longestClickMs: 1000
    readonly property int longestGapMs: 5000

    readonly property double startedAt: Date.now()
    readonly property bool fetching: Discover.ResourcesModel.fetchingUpdatesProgress < 100
    property double fetchingSince: 0
    property double lastBeat: 0
    property double clickedAt: 0
    // Openings of the page: { at, states: [{ at, text }], looks, withoutSign, named }
    property var openings: []
    // Since when the page no longer says that it searches, 0 while it does
    property double overSince: 0
    property double searchEndedAt: 0
    property real longestGap: 0
    property int gapsOverASecond: 0
    property var clicks: []
    property bool exploreSeen: false
    property var errors: []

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

    // The sign of loading of the page, null when it does not show
    function sign(): Item {
        return root.findItem(root.page, item => item.objectName === "updatesLoading" && item.visible);
    }

    // What a click on an entry of the sidebar does; how long the window is frozen by it
    function click(what: string, component: var): void {
        const before = Date.now();
        root.appRoot.currentTopLevel = component;
        const lasted = Date.now() - before;
        root.clicks = root.clicks.concat([{ what: what, lasted: lasted }]);
        root.say(`click on ${what}: the hand is back after ${lasted} ms`);
    }

    function openUpdates(): void {
        root.openings = root.openings.concat([{ at: Date.now(), states: [], looks: 0, withoutSign: 0, named: 0 }]);
        root.click("Updates", root.appRoot.topUpdateComp);
        root.noteState();
    }

    function noteState(): void {
        const opening = root.openings[root.openings.length - 1];
        if (!root.onUpdates || !opening) {
            return;
        }
        const now = root.page.state;
        if (opening.states[opening.states.length - 1] !== now) {
            opening.states.push(now);
            root.say(`the page is in the state "${now}", it says "${root.page.footerLabel}", its title is "${root.page.title}", ${root.page.updatesView.count} update(s) in its list`);
        }
    }

    function look(now: double): void {
        const opening = root.openings[root.openings.length - 1];
        if (!root.onUpdates || !opening) {
            return;
        }
        root.noteState();
        if (root.page.state !== "fetching") {
            return;
        }
        opening.looks++;
        const sign = root.sign();
        const turning = sign && root.findItem(sign, item => item.running === true && item.visible);
        if (!turning) {
            opening.withoutSign++;
        } else if (root.findItem(sign, item => item.text === "Fetching updates…") && sign.Accessible.name === "Fetching updates…") {
            opening.named++;
        }
    }

    function conclude(ended: bool): void {
        beat.stop();
        for (const click of root.clicks) {
            verdict.check(click.lasted < root.longestClickMs, `the click on ${click.what} gave the hand back in less than ${root.longestClickMs} ms: ${click.lasted} ms`);
        }
        verdict.check(root.longestGap <= root.longestGapMs, `the window was never frozen for more than ${root.longestGapMs / 1000} s: ${(root.longestGap / 1000).toFixed(1)} s at most (${root.gapsOverASecond} gap(s) of more than 1 s)`);
        verdict.check(ended, "the search ended within 5 minutes");
        verdict.check(!root.searchExpected || (root.searchEndedAt - root.clickedAt) / 1000 >= root.searchSeconds, `the search went on for ${root.searchExpected ? root.searchSeconds : 0} s at least after the click: ${((root.searchEndedAt - root.clickedAt) / 1000).toFixed(1)} s`);
        verdict.check(root.openings.length === (root.visitExplore ? 2 : 1), `the page was opened ${root.openings.length} time(s)`);
        if (root.visitExplore) {
            verdict.check(root.exploreSeen, "the page was left for Explore during the search, and Explore showed");
        }
        root.openings.forEach((opening, index) => {
            const last = index === root.openings.length - 1;
            const states = opening.states.join(" > ");
            if (!root.searchExpected && opening.states.length === 1 && states !== "fetching") {
                verdict.check(true, `opening ${index + 1}: the page had nothing to search for: ${states}`);
                return;
            }
            const searchingOnly = last ? opening.states.length === 2 && opening.states[0] === "fetching" : states === "fetching";
            verdict.check(searchingOnly, `opening ${index + 1}: the page said that it searches from the click to the end of the search, and nothing else before: ${states}`);
            // One look may fall while the page is being made
            verdict.check(opening.looks > 5 && opening.withoutSign <= 1, `opening ${index + 1}: a sign turned all that time (${opening.looks} looks, ${opening.withoutSign} without it)`);
            verdict.check(opening.looks > 5 && opening.looks - opening.named <= 1, `opening ${index + 1}: the sign says "Fetching updates…", to a screen reader too (${opening.named} of ${opening.looks} looks)`);
        });
        const state = root.page?.state ?? "";
        const count = root.page?.updatesView?.count ?? -1;
        const upToDate = root.page?.footerLabel === "Up to date" || (state === "medium" && root.page?.title === "Up to date");
        verdict.check(root.onUpdates && (state === "has-updates" ? count > 0 : upToDate), `at the end, the list of the updates or "Up to date": state "${state}", ${count} update(s), "${root.page?.footerLabel}"`);
        verdict.check(root.sign() === null, "at the end, no sign of loading");
        if (root.progressAtEnd >= 0) {
            const progress = Discover.ResourcesModel.fetchingUpdatesProgress;
            verdict.check(progress === root.progressAtEnd, `at the end, the progress of the search for updates is ${root.progressAtEnd}: ${progress}`);
        }
        verdict.check(root.errors.length === 0, `Emporium showed no error message: ${root.errors.length}${root.errors.length > 0 ? " (" + root.errors[0] + ")" : ""}`);
        root.say("END");
        verdict.end();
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

    Connections {
        target: root.onUpdates ? root.page : null
        ignoreUnknownSignals: true
        function onStateChanged(): void {
            root.noteState();
        }
    }

    onFetchingChanged: root.say(`updates are ${root.fetching ? "" : "no longer "}searched for`)

    // The heartbeat. The page is looked at before the clicks of the same turn.
    Timer {
        id: beat

        interval: 50
        repeat: true
        running: true
        onTriggered: {
            const now = Date.now();
            const gap = root.lastBeat > 0 ? now - root.lastBeat : 0;
            root.lastBeat = now;
            if (gap > 1000) {
                root.say(`the window was frozen for ${(gap / 1000).toFixed(1)} s`);
                root.gapsOverASecond++;
            }
            root.longestGap = Math.max(root.longestGap, gap);
            root.fetchingSince = !root.fetching ? 0 : root.fetchingSince > 0 ? root.fetchingSince : now;

            if (root.clickedAt === 0) {
                const due = root.clickAfterFetchingMs > 0
                    ? root.fetchingSince > 0 && now - root.fetchingSince >= root.clickAfterFetchingMs
                    : now - root.startedAt >= root.clickAfterMs;
                if (due && root.appRoot) {
                    root.clickedAt = now;
                    root.openUpdates();
                } else if (now - root.startedAt > 5 * 60000) {
                    root.clickedAt = now;
                    root.conclude(false);
                }
                return;
            }
            root.look(now);
            if (root.visitExplore && root.openings.length === 1) {
                if (root.clicks.length === 1 && now - root.clickedAt >= 3000) {
                    root.click("Explore", root.appRoot.topBrowsingComp);
                } else if (root.clicks.length === 2) {
                    root.exploreSeen = root.exploreSeen || root.typeName(root.page) === "SoukBrowsingPage";
                    if (now - root.clickedAt >= 6000) {
                        root.openUpdates();
                    }
                }
                return;
            }
            // The search is over once the page has said something else for 5 s, and no progress
            // ran meanwhile. The progress alone does not tell: it is over while the calls of
            // Emporium wait for packagekitd, and it stays at 0 when Flatpak has no remote.
            const over = root.onUpdates && root.page.state !== "fetching" && (!root.fetching || !root.searchExpected);
            root.overSince = !over ? 0 : root.overSince > 0 ? root.overSince : now;
            const ended = over && now - root.overSince >= 5000;
            if (ended || now - root.clickedAt > 5 * 60000) {
                root.searchEndedAt = over ? root.overSince : now;
                root.conclude(ended);
            }
        }
    }
}
