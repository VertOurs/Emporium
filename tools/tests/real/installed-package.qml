/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

/*
 * For tools/check-rpm.sh, never run by tools/check.sh nor by
 * tools/check-real.sh: the program installed by the RPM package, in
 * /usr/lib64/emporium, next to the Discover of Mageia, started with no
 * variable of an install prefix. It changes nothing on the system.
 *
 *   emporium --test tools/tests/real/installed-package.qml --backends packagekit-backend
 *
 * Without its plugins the program has no backend and Explore stays empty;
 * without its data files Explore has no category and no selection; without
 * its catalogues the texts are in English. The script waits until Explore
 * has category tiles and cards of the selection (3 minutes at most), then
 * checks:
 *
 * - Explore shows category tiles and at least 10 cards, each one an
 *   application of Mageia (the only backend is PackageKit: RPM packages);
 * - one text of each of the three translation domains of the program, as
 *   the program itself translates it: tools/check-rpm.sh expects the French
 *   ones, "Explorer", "Installé(s)" and "Jeux".
 *
 * It then prints "installed-package: READY", and starts Discover as the
 * "Launch" button of its page does (the package "discover" is installed and
 * has a page as any application): what an application started from
 * Emporium inherits is what tools/check-rpm.sh reads in the /proc of that
 * Discover. It prints "installed-package: LAUNCHED" and stays 45 seconds:
 * tools/check-rpm.sh reads the /proc/<pid>/maps and environ of both
 * programs meanwhile. It ends with "RESULT: PASS" and code 0, or "RESULT:
 * FAIL" and code 1. Lines start with "installed-package:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property Item page: appRoot?.pageStack.currentItem ?? null

    function typeName(item: var): string {
        return item ? item.toString().replace(/_QML.*|\(.*/, "") : "";
    }

    function findItems(item: Item, accept: var, found = []): var {
        if (item) {
            if (accept(item)) {
                found.push(item);
            }
            for (const child of item.children) {
                findItems(child, accept, found);
            }
        }
        return found;
    }

    Verdict {
        id: verdict
        tag: "installed-package:"
    }

    property int waited: 0
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.waited++;
            const tiles = root.findItems(root.page, item => root.typeName(item) === "SoukCategoryTile" && item.visible);
            const cards = root.findItems(root.page, item => root.typeName(item) === "SoukAppCard" && item.visible);
            // The cards fill in as PackageKit answers: judged once there are 10, or after 3 minutes as it is
            if ((tiles.length === 0 || cards.length < 10) && root.waited < 180) {
                return;
            }
            stop();
            const origins = {};
            for (const card of cards) {
                const origin = card.application?.displayOrigin ?? "?";
                origins[origin] = (origins[origin] ?? 0) + 1;
            }
            const said = Object.keys(origins).map(origin => `${origins[origin]} from ${origin}`).join(", ");
            console.log(`installed-package: Explore after ${root.waited} s: ${tiles.length} category tiles, ${cards.length} cards (${said})`);
            verdict.check(root.typeName(root.page) === "SoukBrowsingPage", "the page is Explore: " + root.typeName(root.page));
            verdict.check(tiles.length > 0, `Explore shows category tiles (the categories file of the package): ${tiles.length}`);
            verdict.check(cards.length >= 10, `Explore shows at least 10 cards of the selection (selection.txt of the package): ${cards.length}`);
            verdict.check(cards.length > 0 && origins["Mageia"] === cards.length, `every card is an RPM application of Mageia: ${said}`);

            // One text per domain, as the program translates it
            console.log("installed-package: emporium:", i18ndc("emporium", "@title:window the top-level page to discover applications", "Explore"));
            console.log("installed-package: plasma-discover:", i18nd("plasma-discover", "Installed"));
            console.log("installed-package: libdiscover:", i18ndc("libdiscover", "Category", "Games"));
            verdict.check(root.page.title === i18ndc("emporium", "@title:window the top-level page to discover applications", "Explore"),
                          `the title of the page is the translated one: "${root.page.title}"`);

            console.log("installed-package: READY");
            app.openApplication("appstream://org.kde.discover");
            launch.start();
        }
    }

    // The page of Discover, then what its "Launch" button does
    property int launchWaited: 0
    Timer {
        id: launch

        interval: 1000
        repeat: true
        onTriggered: {
            root.launchWaited++;
            const resource = root.typeName(root.page) === "SoukApplicationPage" ? root.page.application : null;
            const ready = resource !== null && resource.isInstalled && resource.canExecute;
            if (!ready && root.launchWaited < 90) {
                return;
            }
            stop();
            console.log(`installed-package: page of "${resource?.name ?? ""}" (${resource?.packageName ?? ""}) after ${root.launchWaited} s, installed: ${resource?.isInstalled ?? false}, can be launched: ${resource?.canExecute ?? false}`);
            if (verdict.check(ready, "the page of the installed Discover opens and offers to launch it")) {
                resource.invokeApplication();
                console.log("installed-package: LAUNCHED");
            }
            hold.start();
        }
    }

    Timer {
        id: hold

        interval: 45000
        onTriggered: verdict.end()
    }
}
