/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real backends, never run by tools/check.sh. It
 * changes nothing on the system.
 *
 *   emporium --test tools/tests/real/selection-cards.qml --backends packagekit-backend,flatpak-backend
 *   emporium --test tools/tests/real/selection-cards.qml --backends packagekit-backend
 *
 * After 40 seconds on the Explore page (more, up to 3 minutes, while the page is
 * not yet as expected) it prints the cards of the selection:
 * the name, the source and the icon each one shows (an icon read from a
 * catalog prints as "QIcon", an icon of the theme as its name;
 * "applications-other" is the generic icon).
 *
 * Expected, and checked by the script (code 1 otherwise), with the firefox
 * RPM installed. With the Flatpak backend and Flathub added: 20 cards, none
 * with the generic icon, and Firefox, Thunderbird, GIMP and Krita shown
 * with the name of their application ("Firefox" from Mageia, where it is
 * installed, the three others from Flathub). Without the Flatpak backend
 * (lot 16, V1 audit, V1-UI-02): at least 13 cards (a new Mageia 10; more
 * with the Nonfree and Tainted repositories on), every one an application
 * a catalogue describes, none with the generic icon; Firefox, Thunderbird,
 * GIMP and Krita, which Mageia packages without a description, make no
 * card (they showed as "firefox", "thunderbird", "gimp", "krita", a package
 * name in lower case, three of them with the generic icon). Lines start
 * with "selection-cards:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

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

    function withFlatpak(): bool {
        for (const backend of Discover.SourcesModel.sources) {
            if (backend.resourcesBackend?.name === "flatpak-backend") {
                return true;
            }
        }
        return false;
    }

    Verdict {
        id: verdict
        tag: "selection-cards:"
    }

    // What the page shows now: the cards, and whether they are what is expected
    function look(): var {
        const page = root.appRoot.pageStack.currentItem;
        const cards = root.findItems(page, item => item.toString().startsWith("SoukAppCard") && item.visible);
        const generic = [];
        const packages = [];
        const shown = {};
        const lines = [];
        for (const card of cards) {
            const resource = card.application;
            const icon = typeof resource.icon === "string" ? resource.icon : "QIcon";
            const application = resource.type === Discover.AbstractResource.Application;
            lines.push(`${resource.name} | from ${resource.displayOrigin} | icon ${icon} | ${resource.isInstalled ? "installed" : "not installed"} | ${application ? "an application" : "a package"}`);
            if (icon === "applications-other") {
                generic.push(resource.name);
            }
            if (!application) {
                packages.push(resource.name);
            }
            shown[resource.name] = { origin: resource.displayOrigin, icon: icon };
        }
        const checks = [];
        if (root.withFlatpak()) {
            checks.push([cards.length === 20, `with Flathub the selection has 20 cards: ${cards.length}`]);
            checks.push([generic.length === 0, `no card has the generic icon: ${generic.join(", ")}`]);
            checks.push([packages.length === 0, `every card is an application a catalogue describes: ${packages.join(", ")}`]);
            // Firefox is installed as an RPM: since lot 13 it is one application with two
            // sources, and the installed one is shown (PackageAliases.h)
            checks.push([shown["Firefox"]?.origin === "Mageia", `the card of Firefox, installed as an RPM, shows the application of Mageia: ${shown["Firefox"]?.origin}`]);
            for (const name of ["Thunderbird", "GNU Image Manipulation Program", "Krita"]) {
                checks.push([shown[name]?.origin.startsWith("Flathub") ?? false, `the card of ${name} shows the application of Flathub`]);
            }
        } else {
            // 13 applications of Mageia's catalog; Steam and HandBrake need Nonfree and
            // Tainted, LibreOffice is not one application in Mageia's catalog. The 4 packages
            // known by their name only (PackageAliases.h) make no card since lot 16.
            checks.push([cards.length >= 13, `without Flathub the selection has at least 13 cards: ${cards.length}`]);
            checks.push([packages.length === 0, `every card is an application a catalogue describes, none a bare package: ${packages.join(", ")}`]);
            const bare = ["firefox", "thunderbird", "gimp", "krita"].filter(name => Object.keys(shown).some(card => card.toLowerCase() === name));
            checks.push([bare.length === 0, `no card for firefox, thunderbird, gimp or krita, which no catalogue of Mageia describes: ${bare.join(", ")}`]);
            checks.push([generic.length === 0, `no card has the generic icon: ${generic.join(", ")}`]);
        }
        return { lines: lines, checks: checks, good: checks.every(check => check[0]) };
    }

    // The cards fill in as the backends answer, later on a slow machine: the page is judged
    // after 40 seconds if it is as expected by then, or after 3 minutes as it is
    property int waited: 0
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.waited++;
            if (root.waited < 40) {
                return;
            }
            const seen = root.look();
            if (!seen.good && root.waited < 180) {
                return;
            }
            stop();
            console.log("selection-cards:", seen.lines.length, "cards after", root.waited, "seconds");
            for (const line of seen.lines) {
                console.log("selection-cards:", line);
            }
            for (const check of seen.checks) {
                verdict.check(check[0], check[1]);
            }
            verdict.end();
        }
    }
}
