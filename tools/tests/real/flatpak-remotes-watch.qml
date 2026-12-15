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
 * For 100 seconds it prints, every time it changes, what Emporium knows of
 * the Flatpak remotes: the rows of the sources (name=2 when on, =0 when off),
 * whether the "Add Flathub" action shows, and how many applications a new
 * query finds in the remote "flathub". Meanwhile, change the remotes from a
 * terminal (flatpak remote-add, remote-delete, remote-modify --disable) and
 * read what follows. After 50 seconds the script asks for a refresh, as F5
 * does. Lines start with "remotes-watch:".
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

    function flatpakBackend(): var {
        for (const backend of Discover.SourcesModel.sources) {
            if (backend.resourcesBackend?.name === "flatpak-backend") {
                return backend;
            }
        }
        return null;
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
        const action = (flatpakBackend()?.actions ?? []).find(candidate => candidate.objectName === "flathub");
        // The count of a query that has answered; the last one while a new query loads
        if (query && query.count.valid) {
            applications = query.count.number;
        }
        return `rows: [${rows.join(" ")}], "Add Flathub" ${action?.visible ? "shows" : "hidden"}, applications of flathub: ${applications}`;
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.ticks++;
            // A query made now: the one of a page that is opened now
            if (root.ticks % 4 === 1) {
                if (root.query) {
                    root.query.destroy();
                }
                root.query = Qt.createQmlObject('import org.kde.discover as Discover; Discover.ResourcesProxyModel { allBackends: true; originFilter: "flathub" }', root);
            }
            const line = root.describe();
            if (line !== root.lastLine) {
                root.lastLine = line;
                console.log("remotes-watch:", ((Date.now() - root.startedAt) / 1000).toFixed(0), "s", line);
            }
            if (root.ticks === 50) {
                console.log("remotes-watch: asking for a refresh (F5)");
                Discover.ResourcesModel.updateAction.trigger();
            }
            if (root.ticks >= 100) {
                Qt.quit();
            }
        }
    }
}
