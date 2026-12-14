/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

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
 * "applications-other" is the generic icon). Lines start with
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

    Timer {
        interval: 40000
        running: true
        onTriggered: {
            const page = root.appRoot.pageStack.currentItem;
            const cards = root.findItems(page, item => item.toString().startsWith("SoukAppCard") && item.visible);
            console.log("selection-cards:", cards.length, "cards");
            for (const card of cards) {
                const resource = card.application;
                const icon = typeof resource.icon === "string" ? resource.icon : "QIcon";
                console.log("selection-cards:", resource.name, "| from", resource.displayOrigin, "| icon", icon, "|", resource.isInstalled ? "installed" : "not installed");
            }
            Qt.quit();
        }
    }
}
