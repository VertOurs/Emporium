/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * The part shared by installed-source.qml (KColorChooser) and
 * installed-firefox.qml (Firefox): see these files. An application is
 * installed as an RPM and Flathub has it too. The script prints what a
 * search lists (one entry per application, then every source, then the
 * installed ones), then what the page of the application shows. Expected:
 * one entry in the search, from Mageia and installed; the same in the
 * installed ones; the page shows Mageia with a Remove button and can launch
 * the application. The script checks it and ends with "RESULT: PASS" and
 * code 0, or "RESULT: FAIL" and code 1.
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    // What is typed in the search field
    property string words: "kcolorchooser"
    // The page opened afterwards
    property string application: "appstream://org.kde.kcolorchooser"
    // The name the application has in every list
    property string name: "KColorChooser"
    // Prefix of the lines printed
    property string tag: "installed-source:"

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

    // The rows of the model that are the application
    function list(model: var, what: string): var {
        const rows = [];
        const ours = [];
        for (let row = 0; row < model.rowCount(); row++) {
            const resource = model.data(model.index(row, 0), Discover.ResourcesProxyModel.ApplicationRole);
            const text = `${resource.name} from ${resource.displayOrigin}${resource.isInstalled ? " (installed)" : ""}`;
            rows.push(text);
            if (resource.name === root.name) {
                ours.push(text);
            }
        }
        console.log(root.tag, what, rows.length, "->", rows.join("; "));
        return ours;
    }

    Verdict {
        id: verdict
        tag: root.tag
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

    // Lot 14, point 6: Flathub is not there when the program starts; the script first turns it
    // on, on the Sources page, as a person does (answer: for me only), and the lists are read
    // afterwards, without starting the program again
    property bool addFlathubFirst: false

    // The backends need a moment: PackageKit loads the catalog, then asks which package owns
    // the metainfo files the catalog does not know
    Timer {
        interval: 20000
        running: true
        onTriggered: {
            if (root.addFlathubFirst) {
                root.appRoot.currentTopLevel = root.appRoot.topSourcesComp;
                addFlathub.start();
                return;
            }
            root.searching = true;
            afterSearch.start();
        }
    }
    Timer {
        id: addFlathub
        interval: 1000
        repeat: true
        property int waited: 0
        property bool asked: false
        onTriggered: {
            const sources = root.page;
            if (!asked) {
                if (sources?.flathubBackend === undefined || sources.flathubBackend === null) {
                    if (++waited > 30) {
                        stop();
                        verdict.check(false, "the Sources page has the line of Flathub");
                        verdict.end();
                    }
                    return;
                }
                verdict.check(!sources.flathubOn, "Flathub is off when the program starts");
                console.log(root.tag, "turning Flathub on, for me only");
                // What the dialog "Where to Install Flatpak Applications" does when "For me only" is accepted
                sources.setFlathub(true, true);
                asked = true;
                waited = 0;
                return;
            }
            if ((sources.flathubAdding || !sources.flathubOn) && ++waited < 300) {
                return;
            }
            stop();
            verdict.check(sources.flathubOn, `Flathub is on after ${waited} seconds`);
            console.log(root.tag, "Flathub is on after", waited, "seconds: searching, in the same run of the program");
            root.searching = true;
            afterSearch.start();
        }
    }
    // The answers of the two backends come one after the other, later on a slow machine: the
    // lists are judged once they are as expected and have been for 5 seconds (an entry that
    // shows twice for a moment is a failure), or after 2 minutes as they are
    property int waited: 0
    property int steady: 0
    function expectedNow(): bool {
        const count = (model, wanted) => {
            let found = 0;
            for (let row = 0; row < model.rowCount(); row++) {
                const resource = model.data(model.index(row, 0), Discover.ResourcesProxyModel.ApplicationRole);
                if (resource.name === root.name) {
                    found++;
                }
            }
            return found === wanted;
        };
        return count(merged, 1) && count(everySource, 2) && count(installed, 1);
    }
    Timer {
        id: afterSearch
        interval: 1000
        repeat: true
        onTriggered: {
            root.waited++;
            // Read once the three lists are no longer busy (every source has answered) and
            // have been as expected for 5 seconds, or after 5 minutes as they are. V1 audit,
            // V1-TST-01: a list that is "steady" while a source has not answered yet is not
            // the list to judge.
            const busy = merged.busy || everySource.busy || installed.busy;
            root.steady = !busy && root.expectedNow() ? root.steady + 1 : 0;
            if (root.steady < 5 && (root.waited < 120 || (busy && root.waited < 300))) {
                return;
            }
            stop();
            console.log(root.tag, "lists read after", root.waited, "seconds;", busy ? "a list is still busy" : "every source has answered");
            const entries = root.list(merged, `search "${root.words}", one entry per application:`);
            const fromMageia = `${root.name} from Mageia (installed)`;
            verdict.check(entries.join("; ") === fromMageia,
                          `the search lists ${root.name} once, from Mageia and installed: "${entries.join("; ")}"`);
            const all = root.list(everySource, `search "${root.words}", every source:`);
            verdict.check(all.length === 2 && all.includes(fromMageia) && all.some(row => row.startsWith(`${root.name} from Flathub`)),
                          `the two sources are Mageia (installed) and Flathub: "${all.join("; ")}"`);
            const mine = root.list(installed, `installed applications matching "${root.words}":`);
            verdict.check(mine.join("; ") === fromMageia,
                          `the installed applications list it once, from Mageia: "${mine.join("; ")}"`);
            app.openApplication(root.application);
            afterPage.start();
        }
    }
    Timer {
        id: afterPage
        interval: 1000
        repeat: true
        property int waited: 0
        onTriggered: {
            const button = root.findItem(root.page, item => item.objectName === "installOrRemoveButton");
            const resource = root.page?.application;
            if ((!button || !button.visible || !resource) && ++waited < 60) {
                return;
            }
            stop();
            console.log(root.tag, "page of", resource?.name, "shows the source", resource?.displayOrigin,
                        resource?.isInstalled ? "(installed)" : "(not installed)", "- main button:", button?.text ?? "none",
                        "- can be launched:", resource?.canExecute ?? false);
            verdict.check(resource?.displayOrigin === "Mageia" && resource?.isInstalled === true, "the page shows the installed source, Mageia");
            verdict.check(button?.text === i18n("Remove"), `its main button is "${i18n("Remove")}": "${button?.text ?? "none"}"`);
            verdict.check(resource?.name === root.name, `the page has the name of the application, "${root.name}": "${resource?.name ?? ""}"`);
            verdict.check(resource?.canExecute === true, "the page can launch the application");
            verdict.end();
        }
    }
}
