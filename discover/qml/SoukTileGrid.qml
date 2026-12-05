/*
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami

/*
 * A grid of category tiles. All the tiles have the same width, and there are
 * as many columns as the width allows.
 *
 * This is a positioner rather than a GridLayout so that a tile alone on its
 * row keeps the width of one column.
 */
Grid {
    id: root

    // A list of categories as CategoryModel hands them out
    property alias model: repeater.model

    readonly property real minimumCellWidth: Kirigami.Units.gridUnit * 12
    readonly property real cellWidth: Math.floor((width - (columns - 1) * spacing) / columns)

    columns: Math.max(1, Math.floor((width + spacing) / (minimumCellWidth + spacing)))
    spacing: Kirigami.Units.largeSpacing

    Repeater {
        id: repeater

        delegate: SoukCategoryTile {
            required property var modelData

            categoryPtr: modelData
            width: root.cellWidth
        }
    }
}
