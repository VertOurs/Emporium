/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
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
 */
Grid {
    id: root

    // appstream: URLs, in the order to show
    property list<string> selection
    property int maximumColumns: 4
    // Number of applications found so far
    property int found: 0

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
                resourcesUrl: entry.modelData
            }

            delegate: SoukAppCard {
                // Only the first result: the same application from another remote would be a second card
                visible: index === 0
                width: visible ? root.cellWidth : 0
                height: visible ? implicitHeight : 0
            }

            onItemAdded: (index, item) => { if (index === 0) { root.found++; } }
            onItemRemoved: (index, item) => { if (index === 0) { root.found--; } }
        }
    }
}
