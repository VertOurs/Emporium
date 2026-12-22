/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

/*
 * Lot 14, second pass, points 3 and 4, second half ("Lot 14 acceptance test,
 * second pass", docs/internal/STATE.md), after lot14-add-beta.qml: the
 * program started again with Flathub and Flathub Beta added for the user.
 * The page of GIMP, then of Firefox (never started), then of KMines: the
 * button "From …" of the banner opens a menu with one entry per source that
 * has the application. The scenario opens each page twice (the sources answer
 * one after the other), waits until the entries no longer change, opens the
 * menu for the picture, and checks the entries:
 *
 *   GIMP and Firefox: Flathub Beta, Flathub and Mageia (the catalogs of
 *   17 Dec.: Flathub Beta has GIMP and Firefox);
 *   KMines: Flathub and Mageia, and no Flathub Beta (which does not have it).
 *
 * As tools/tests/real/source-menu.qml, the menu is found by what it is (a
 * menu whose entries stand for resources) and read as a user gets it. No
 * password window.
 *
 *   tools/vm-acceptance.sh lot14-source-menu      in the VM
 *   tools/check-real.sh vm-lot14-source-menu      on the bench
 */
VmScenario {
    id: root

    // The name of the picture, then what the menu must have: Beta, Flathub, Mageia
    readonly property var applications: [
        { id: "org.gimp.GIMP", picture: "menu-gimp", beta: true },
        { id: "org.mozilla.firefox", picture: "menu-firefox", beta: true },
        { id: "org.kde.kmines", picture: "menu-kmines", beta: false },
    ]
    property int current: 0
    property int opened: 0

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

    function entries(): var {
        const button = root.sourceButton();
        const menu = button ? root.menuOf(button) : null;
        const found = [];
        for (let index = 0; menu && index < Math.min(menu.count, 32); index++) {
            const entry = menu.itemAt(index);
            if (entry) {
                found.push(`${entry.action?.resource?.displayOrigin ?? "?"} [${entry.text}]`);
            }
        }
        return found;
    }

    // Opens the page, twice, and gives the entries once they stayed the same for 10 s
    function read(then: var): void {
        const wanted = root.applications[root.current];
        app.openApplication("appstream://" + wanted.id);
        let last = "";
        let since = Date.now();
        root.waitFor(() => {
            const now = root.typeName(root.page) === "SoukApplicationPage" ? root.entries().join(" | ") : "";
            if (now !== last || now.length === 0) {
                last = now;
                since = Date.now();
            }
            return now.length > 0 && Date.now() - since >= 10000;
        }, 90, `the menu of ${wanted.id} no longer changes`, then);
    }

    function next(): void {
        if (root.current >= root.applications.length) {
            root.end();
            return;
        }
        const wanted = root.applications[root.current];
        root.read(() => {
            root.say(`${wanted.id}: first page: ${root.entries().join(" | ")} - opening it again`);
            root.read(ok => {
                const found = root.entries();
                root.say(`${wanted.id}: ${found.length} entries: ${found.join(" | ")}`);
                root.check(ok && root.typeName(root.page) === "SoukApplicationPage", `${wanted.id}: its page opened with the menu of the sources`);
                const has = pattern => found.some(entry => pattern.test(entry));
                root.check(has(/beta/i) === wanted.beta, `${wanted.id}: ${wanted.beta ? "an" : "no"} entry of Flathub Beta`);
                root.check(found.some(entry => /flathub/i.test(entry) && !/beta/i.test(entry)), `${wanted.id}: an entry of Flathub`);
                root.check(has(/mageia/i), `${wanted.id}: an entry of Mageia`);
                // Lot 15 (owner's decision of 2026-12-18): Flathub Beta, added after Flathub, stays
                // in the menu but the page never opens on it, unless the application is installed from it
                const resource = root.page?.application ?? null;
                const origin = resource?.displayOrigin ?? "";
                root.say(`${wanted.id}: the page is shown from "${origin}", installed: ${resource?.isInstalled ?? false}`);
                root.check(!/beta/i.test(origin) || (resource?.isInstalled ?? false), `${wanted.id}: the page is not shown from a beta source: "${origin}"`);
                const button = root.sourceButton();
                if (root.check(button !== null && button.visible, `${wanted.id}: the button of the source shows`)) {
                    button.clicked();
                }
                root.shot(wanted.picture, () => {
                    // The button again: the picture took a moment (VmScenario.qml)
                    const shown = root.sourceButton();
                    const menu = shown ? root.menuOf(shown) : null;
                    menu?.close();
                    root.current++;
                    root.next();
                });
            });
        });
    }

    onBegin: {
        root.windows(0, 0);
        root.judge("Menus des sources : GIMP et Firefox proposent Flathub Beta, Flathub et Mageia ; KMines propose Flathub et Mageia. La fiche de GIMP s'ouvre sur Flathub, pas sur Flathub Beta.");
        // The backends need a moment more: PackageKit loads its catalog, Flatpak those of the two remotes
        root.waitFor(() => false, 12, "a moment for the catalogs", () => root.next());
    }
}
