/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real PackageKit backend, never run by
 * tools/check.sh: the scenario "whats-new" of tools/check-real.sh. It changes
 * nothing on the system.
 *
 *   emporium --test tools/tests/real/whats-new.qml --backends packagekit-backend
 *
 * Lot 21, part A (docs/internal/STATE.md): "What's New" never showed on the page
 * of an application. The catalogue changes from one day to the next, so the
 * scenario chooses in it, and writes in /run/emporium-bench-whats-new.json:
 *   - "with": an application whose last release has a text, and "words", a few
 *     words of that text;
 *   - "without": an application none of whose releases has one.
 * Expected: on the page of the first the section shows, with these words; on
 * the page of the second it does not; and on the page of the first, once it
 * shows the second (what the menu of the sources does), the text is gone, then
 * back with the first.
 * Ends with "RESULT: PASS" and code 0, or "RESULT: FAIL" and code 1
 * (Verdict.qml). Lines start with "whats-new:".
 *
 * The file is written by tools/check-real.sh, as root, from the catalogue of
 * the distribution; an identifier of another form than the ones it chooses
 * opens nothing.
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot
    readonly property Item page: appRoot?.pageStack.currentItem ?? null

    readonly property string tag: "whats-new:"
    property var chosen: null
    property var first: null
    property var second: null
    property int stage: 0
    property double stageSince: Date.now()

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

    // What the section says to someone who looks at the page, "" when it does not show
    function notes(): string {
        const label = root.findItem(root.page, item => item.objectName === "applicationChangelog");
        return label && label.visible && label.width > 0 && label.height > 0 ? label.text.replace(/<[^>]*>/g, " ").replace(/\s+/g, " ").trim() : "";
    }

    function opened(id: string): bool {
        return root.typeName(root.page) === "SoukApplicationPage" && root.page.application.appstreamId === id;
    }

    function next(): void {
        root.stage++;
        root.stageSince = Date.now();
    }

    function open(id: string): void {
        if (/^[A-Za-z0-9._-]{1,200}$/.test(id)) {
            app.openApplication("appstream://" + id);
        }
    }

    Verdict {
        id: verdict
        tag: root.tag
    }

    Component.onCompleted: {
        const request = new XMLHttpRequest();
        request.onreadystatechange = () => {
            if (request.readyState === XMLHttpRequest.DONE) {
                root.chosen = JSON.parse(request.responseText);
            }
        };
        request.open("GET", "file:///run/emporium-bench-whats-new.json");
        request.send();
    }

    Timer {
        interval: 500
        running: true
        repeat: true
        onTriggered: {
            const since = Date.now() - root.stageSince;
            if (since > 90000) {
                stop();
                verdict.check(false, `stage ${root.stage} within 90 s: page ${root.typeName(root.page)} of ${root.page?.application?.appstreamId ?? "nothing"}`);
                verdict.end();
                return;
            }
            switch (root.stage) {
            case 0:
                if (root.chosen && root.appRoot && since > 3000) {
                    console.log(root.tag, `with notes: ${root.chosen.with}, "${root.chosen.words}"; without: ${root.chosen.without}`);
                    root.open(root.chosen.with);
                    root.next();
                }
                return;
            case 1:
                // The page settles for 2 s
                if (root.opened(root.chosen.with) && since > 2000) {
                    root.first = root.page.application;
                    verdict.check(root.notes().includes(root.chosen.words), `the page of ${root.chosen.with} shows its notes: "${root.notes().slice(0, 120)}"`);
                    root.open(root.chosen.without);
                    root.next();
                }
                return;
            case 2:
                if (root.opened(root.chosen.without) && since > 2000) {
                    root.second = root.page.application;
                    verdict.check(root.notes() === "", `the page of ${root.chosen.without} has no such section: "${root.notes().slice(0, 120)}"`);
                    // As the menu of the sources: another application on the same page
                    root.page.application = root.first;
                    root.next();
                }
                return;
            case 3:
                if (since > 1000) {
                    verdict.check(root.notes().includes(root.chosen.words), `the same page, now of ${root.chosen.with}: "${root.notes().slice(0, 120)}"`);
                    root.page.application = root.second;
                    root.next();
                }
                return;
            case 4:
                if (since > 1000) {
                    stop();
                    verdict.check(root.notes() === "", `the same page, back to ${root.chosen.without}, no notes of the other: "${root.notes().slice(0, 120)}"`);
                    verdict.end();
                }
                return;
            }
        }
    }
}
