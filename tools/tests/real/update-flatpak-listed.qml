/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real backends, never run by tools/check.sh. It
 * changes nothing: the update is listed, not installed.
 *
 *   emporium --test tools/tests/real/update-flatpak-listed.qml --backends packagekit-backend,flatpak-backend
 *
 * Lot 14, point 7: an update of a Flatpak application shows on the Updates
 * page, with the badge "Flatpak". To be run with KColorChooser installed
 * from Flathub at an older commit (tools/check-real.sh, scenario
 * flatpak-update-listed: "flatpak update --commit=" with the commit before
 * the last one). The script opens the Updates page and looks for the row of
 * KColorChooser. Expected, and checked by the script (code 1 otherwise): the
 * page lists it, from the Flatpak backend; its row has the badge "Flatpak"
 * and shows its versions. Lines start with "update-flatpak:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property string identifier: "org.kde.kcolorchooser"
    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    property int at: -1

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

    // The row of the list that is the application, or -1. The identifier is compared as the
    // lists compare it: without regard to the letter case or to a ".desktop" suffix.
    function rowOfApplication(): int {
        const view = root.page.updatesView;
        for (let row = 0; row < view.count; row++) {
            const resource = view.model.data(view.model.index(row, 0), Discover.UpdateModel.ResourceRole);
            if (resource && resource.appstreamId.toLowerCase().replace(/\.desktop$/, "") === root.identifier) {
                return row;
            }
        }
        return -1;
    }

    // What the Flatpak backend has in the list, for the log
    function flatpakRows(): string {
        const view = root.page.updatesView;
        const rows = [];
        for (let row = 0; row < view.count; row++) {
            const resource = view.model.data(view.model.index(row, 0), Discover.UpdateModel.ResourceRole);
            if (resource && resource.backend.name === "flatpak-backend") {
                rows.push(`${resource.name} <${resource.appstreamId}>`);
            }
        }
        return rows.join("; ");
    }

    Verdict {
        id: verdict
        tag: "update-flatpak:"
    }

    // The page is opened once the number of updates is known
    Timer {
        interval: 500
        running: true
        repeat: true
        property int waited: 0
        onTriggered: {
            if (Discover.ResourcesModel.updatesCount === 0 && ++waited < 240) {
                return;
            }
            stop();
            console.log("update-flatpak:", Discover.ResourcesModel.updatesCount, "update(s) known after", waited / 2, "s: opening the Updates page");
            app.openMode("Update");
            look.start();
        }
    }

    Timer {
        id: look
        interval: 1000
        repeat: true
        property int waited: 0
        onTriggered: {
            const view = root.page?.updatesView ?? null;
            if (root.at < 0) {
                root.at = view ? root.rowOfApplication() : -1;
                if (root.at < 0) {
                    if (++waited >= 90) {
                        stop();
                        verdict.check(false, `the Updates page lists the update of ${root.identifier} within 90 seconds (state "${root.page?.state}", ${view?.count ?? 0} row(s), from Flatpak: "${view ? root.flatpakRows() : ""}")`);
                        verdict.end();
                    }
                    return;
                }
                // Have its row drawn: a list only makes the rows that are on screen
                view.positionViewAtIndex(root.at, ListView.Center);
                return;
            }
            stop();
            const resource = view.model.data(view.model.index(root.at, 0), Discover.UpdateModel.ResourceRole);
            console.log("update-flatpak: row", root.at, "of", view.count, "-", resource.name, "from", resource.displayOrigin, "- backend", resource.backend.name,
                        "- versions:", resource.installedVersion, "->", resource.availableVersion);
            verdict.check(root.page.state === "has-updates", `the Updates page has updates: state "${root.page.state}"`);
            verdict.check(resource.backend.name === "flatpak-backend", `the update of ${resource.name} comes from the Flatpak backend: ${resource.backend.name}`);
            const row = view.itemAtIndex(root.at);
            if (!verdict.check(row !== null && row.objectName === "updateRow", "its row is drawn")) {
                verdict.end();
                return;
            }
            const badge = root.findItem(row, item => item.objectName === "updateBadge" && item.visible);
            verdict.check(badge !== null && badge.text === "Flatpak", `its row has the badge "Flatpak": "${badge?.text ?? "no badge"}"`);
            const versions = root.findItem(row, item => (item.objectName === "updateVersions" || item.objectName === "updateVersionsBelow") && item.visible);
            verdict.check(versions !== null && versions.text.length > 0, `and shows its versions: "${versions?.text.replace(/\u009C.*/, "") ?? "nothing"}"`);
            verdict.end();
        }
    }
}
