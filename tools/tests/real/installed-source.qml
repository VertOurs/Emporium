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
 *   emporium --test tools/tests/real/installed-source.qml --backends packagekit-backend,flatpak-backend
 *
 * With kcolorchooser installed as an RPM and Flathub added, it prints what a
 * search for "kcolorchooser" lists (one entry per application, then every
 * source, then the installed ones), then what the page of the application
 * shows. Expected: one entry in the search, from Mageia and installed; the
 * same in the installed ones; the page shows Mageia with a Remove button.
 * The script checks it and ends with "RESULT: PASS" and code 0, or "RESULT:
 * FAIL" and code 1. Lines start with "installed-source:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property string words: "kcolorchooser"
    readonly property string application: "appstream://org.kde.kcolorchooser"

    readonly property Item page: appRoot?.pageStack.currentItem ?? null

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

    // The rows of the model that are KColorChooser
    function list(model: var, what: string): var {
        const rows = [];
        const ours = [];
        for (let row = 0; row < model.rowCount(); row++) {
            const resource = model.data(model.index(row, 0), Discover.ResourcesProxyModel.ApplicationRole);
            const text = `${resource.name} from ${resource.displayOrigin}${resource.isInstalled ? " (installed)" : ""}`;
            rows.push(text);
            if (resource.name === "KColorChooser") {
                ours.push(text);
            }
        }
        console.log("installed-source:", what, rows.length, "->", rows.join("; "));
        return ours;
    }

    Verdict {
        id: verdict
        tag: "installed-source:"
    }

    Discover.ResourcesProxyModel {
        id: merged
        search: root.searching ? root.words : ""
    }
    Discover.ResourcesProxyModel {
        id: everySource
        allBackends: true
        search: root.searching ? root.words : ""
    }
    // What the Installed page asks for
    Discover.ResourcesProxyModel {
        id: installed
        stateFilter: Discover.AbstractResource.Installed
        search: root.searching ? root.words : ""
    }
    property bool searching: false

    // The backends need a moment: PackageKit loads the catalog, then asks which package owns
    // the metainfo files the catalog does not know
    Timer {
        interval: 20000
        running: true
        onTriggered: {
            root.searching = true;
            afterSearch.start();
        }
    }
    Timer {
        id: afterSearch
        interval: 10000
        onTriggered: {
            const entries = root.list(merged, `search "${root.words}", one entry per application:`);
            verdict.check(entries.join("; ") === "KColorChooser from Mageia (installed)",
                          `the search lists KColorChooser once, from Mageia and installed: "${entries.join("; ")}"`);
            const all = root.list(everySource, `search "${root.words}", every source:`);
            verdict.check(all.length === 2 && all.includes("KColorChooser from Mageia (installed)") && all.some(row => row.startsWith("KColorChooser from Flathub")),
                          `the two sources are Mageia (installed) and Flathub: "${all.join("; ")}"`);
            const mine = root.list(installed, `installed applications matching "${root.words}":`);
            verdict.check(mine.join("; ") === "KColorChooser from Mageia (installed)",
                          `the installed applications list it once, from Mageia: "${mine.join("; ")}"`);
            app.openApplication(root.application);
            afterPage.start();
        }
    }
    Timer {
        id: afterPage
        interval: 10000
        onTriggered: {
            const button = root.findItem(root.page, item => item.objectName === "installOrRemoveButton");
            const resource = root.page?.application;
            console.log("installed-source: page of", resource?.name, "shows the source", resource?.displayOrigin,
                        resource?.isInstalled ? "(installed)" : "(not installed)", "- main button:", button?.text ?? "none");
            verdict.check(resource?.displayOrigin === "Mageia" && resource?.isInstalled === true, "the page shows the installed source, Mageia");
            verdict.check(button?.text === i18n("Remove"), `its main button is "${i18n("Remove")}": "${button?.text ?? "none"}"`);
            verdict.end();
        }
    }
}
