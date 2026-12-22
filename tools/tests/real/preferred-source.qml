/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real backends, never run by tools/check.sh.
 *
 *   LANG=fr_FR.UTF-8 emporium --test tools/tests/real/preferred-source.qml --backends packagekit-backend,flatpak-backend
 *
 * Lot 14, point 3 (owner's acceptance test of 2026-12-16): "Flatpak first"
 * was not the same for every application. In a search, Solarus Launcher,
 * Aisleriot Solitaire and 0 A.D. said "Mageia 10" although Flathub has them
 * too. The real identifiers, read in the two catalogs on 2026-12-16:
 *   - Aisleriot: "sol.desktop" for Mageia; "org.gnome.Aisleriot" for
 *     Flathub, which names "sol.desktop" in <provides><id>;
 *   - Solarus Launcher: "org.solarus-games.solarus-launcher" for Mageia;
 *     "org.solarus_games.solarus.Launcher" for Flathub, which names the
 *     other one in <provides><id>;
 *   - 0 A.D.: "com.play0ad.zeroad" for both. A search for the French word
 *     "jeu" only finds the entry of Mageia: its summary is translated, the
 *     one of Flathub is not.
 *
 * Starting with Flathub added, none of the three installed, Flatpak the
 * preferred source (the default), in French. The script searches three
 * words and reads what a list shows (one entry per application) and what
 * every source has. Expected, and checked by the script (code 1 otherwise):
 * each of the three is listed once, from Flathub, while both sources have
 * it; Auralquiz, which only Mageia has, is listed from Mageia. A last search,
 * for "de", makes a list of several hundred applications of Mageia: the
 * list asks Flathub about 256 of them at most (PreferredSourceLookup.h).
 * Lines start with "preferred-source:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    // word typed, then the applications looked at: identifier of Flathub, of Mageia
    readonly property var searches: [
        { word: "aisleriot", flathub: "org.gnome.Aisleriot", mageia: "sol.desktop" },
        { word: "solarus", flathub: "org.solarus_games.solarus.Launcher", mageia: "org.solarus-games.solarus-launcher" },
        // "every": what is typed to see every source of the application (its name: the word "jeu"
        // only finds the entry of Mageia)
        { word: "jeu", every: "0 a.d", flathub: "com.play0ad.zeroad", mageia: "com.play0ad.zeroad" },
        // A word of nearly every French summary: several hundred applications only Mageia
        // answers for. The list asks Flathub about 256 of them and says so in the log, which
        // tools/check-real.sh reads; here only the size of the list is checked.
        { word: "de", many: 256 },
    ]
    readonly property string onlyMageia: "org.nongnu.auralquiz"

    property int at: -1
    property string word: ""
    property int waited: 0
    property int steady: 0
    property int lastSize: -1

    function countFromMageia(model: var): int {
        let found = 0;
        for (let row = 0; row < model.rowCount(); row++) {
            const resource = model.data(model.index(row, 0), Discover.ResourcesProxyModel.ApplicationRole);
            if (resource.backend.name === "packagekit-backend") {
                found++;
            }
        }
        return found;
    }

    // The rows of a model whose identifier is one of these, as "identifier from origin"
    function rows(model: var, identifiers: var): var {
        const found = [];
        const wanted = identifiers.map(identifier => identifier.toLowerCase());
        for (let row = 0; row < model.rowCount(); row++) {
            const resource = model.data(model.index(row, 0), Discover.ResourcesProxyModel.ApplicationRole);
            if (wanted.includes(resource.appstreamId.toLowerCase())) {
                found.push(`${resource.appstreamId} from ${resource.displayOrigin}`);
            }
        }
        return found.sort();
    }

    Verdict {
        id: verdict
        tag: "preferred-source:"
    }

    Discover.ResourcesProxyModel {
        id: merged
        search: root.word
    }
    Discover.ResourcesProxyModel {
        id: everySource
        allBackends: true
        search: root.at >= 0 && root.at < root.searches.length ? (root.searches[root.at].every ?? root.word) : ""
    }

    function next(): void {
        root.at++;
        root.waited = 0;
        root.steady = 0;
        if (root.at >= root.searches.length) {
            verdict.end();
            return;
        }
        root.word = root.searches[root.at].word;
        console.log("preferred-source: searching", JSON.stringify(root.word));
        judge.start();
    }

    // The backends need a moment: PackageKit loads the catalog
    Timer {
        interval: 20000
        running: true
        onTriggered: root.next()
    }

    // The answers of the two backends come one after the other, and the entry of the preferred
    // source may come a moment after the list: a search is judged once what it shows has been
    // as expected for 3 seconds, or after 40 seconds as it is
    Timer {
        id: judge
        interval: 1000
        repeat: true
        onTriggered: {
            const search = root.searches[root.at];
            if (search.many !== undefined) {
                // Judged once both sources have answered (the list is no longer busy) and the
                // list has stopped growing for 5 seconds; 5 minutes at most. V1 audit, V1-TST-01:
                // "stopped growing for 5 seconds" alone read the list of Flathub before
                // PackageKit had answered, on a slow run (the build with the sanitizers in the
                // CI): 2305 entries, 0 from Mageia, so the program had nothing to ask about and
                // the line tools/check-real.sh looks for was never written. The check below
                // passed all the same: it counted the entries, not those of Mageia.
                const size = merged.rowCount();
                root.waited++;
                root.steady = !merged.busy && size > 0 && size === root.lastSize ? root.steady + 1 : 0;
                root.lastSize = size;
                if (root.steady < 5 && root.waited < 300) {
                    return;
                }
                stop();
                const fromMageia = root.countFromMageia(merged);
                console.log("preferred-source:", JSON.stringify(search.word), "read after", root.waited, "seconds -", size, "entries,", fromMageia, "from Mageia,",
                            merged.busy ? "the list still busy" : "both sources have answered");
                verdict.check(!merged.busy, `"${search.word}": both sources answered within 5 minutes`);
                verdict.check(size > search.many, `"${search.word}": the list has more than ${search.many} entries: ${size}`);
                verdict.check(fromMageia > search.many, `"${search.word}": more than ${search.many} of them come from Mageia, enough for the program to ask Flathub about ${search.many} only: ${fromMageia}`);
                root.next();
                return;
            }
            const shown = root.rows(merged, [search.flathub, search.mageia]);
            const all = root.rows(everySource, [search.flathub, search.mageia]);
            const expected = shown.length === 1 && shown[0].startsWith(search.flathub + " from Flathub") && all.length === 2;
            root.waited++;
            root.steady = expected ? root.steady + 1 : 0;
            // Not judged "as it is" while a source has not answered yet (5 minutes at most)
            if (root.steady < 3 && (root.waited < 40 || ((merged.busy || everySource.busy) && root.waited < 300))) {
                return;
            }
            stop();
            console.log("preferred-source:", JSON.stringify(search.word), "read after", root.waited, "seconds -", merged.rowCount(), "entries,", everySource.rowCount(), "with every source");
            verdict.check(all.length === 2 && all.some(row => row.includes(" from Flathub")) && all.some(row => row.includes(" from Mageia")),
                          `"${search.word}": Mageia and Flathub both have the application: "${all.join("; ")}"`);
            verdict.check(shown.length === 1 && shown[0].startsWith(search.flathub + " from Flathub"),
                          `"${search.word}": the list shows it once, from Flathub, the preferred source: "${shown.join("; ")}"`);
            if (search.word === "jeu") {
                const control = root.rows(merged, [root.onlyMageia]);
                verdict.check(control.length === 1 && control[0].includes(" from Mageia"),
                              `"${search.word}": Auralquiz, which only Mageia has, is listed from Mageia: "${control.join("; ")}"`);
            }
            root.next();
        }
    }
}
