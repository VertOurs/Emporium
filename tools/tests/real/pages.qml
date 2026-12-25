/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

/*
 * For a test bench with the real backends, never run by tools/check.sh. It
 * changes nothing on the system.
 *
 *   emporium --test tools/tests/real/pages.qml --backends packagekit-backend,flatpak-backend
 *
 * Two points of the owner's acceptance test of 2026-12-12 that are about a
 * page as a whole, on the real catalog:
 *
 * - Explore: the categories are at the top, the selection under them, and
 *   both are filled.
 * - About: "Based on KDE Discover" and its version are in the first card,
 *   under the name of the program, without scrolling.
 *
 * The script checks both and ends with "RESULT: PASS" and code 0, or
 * "RESULT: FAIL" and code 1. It prints the line of the About page: in
 * French, tools/check-real.sh expects "Basé sur KDE Discover" and the
 * version tools/upstream-base.sh gives. Lines start with "pages:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property Item page: appRoot?.pageStack.currentItem ?? null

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

    Verdict {
        id: verdict
        tag: "pages:"
    }

    // The backends need a moment to load the catalog and the selection, more on a slow
    // machine: Explore is judged after 40 seconds if it has tiles and cards by then, or after
    // 3 minutes as it is
    property int waited: 0
    Timer {
        id: explore

        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.waited++;
            if (root.waited < 40) {
                return;
            }
            if (root.waited === 40) {
                root.appRoot.currentTopLevel = root.appRoot.topBrowsingComp;
                return;
            }
            const categories = root.findItem(root.page, item => root.typeName(item) === "SoukTileGrid");
            const selection = root.findItem(root.page, item => root.typeName(item) === "SoukSelection");
            const tiles = root.countItems(categories, item => root.typeName(item) === "SoukCategoryTile" && item.visible);
            const cards = root.countItems(selection, item => root.typeName(item) === "SoukAppCard" && item.visible);
            if ((tiles === 0 || cards === 0) && root.waited < 180) {
                return;
            }
            stop();
            console.log("pages: Explore:", tiles, "category tiles,", cards, "cards in the selection");
            verdict.check(categories !== null && categories.visible && tiles > 0, `Explore shows category tiles: ${tiles}`);
            verdict.check(selection !== null && selection.visible && cards > 0, `Explore shows the selection: ${cards} cards`);
            if (categories && selection) {
                const top = categories.mapToItem(root.page, 0, 0).y;
                const under = selection.mapToItem(root.page, 0, 0).y;
                verdict.check(top < under, `the categories (y = ${Math.round(top)}) are above the selection (y = ${Math.round(under)})`);
            }
            app.openMode("About");
            about.start();
        }
    }

    Timer {
        id: about

        interval: 3000
        onTriggered: {
            verdict.check(root.typeName(root.page) === "SoukAboutPage", "the About page is open: " + root.typeName(root.page));
            const basedOn = root.findItem(root.page, item => item.objectName === "basedOn");
            if (verdict.check(basedOn !== null && basedOn.visible, "the line \"Based on KDE Discover\" shows")) {
                console.log("pages: About says:", basedOn.text);
                verdict.check(/KDE Discover \d+\.\d+\.\d+/.test(basedOn.text), "it names KDE Discover and a version: " + basedOn.text);
                const top = basedOn.mapToItem(root.page, 0, 0).y;
                verdict.check(top > 0 && top < root.page.height / 2, `it is in the upper half of the page, without scrolling: y = ${Math.round(top)} of ${Math.round(root.page.height)}`);
            }
            // Lot 17, point 8: the line of the authors of Discover was in English in every language
            console.log("pages: About copyright:", root.page.aboutData.copyrightStatement.replace(/\n/g, " | "));
            const copyright = root.findItem(root.page, item => item.visible && typeof item.text === "string" && item.text.includes("2010-2025"));
            verdict.check(copyright !== null, "the copyright lines show: " + (copyright?.text ?? "nothing").replace(/\n/g, " | "));
            verdict.end();
        }
    }
}
