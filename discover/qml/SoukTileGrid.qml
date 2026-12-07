/*
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * Category tiles in a grid that takes the whole width. All the tiles have the
 * same width and the rows are balanced: twelve tiles on a wide window make
 * three rows of four, not two rows of five and two orphans.
 *
 * A Grid positioner and not a GridLayout: binding the width of the children
 * of a GridLayout to its width is unreliable.
 */
Grid {
    id: root

    // A list of categories as CategoryModel hands them out
    property alias model: repeater.model

    readonly property real minimumCellWidth: Kirigami.Units.gridUnit * 11
    // Two or three tiles on a wide window must not become banners
    readonly property real maximumCellWidth: Kirigami.Units.gridUnit * 18
    readonly property real cellWidth: Math.min(maximumCellWidth, Math.floor((width - (columns - 1) * spacing) / columns))

    // Hidden categories take no room in the grid
    readonly property int tileCount: {
        let count = 0;
        for (const ptr of model ?? []) {
            if (Discover.CategoryModel.get(ptr)?.visible) {
                count++;
            }
        }
        return count;
    }
    // How many tiles fit in the width, then the fewest columns that keep that number of rows
    readonly property int fittingColumns: Math.max(1, Math.floor((width + spacing) / (minimumCellWidth + spacing)))
    readonly property int rowCount: Math.max(1, Math.ceil(tileCount / fittingColumns))

    columns: Math.max(1, Math.ceil(tileCount / rowCount))
    spacing: Kirigami.Units.largeSpacing

    Repeater {
        id: repeater

        delegate: SoukCategoryTile {
            required property var modelData
            required property int index

            categoryPtr: modelData
            tintIndex: index
            width: root.cellWidth
        }
    }
}
