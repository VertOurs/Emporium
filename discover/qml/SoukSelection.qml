/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * The applications of a selection (a list of appstream: URLs, see
 * discover/data/selection-mageia.txt), as a grid of cards that takes the
 * whole width.
 *
 * Each application is looked up in every source by a ResourcesProxyModel of
 * its own, the way the application page looks up the other sources of an
 * application: an application that several sources have gives one card, from
 * the preferred source, and one that no source has gives none.
 *
 * Lot 16 (V1 audit, V1-UI-02; the owner's decision): an entry only makes a
 * card once a source describes it as an application, with its name and its
 * icon. A package of the distribution that no catalogue describes (Firefox,
 * Thunderbird, GIMP, Krita on a Mageia 10 without Flathub) made a card with
 * its package name in lower case, a grey icon and an English summary; it now
 * makes none, and the card comes as soon as a source has the application
 * (Flathub added).
 */
Grid {
    id: root

    // appstream: URLs, in the order to show
    property list<string> selection
    property int maximumColumns: 4
    // Number of applications shown so far
    property int found: 0
    // Number of entries whose sources have not all answered yet (lot 16: the page says
    // "loading" while nothing is found and some still search)
    property int searching: 0

    readonly property real minimumCellWidth: Kirigami.Units.gridUnit * 16
    readonly property int fittingColumns: Math.max(1, Math.min(maximumColumns, Math.floor((width + spacing) / (minimumCellWidth + spacing))))
    readonly property real cellWidth: Math.floor((width - (fittingColumns - 1) * spacing) / fittingColumns)

    columns: fittingColumns
    spacing: Kirigami.Units.largeSpacing

    Repeater {
        model: root.selection

        // One entry of the selection: no card, or one. A Repeater has no
        // size, so the grid does not give it a cell of its own.
        delegate: Repeater {
            id: entry

            required property string modelData

            model: Discover.ResourcesProxyModel {
                id: lookup

                resourcesUrl: entry.modelData
            }

            // Whether its sources still search
            readonly property bool busy: lookup.busy
            property bool countedBusy: false
            function countBusy(): void {
                if (busy !== countedBusy) {
                    countedBusy = busy;
                    root.searching += busy ? 1 : -1;
                }
            }
            onBusyChanged: countBusy()
            Component.onCompleted: countBusy()

            // The row that makes the card, -1 when none does. Only one: the same application
            // from another remote would be a second card. Lot 12: an application that the
            // distribution packages without AppStream metadata (Firefox, Thunderbird, GIMP,
            // Krita on Mageia 10, see PackageAliases.h) comes as two rows when Flathub has it
            // too: the bare package (its package name, no icon of its own) and the application.
            // The card showed the first row, the package (owner, 2026-12-12: no icon). It shows
            // the application; since lot 16 the package alone makes no card.
            property int shownIndex: -1
            // The entry is going away (the list of the selection changed, the window closes): it
            // took itself out of the counts of the grid and counts nothing more. pickShown runs
            // a moment after the rows change (Qt.callLater), which can be after that; when the
            // program ends, the scope of the entry may then no longer have the grid.
            property bool leaving: false

            function pickShown(): void {
                if (leaving || !root) {
                    return;
                }
                let picked = -1;
                for (let row = 0; row < count; row++) {
                    const card = itemAt(row);
                    if (card && card.application && card.application.type === Discover.AbstractResource.Application) {
                        picked = row;
                        break;
                    }
                }
                if ((picked >= 0) !== (shownIndex >= 0)) {
                    root.found += picked >= 0 ? 1 : -1;
                }
                shownIndex = picked;
            }

            Component.onDestruction: {
                leaving = true;
                if (shownIndex >= 0) {
                    root.found--;
                }
                if (countedBusy) {
                    root.searching--;
                }
            }

            delegate: SoukAppCard {
                visible: index === entry.shownIndex
                width: visible ? root.cellWidth : 0
                height: visible ? implicitHeight : 0
            }

            onItemAdded: Qt.callLater(entry.pickShown)
            onItemRemoved: Qt.callLater(entry.pickShown)
        }
    }
}
