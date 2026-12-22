/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

/*
 * The work of loading-explore.qml and loading-sources.qml, which only
 * choose the page (see loading-explore.qml).
 *
 * From its first moment the script looks at the page ten times a second:
 * whether the sign of loading shows, and whether what it stands for has
 * come (the cards of the selection on Explore, the cards of the
 * repositories on Sources). It ends once the content has been there for 3
 * seconds, or after 10 minutes.
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    // true: the Sources page; false: Explore
    property bool sources: false
    // Prefix of the lines printed
    property string tag: "loading:"

    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    readonly property double startedAt: Date.now()
    property bool opened: false
    property int ticks: 0
    property int signTicks: 0
    property int signWithContent: 0
    property double signFirst: -1
    property double signLast: -1
    property double contentAt: -1
    property bool signWasTurning: false
    property string signText: ""

    function typeName(item: var): string {
        return item ? item.toString().replace(/_QML.*|\(.*/, "") : "";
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

    function seconds(at: double): string {
        return at < 0 ? "never" : ((at - startedAt) / 1000).toFixed(1) + " s";
    }

    Verdict {
        id: verdict
        tag: root.tag
    }

    Timer {
        interval: 100
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!root.appRoot) {
                return;
            }
            if (!root.opened) {
                root.opened = true;
                if (root.sources) {
                    root.appRoot.currentTopLevel = root.appRoot.topSourcesComp;
                }
                return;
            }
            root.ticks++;
            const wanted = root.sources ? "SoukSourcesPage" : "SoukBrowsingPage";
            if (root.typeName(root.page) !== wanted) {
                return;
            }
            const sign = root.findItem(root.page, item => item.objectName === (root.sources ? "repositoriesLoading" : "selectionLoading"));
            // What the sign stands for: the cards of the selection, or the groups of repositories
            const content = root.sources
                ? root.countItems(root.page, item => (item.objectName ?? "").startsWith("group") && item.visible)
                : root.countItems(root.page, item => root.typeName(item) === "SoukAppCard" && item.visible);
            const now = Date.now();
            if (sign && sign.visible) {
                root.signTicks++;
                if (root.signFirst < 0) {
                    root.signFirst = now;
                    console.log(root.tag, root.seconds(now), "the sign of loading shows");
                }
                root.signLast = now;
                root.signWasTurning = root.signWasTurning || root.findItem(sign, item => item.running === true) !== null;
                root.signText = root.findItem(sign, item => typeof item.text === "string" && item.text.length > 0)?.text ?? "";
                if (content > 0) {
                    root.signWithContent++;
                }
            }
            if (content > 0 && root.contentAt < 0) {
                root.contentAt = now;
                console.log(root.tag, root.seconds(now), "the content is there:", content, root.sources ? "groups of repositories" : "cards of the selection");
            }
            const late = now - root.startedAt > 10 * 60 * 1000;
            if (!late && (root.contentAt < 0 || now - root.contentAt < 3000)) {
                return;
            }
            stop();
            console.log(root.tag, `the sign showed from ${root.seconds(root.signFirst)} to ${root.seconds(root.signLast)} (${root.signTicks} looks), the content came at ${root.seconds(root.contentAt)}; the sign said: "${root.signText}"`);
            verdict.check(root.contentAt > 0, "the content came within 10 minutes");
            verdict.check(root.signFirst > 0 && (root.contentAt < 0 || root.signFirst < root.contentAt), "the sign of loading showed before the content");
            verdict.check(root.signWasTurning, "it turned");
            verdict.check(root.signText.length > 0, `with a word: "${root.signText}"`);
            // One look may fall between the content and the sign that leaves
            verdict.check(root.signWithContent <= 2 && (root.contentAt < 0 || root.signLast - root.contentAt < 500), `the sign left when the content came (${root.signWithContent} looks with both)`);
            verdict.end();
        }
    }
}
