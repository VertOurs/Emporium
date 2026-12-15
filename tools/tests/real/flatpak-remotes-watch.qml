/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real Flatpak backend, never run by tools/check.sh.
 *
 *   emporium --test tools/tests/real/flatpak-remotes-watch.qml --backends flatpak-backend
 *
 * Start it with Flathub added for the whole computer ("flatpak remote-add
 * flathub https://dl.flathub.org/repo/flathub.flatpakrepo"). It prints, every
 * time it changes, what Emporium knows of the Flatpak remotes: the rows of
 * the sources (name=2 when on, =0 when off), whether the "Add Flathub"
 * action shows, and how many applications a new search for "kcolorchooser"
 * finds in the remote "flathub". Then it asks, one at a time, for a command to be typed in
 * another terminal, in a line "remotes-watch: NOW: <command>", and waits at
 * most 3 minutes for Emporium to follow, without a restart:
 *
 *   flatpak remote-delete --force flathub      the row goes, "Add Flathub" shows, 0 applications
 *   flatpak remote-add flathub <address>       the row is back, on, with applications
 *   flatpak remote-modify --disable flathub    the row is off, 0 applications
 *   flatpak remote-modify --enable flathub     the row is on, with applications
 *
 * tools/check-real.sh types them. The script checks each step and ends with
 * "RESULT: PASS" and code 0, or "RESULT: FAIL" and code 1. Lines start with
 * "remotes-watch:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    property double startedAt: Date.now()
    property string lastLine: ""
    property var query: null
    property int ticks: 0
    property int applications: -1
    property int step: 0
    property int waited: 0
    property int queryAge: 0

    readonly property string address: "https://dl.flathub.org/repo/flathub.flatpakrepo"
    // An application of Flathub: what the searches look for
    readonly property string words: "kcolorchooser"
    // What to wait for, then what to ask for. "row": 2 (on), 0 (off) or -1 (no row)
    readonly property var steps: [
        { what: "at the start Flathub is on and a search finds its applications", row: 2, applications: true, add: false,
          then: "flatpak remote-delete --force flathub" },
        { what: "the remote removed from a terminal: no row, \"Add Flathub\" shows, the search finds nothing", row: -1, applications: false, add: true,
          then: "flatpak remote-add flathub " + address },
        { what: "the remote added from a terminal: the row is back and a search finds its applications, without a restart", row: 2, applications: true, add: false,
          then: "flatpak remote-modify --disable flathub" },
        { what: "the remote turned off from a terminal: the row is off, the search finds nothing", row: 0, applications: false, add: false,
          then: "flatpak remote-modify --enable flathub" },
        { what: "the remote turned on from a terminal: the row is on and a search finds its applications", row: 2, applications: true, add: false,
          then: "" },
    ]

    function flatpakBackend(): var {
        for (const backend of Discover.SourcesModel.sources) {
            if (backend.resourcesBackend?.name === "flatpak-backend") {
                return backend;
            }
        }
        return null;
    }

    // -1: no row named flathub
    function flathubRow(): int {
        const model = Discover.SourcesModel;
        for (let row = 0; row < model.rowCount(); row++) {
            const index = model.index(row, 0);
            if (model.data(index, Discover.AbstractSourcesBackend.IdRole) === "flathub") {
                return model.data(index, Qt.CheckStateRole);
            }
        }
        return -1;
    }

    function addFlathubShows(): bool {
        const action = (flatpakBackend()?.actions ?? []).find(candidate => candidate.objectName === "flathub");
        return action?.visible ?? false;
    }

    function describe(): string {
        const model = Discover.SourcesModel;
        const rows = [];
        for (let row = 0; row < model.rowCount(); row++) {
            const index = model.index(row, 0);
            const id = model.data(index, Discover.AbstractSourcesBackend.IdRole);
            if (id) {
                rows.push(id + "=" + model.data(index, Qt.CheckStateRole));
            }
        }
        // The count of a query that has answered; the last one while a new query loads
        if (query && query.count.valid) {
            applications = query.count.number;
        }
        return `rows: [${rows.join(" ")}], "Add Flathub" ${addFlathubShows() ? "shows" : "hidden"}, applications of flathub found by a search for "${words}": ${applications}`;
    }

    Verdict {
        id: verdict
        tag: "remotes-watch:"
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.ticks++;
            // A search made now, the one of a page that is opened now: a new one every 4
            // seconds, and only once the last one has answered. (A query that lists every
            // application of Flathub, as this script first did, is heavy: under the address
            // sanitizer one took from 20 to more than 180 seconds.)
            root.queryAge++;
            if (!root.query || (root.queryAge >= 4 && root.query.count.valid)) {
                if (root.query) {
                    root.query.destroy();
                }
                root.query = Qt.createQmlObject(`import org.kde.discover as Discover; Discover.ResourcesProxyModel { allBackends: true; originFilter: "flathub"; search: "${root.words}" }`, root);
                root.queryAge = 0;
            }
            const line = root.describe();
            if (line !== root.lastLine) {
                root.lastLine = line;
                console.log("remotes-watch:", ((Date.now() - root.startedAt) / 1000).toFixed(0), "s", line);
            }
            const wanted = root.steps[root.step];
            const reached = root.flathubRow() === wanted.row && root.addFlathubShows() === wanted.add
                && (wanted.applications ? root.applications > 0 : root.applications === 0);
            root.waited++;
            if (!reached && root.waited < 180) {
                return;
            }
            verdict.check(reached, `${wanted.what} (${line})`);
            if (!reached || wanted.then.length === 0) {
                stop();
                verdict.end();
                return;
            }
            root.step++;
            root.waited = 0;
            console.log("remotes-watch: NOW:", wanted.then);
        }
    }
}
