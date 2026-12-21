/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real backends, never run by tools/check.sh.
 *
 *   emporium --test tools/tests/real/source-menu.qml --backends packagekit-backend,flatpak-backend
 *
 * Second half of the scenario source-menu-flathub-beta of
 * tools/check-real.sh (lot 14 fixes, point 1; owner's acceptance test of
 * 2026-12-17: "Flathub Beta a disparu de la fiche alors qu'il était présent
 * avant", the page is not named). The page of an application has a button
 * that says where the application comes from ("From Flathub") and opens a
 * menu with one entry per source that has it.
 *
 * Starting with Flathub and Flathub Beta added for the user by
 * add-flathub-beta-simple.qml, the program started again, firefox installed
 * as an RPM: the script opens the page of each application below, twice,
 * waits until the entries of its menu no longer change, and prints them:
 *
 *   source-menu: <identifier>: entry: <source> [<text of the entry>]
 *   source-menu: <identifier>: <n> entries
 *
 * The script reads the menu itself (the entries a user would get), not the
 * model behind it. It only checks that each page opened and has that menu;
 * which sources must be there is checked by tools/check-real.sh, which asks
 * "flatpak remote-ls" on the day what each remote has: an entry for every
 * source that has the application, Flathub Beta among them, and no entry of
 * Flathub Beta where it does not have it (KMines, 2026-12-17). Lines start
 * with "source-menu:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    // Firefox: an RPM that is installed; GIMP: not installed; KMines: not in Flathub Beta
    readonly property var applications: ["org.mozilla.firefox", "org.gimp.GIMP", "org.kde.kmines"]
    readonly property Item page: appRoot?.pageStack.currentItem ?? null

    property int current: -1
    property int opened: 0
    property int waited: 0
    property int unchanged: 0
    property string last: ""

    function typeName(object: QtObject): string {
        return object ? object.toString().replace(/_QMLTYPE_.*|\(.*/, "") : "null";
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

    // The menu of the sources a button of the page opens: a menu whose entries each stand
    // for a resource. Found by what it is, not by a name: the same script reads the page of
    // an older build.
    function menuOf(item: Item): var {
        if (item.icon === undefined || item.down === undefined) {
            return null;
        }
        for (const object of Array.from(item.data ?? [])) {
            if (object && typeof object.popup === "function" && typeof object.itemAt === "function") {
                return object;
            }
        }
        return null;
    }

    function sourceButton(): Item {
        return root.findItem(root.page, item => root.menuOf(item) !== null);
    }

    // The entries of the menu: the source of each, and its text
    function entries(): var {
        const button = root.sourceButton();
        const menu = button ? root.menuOf(button) : null;
        const found = [];
        for (let index = 0; menu && index < Math.min(menu.count, 32); index++) {
            const entry = menu.itemAt(index);
            const resource = entry?.action?.resource ?? null;
            if (entry) {
                found.push(`${resource?.displayOrigin ?? "?"} [${entry.text}]`);
            }
        }
        return found;
    }

    function open(): void {
        root.opened++;
        root.waited = 0;
        root.unchanged = 0;
        root.last = "";
        app.openApplication("appstream://" + root.applications[root.current]);
    }

    function report(): void {
        const id = root.applications[root.current];
        const resource = root.page?.application ?? null;
        const button = root.sourceButton();
        const found = root.entries();
        verdict.check(root.typeName(root.page) === "SoukApplicationPage" && resource !== null, `${id}: its page opened (${root.typeName(root.page)})`);
        verdict.check(button !== null, `${id}: the page has the menu of the sources`);
        console.log(`source-menu: ${id}: page of "${resource?.name ?? ""}", shown from "${resource?.displayOrigin ?? ""}", installed: ${resource?.isInstalled ?? false}, the button of the source shows: ${button?.visible ?? false}, read after ${root.waited} s on the page opened the ${root.opened === 1 ? "first" : "second"} time`);
        for (const entry of found) {
            console.log(`source-menu: ${id}: entry: ${entry}`);
        }
        console.log(`source-menu: ${id}: ${found.length} entries`);
        // Lot 15 (owner's decision of 2026-12-18): Flathub Beta, added after Flathub, stays in
        // the menu but the page never opens on it, unless the application is installed from it
        const origin = resource?.displayOrigin ?? "";
        verdict.check(!/beta/i.test(origin) || (resource?.isInstalled ?? false), `${id}: the page is not shown from a beta source: "${origin}"`);
        verdict.check(found.length > 0, `${id}: the menu of the sources has at least one entry: ${found.length}`);
        // More than one source: the button that opens the menu shows
        verdict.check(found.length < 2 || (button?.visible ?? false), `${id}: with ${found.length} sources, the button of the source shows`);
    }

    Verdict {
        id: verdict
        tag: "source-menu:"
    }

    // The backends need a moment: PackageKit loads the catalog, Flatpak the ones of its remotes
    Timer {
        interval: 20000
        running: true
        onTriggered: {
            root.current = 0;
            root.open();
            tick.start();
        }
    }

    Timer {
        id: tick

        interval: 1000
        repeat: true
        onTriggered: {
            root.waited++;
            const now = root.typeName(root.page) === "SoukApplicationPage" ? root.entries().join(" | ") : "";
            if (now.length > 0 && now === root.last) {
                root.unchanged++;
            } else {
                root.unchanged = 0;
                root.last = now;
            }
            // The other sources come a moment after the first: the menu must have stayed the
            // same for 10 seconds; 90 seconds at most
            if (root.unchanged < 10 && root.waited < 90) {
                return;
            }
            // A second time, on a new page: the sources have all answered once by now
            if (root.opened < 2) {
                console.log(`source-menu: ${root.applications[root.current]}: first page, after ${root.waited} s: ${now.length > 0 ? now : "no entry"} - opening it again`);
                root.open();
                return;
            }
            root.report();
            if (root.current + 1 < root.applications.length) {
                root.current++;
                root.opened = 0;
                root.open();
            } else {
                stop();
                verdict.end();
            }
        }
    }
}
