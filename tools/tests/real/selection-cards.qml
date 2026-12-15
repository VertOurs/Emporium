/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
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
 * After 40 seconds on the Explore page it prints the cards of the selection:
 * the name, the source and the icon each one shows (an icon read from a
 * catalog prints as "QIcon", an icon of the theme as its name;
 * "applications-other" is the generic icon).
 *
 * Expected, and checked by the script (code 1 otherwise), with the firefox
 * RPM installed. With the Flatpak backend and Flathub added: 20 cards, none
 * with the generic icon, and Firefox, Thunderbird, GIMP and Krita shown
 * from Flathub. Without the Flatpak backend: at least 17 cards (a new
 * Mageia 10; 19 with the Nonfree and Tainted repositories on), and the one
 * of firefox has the icon "firefox" (thunderbird, gimp and krita, not
 * installed, keep the generic icon: a known limit). Lines start with
 * "selection-cards:".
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

    Timer {
        interval: 40000
        running: true
        onTriggered: {
            const page = root.appRoot.pageStack.currentItem;
            const cards = root.findItems(page, item => item.toString().startsWith("SoukAppCard") && item.visible);
            console.log("selection-cards:", cards.length, "cards");
            const generic = [];
            const shown = {};
            for (const card of cards) {
                const resource = card.application;
                const icon = typeof resource.icon === "string" ? resource.icon : "QIcon";
                console.log("selection-cards:", resource.name, "| from", resource.displayOrigin, "| icon", icon, "|", resource.isInstalled ? "installed" : "not installed");
                if (icon === "applications-other") {
                    generic.push(resource.name);
                }
                shown[resource.name] = { origin: resource.displayOrigin, icon: icon };
            }
            if (root.withFlatpak()) {
                verdict.check(cards.length === 20, `with Flathub the selection has 20 cards: ${cards.length}`);
                verdict.check(generic.length === 0, `no card has the generic icon: ${generic.join(", ")}`);
                for (const name of ["Firefox", "Thunderbird", "GNU Image Manipulation Program", "Krita"]) {
                    verdict.check(shown[name]?.origin.startsWith("Flathub") ?? false, `the card of ${name} shows the application of Flathub`);
                }
            } else {
                // 13 applications of Mageia's catalog and the 4 packages known by their name
                // (PackageAliases.h); Steam and HandBrake need Nonfree and Tainted, LibreOffice
                // is not one application in Mageia's catalog
                verdict.check(cards.length >= 17, `without Flathub the selection has at least 17 cards: ${cards.length}`);
                verdict.check(shown["firefox"]?.icon === "firefox", `the card of the installed firefox has the icon "firefox": ${shown["firefox"]?.icon}`);
                verdict.check(generic.every(name => ["thunderbird", "gimp", "krita"].includes(name)),
                              `only thunderbird, gimp and krita keep the generic icon: ${generic.join(", ")}`);
            }
            verdict.end();
        }
    }
}
