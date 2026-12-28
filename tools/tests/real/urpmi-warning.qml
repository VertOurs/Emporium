/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "urpmi-warning" of tools/check-real.sh, which
 * prepares the starting state: an urpmi.cfg with a Nonfree and a Tainted
 * medium that are on, the same repositories off for dnf, and the first start
 * after more than an hour, so that Emporium forces a refresh.
 *
 *   emporium --test tools/tests/real/urpmi-warning.qml --backends packagekit-backend
 *
 * Lot 21, part B (docs/internal/STATE.md; V1 audit, CPP-08). The warning
 * "Repositories used by urpmi… are off for Emporium" showed at 0.1 s and left
 * the screen 4 s after the start, with the refresh, for good. The script notes
 * every message above the pages (ResourcesModel.inlineMessage) and expects:
 *   1. the warning comes, on Explore, with its button;
 *   2. it is there, the same object, during and after the refresh of the
 *      start, then during and after a check that is asked for as F5 does:
 *      it never goes and is never made again (it would blink);
 *   3. "Enable for Emporium", the second repository refused (polkit says no,
 *      as a password window that is closed): the message of the work, then
 *      the warning again, about the repository that is left;
 *   4. "Enable for Emporium" again: the message of the work, then nothing:
 *      the repositories are aligned.
 * Ends with "RESULT: PASS" and code 0, or "RESULT: FAIL" and code 1
 * (Verdict.qml). Lines start with "urpmi-warning:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot
    readonly property Item page: appRoot?.pageStack.currentItem ?? null

    readonly property string tag: "urpmi-warning:"
    readonly property double startedAt: Date.now()
    readonly property Discover.InlineMessage message: Discover.ResourcesModel.inlineMessage
    readonly property bool searching: Discover.ResourcesModel.fetchingUpdatesProgress < 100 || (app?.updatesSearching ?? false)
    property var errors: []
    // What the messages were since the stage began: "warning", "work", "nothing"
    property var seen: []
    property int stage: 0
    property double stageSince: Date.now()
    property double quietSince: 0
    property bool searched: false

    function say(text: string): void {
        console.log(root.tag, ((Date.now() - root.startedAt) / 1000).toFixed(1), text);
    }

    function kind(): string {
        return !root.message ? "nothing" : root.message.iconName === "view-refresh" ? "work" : /urpmi/.test(root.message.message) ? "warning" : "other";
    }

    // The message as the page shows it, null when it does not
    function shown(): Item {
        const find = item => {
            if (!item) {
                return null;
            }
            if (item.visible && item.type !== undefined && item.actions !== undefined && item.text === (root.message?.message ?? "")) {
                return item;
            }
            for (const child of item.children) {
                const found = find(child);
                if (found) {
                    return found;
                }
            }
            return null;
        };
        return root.message ? find(root.page?.header ?? null) ?? find(root.page) : null;
    }

    function next(what: string): void {
        root.stage++;
        root.stageSince = Date.now();
        root.seen = [];
        root.quietSince = 0;
        root.searched = false;
        root.say(`stage ${root.stage}: ${what}`);
    }

    function press(): void {
        const actions = root.message?.actions ?? [];
        if (verdict.check(root.kind() === "warning" && actions.length === 1, `the warning has its button: ${actions.length}`)) {
            root.say(`"${actions[0].text}" is pressed`);
            actions[0].trigger();
        }
    }

    function end(): void {
        clock.stop();
        verdict.check(root.errors.length === 0, `Emporium showed no error message: ${root.errors.length}${root.errors.length > 0 ? " (" + root.errors[0] + ")" : ""}`);
        verdict.end();
    }

    onMessageChanged: {
        root.seen = root.seen.concat([root.kind()]);
        root.say(`the message is now: ${root.message ? root.message.message.replace(/\s+/g, " ").slice(0, 160) : "nothing"}`);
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
            root.searched = root.searched || root.searching;
            root.quietSince = root.searching ? 0 : root.quietSince > 0 ? root.quietSince : now;
            const quiet = root.quietSince > 0 ? (now - root.quietSince) / 1000 : 0;
            const text = root.message?.message ?? "";

            switch (root.stage) {
            case 0:
                if (root.kind() === "warning" && root.shown() !== null) {
                    verdict.check(text.includes("Nonfree") && text.includes("Tainted"), `the warning names Nonfree and Tainted: ${text.slice(0, 120)}`);
                    root.next("the warning is on the page");
                } else if (since > 60) {
                    verdict.check(false, "the warning is on the page within 60 s of the start");
                    root.end();
                }
                return;
            case 1:
            case 2:
                // The refresh of the start, then the check that is asked for
                if ((root.searched && quiet > 4) || since > 90) {
                    const when = root.stage === 1 ? "the refresh of the start" : "a check that was asked for";
                    verdict.check(root.searched && quiet > 4, `${when} ran and ended`);
                    verdict.check(root.seen.length === 0, `the warning did not move during and after ${when}: ${root.seen.length === 0 ? "no change" : root.seen.join(" > ")}`);
                    if (!verdict.check(root.kind() === "warning" && root.shown() !== null, `after ${when}, the warning is on the page`)) {
                        root.end();
                        return;
                    }
                    if (root.stage === 1) {
                        root.next("a check is asked for, as F5 does");
                        Discover.ResourcesModel.updateAction.trigger();
                    } else {
                        root.next("the second repository will be refused");
                        root.press();
                    }
                }
                return;
            case 3:
                if (root.seen.length > 1 && root.kind() === "warning") {
                    const path = root.seen.filter((what, index) => index === 0 || what !== root.seen[index - 1]).join(" > ");
                    verdict.check(path === "work > warning", `the message of the work, then the warning again: ${path}`);
                    verdict.check(!(text.includes("Nonfree") && text.includes("Tainted")), `the warning is about what is left: ${text.slice(0, 120)}`);
                    // The refusal itself is told by a window of the sources or not at all
                    root.errors = [];
                    root.next("again, nothing is refused");
                    root.press();
                } else if (since > 60) {
                    verdict.check(false, `the warning comes back within 60 s of a refusal: ${root.seen.join(" > ")}`);
                    root.end();
                }
                return;
            case 4:
                if (root.kind() === "nothing" && !root.searching) {
                    const path = root.seen.filter((what, index) => index === 0 || what !== root.seen[index - 1]).join(" > ");
                    verdict.check(path === "work > nothing", `the message of the work, then nothing: ${path}`);
                    root.next("the repositories are aligned");
                } else if (since > 120) {
                    verdict.check(false, `the warning goes within 2 minutes, once the repositories are aligned: ${root.seen.join(" > ")}`);
                    root.end();
                }
                return;
            case 5:
                if (since > 3) {
                    verdict.check(root.seen.length === 0, `nothing comes back: ${root.seen.length === 0 ? "no change" : root.seen.join(" > ")}`);
                    root.end();
                }
                return;
            }
        }
    }
}
