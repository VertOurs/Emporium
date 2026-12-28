/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.discover as Discover
import org.kde.discover.app as DiscoverApp

/*
 * The "Installed" page: InstalledPage.qml (Discover v6.6.7) with another
 * delegate. The list, its sorting, the search and the messages are the ones
 * of ApplicationsListPage.qml.
 *
 * The list is in sections by type (owner's request, 2026-12-08: wallpapers,
 * add-ons and system packages were mixed with the applications): the
 * sections and their names are those of the Updates page
 * (UpdateModel::SectionRole). The chosen sorting applies within each one.
 *
 * Lot 14 (owner's request, 2026-12-10):
 *   - the content is in the middle, at most maximumRowWidth wide; on a narrow
 *     window it takes the width;
 *   - next to the sorting, "List" and "Tiles". The choice is kept in the
 *     settings of Emporium (emporiumrc, [Emporium] installedPageTiles); a
 *     list by default. The sections stay in both views.
 *
 * The tiles are in the same list as the rows, which only makes what is on
 * screen (a machine has hundreds of installed packages): in the tiles view
 * the list shows "tileRows", one element per row of tiles, each with the
 * section, the first application and how many there are; the tiles of a row
 * read their application in the model of the page. tileRows is made again
 * when the applications or the number of columns change.
 */
ApplicationsListPage {
    id: page

    stateFilter: Discover.AbstractResource.Installed
    // The linter cannot resolve this alias of ApplicationsListPage.qml (same line in InstalledPage.qml)
    // qmllint disable incompatible-type
    allBackends: true
    // qmllint enable incompatible-type
    sortProperty: "installedPageSorting"
    sortRole: DiscoverApp.DiscoverSettings.installedPageSorting

    // Lot 22 (V1 audit, UI-16): the word of the tab, "Installées" in French. Discover's own
    // word, "Installé(s)", was in the title of the page and in the search field, right under
    // a tab that said "Installées".
    name: applicationWindow().installedPageName
    compact: true
    showRating: false
    showSize: true
    canNavigate: false

    listHeader: null
    listDelegate: listRow

    // --- List or tiles ---------------------------------------------------------

    readonly property bool tiles: DiscoverApp.DiscoverSettings.installedPageTiles
    readonly property ListView listView: page.flickable as ListView

    readonly property real tileSpacing: Kirigami.Units.largeSpacing
    readonly property real minimumTileWidth: Kirigami.Units.gridUnit * 14
    // The width the tiles share: the one of a row of the list
    readonly property real tilesWidth: listView ? Math.max(0, Math.min(listView.width - listView.leftMargin - listView.rightMargin, maximumRowWidth)) : 0
    readonly property int tileColumns: Math.max(1, Math.min(4, Math.floor((tilesWidth + tileSpacing) / (minimumTileWidth + tileSpacing))))
    readonly property real tileWidth: Math.floor((tilesWidth - (tileColumns - 1) * tileSpacing) / tileColumns)

    // The two choices, shown next to the sorting (Component.onCompleted adds them to the actions
    // of ApplicationsListPage.qml). A click on a checkable action moves "checked" itself: it
    // follows the setting again right after.
    Kirigami.Action {
        id: listAction

        objectName: "installedAsList"
        icon.name: "view-list-details"
        text: i18ndc("emporium", "@action:button shows the installed applications as a list", "List")
        checkable: true
        checked: !page.tiles
        onTriggered: {
            DiscoverApp.DiscoverSettings.installedPageTiles = false;
            checked = Qt.binding(() => !page.tiles);
        }
    }
    Kirigami.Action {
        id: tilesAction

        objectName: "installedAsTiles"
        icon.name: "view-list-icons"
        text: i18ndc("emporium", "@action:button shows the installed applications as tiles", "Tiles")
        checkable: true
        checked: page.tiles
        onTriggered: {
            DiscoverApp.DiscoverSettings.installedPageTiles = true;
            checked = Qt.binding(() => page.tiles);
        }
    }

    // One element per row of tiles: { section, first, size }
    ListModel {
        id: tileRows
    }
    // The applications the tiles were made for, to tell a change that matters from one that
    // does not (a size that arrives changes nothing here)
    property var tileApplications: []
    // The row of tiles at the top of the screen before the rows were made again
    property int tileRowToRestore: -1
    // Goes up each time the rows are made again: a tile reads its application again, also when
    // its row has the same numbers as before (the first row after a removal)
    property int tileRevision: 0
    // Whether the list reused its rows before the tiles view turned that off
    property bool listReusedItems: false

    function applicationAt(row: int): Discover.AbstractResource {
        tileRevision;
        return row >= 0 && row < page.model.rowCount() ? page.model.data(page.model.index(row, 0), Discover.ResourcesProxyModel.ApplicationRole) : null;
    }

    function forgetTileRows(): void {
        if (tileRows.count > 0 && listView) {
            tileRowToRestore = listView.indexAt(listView.width / 2, listView.contentY + 1);
        }
        tileRows.clear();
        tileApplications = [];
    }

    function makeTileRows(): void {
        forgetTileRows();
        if (!tiles) {
            return;
        }
        const model = page.model;
        const count = model.rowCount();
        const applications = [];
        let first = 0;
        while (first < count) {
            const type = model.data(model.index(first, 0), Discover.ResourcesProxyModel.TypeRole);
            let size = 1;
            while (size < tileColumns && first + size < count && model.data(model.index(first + size, 0), Discover.ResourcesProxyModel.TypeRole) === type) {
                size++;
            }
            for (let row = first; row < first + size; row++) {
                applications.push(applicationAt(row));
            }
            tileRows.append({ section: String(type), first, size });
            first += size;
        }
        tileApplications = applications;
        tileRevision++;
        if (tileRowToRestore > 0 && tileRows.count > 0) {
            listView.positionViewAtIndex(Math.min(tileRowToRestore, tileRows.count - 1), ListView.Beginning);
        }
        tileRowToRestore = -1;
    }

    Timer {
        id: makeTileRowsSoon
        interval: 0
        onTriggered: page.makeTileRows()
    }
    onTileColumnsChanged: {
        if (tiles) {
            makeTileRowsSoon.restart();
        }
    }

    Connections {
        target: page.model
        enabled: page.tiles

        // Before the applications go: a tile must not keep one that is being deleted
        function onRowsAboutToBeRemoved() {
            page.forgetTileRows();
        }
        function onModelAboutToBeReset() {
            page.forgetTileRows();
        }
        function onRowsInserted() {
            makeTileRowsSoon.restart();
        }
        function onRowsRemoved() {
            makeTileRowsSoon.restart();
        }
        function onModelReset() {
            makeTileRowsSoon.restart();
        }
        function onLayoutChanged() {
            makeTileRowsSoon.restart();
        }
        function onDataChanged(topLeft, bottomRight) {
            // Only when a row now is another application (the installed source took the place
            // of another one, lot 12)
            for (let row = topLeft.row; row <= bottomRight.row && row < page.tileApplications.length; row++) {
                if (page.tileApplications[row] !== page.applicationAt(row)) {
                    makeTileRowsSoon.restart();
                    return;
                }
            }
        }
    }

    // The tile next to another one, for the arrow keys
    function focusTile(row: int, column: int, rows: int, columns: int): void {
        const targetRow = row + rows;
        if (targetRow < 0 || targetRow >= tileRows.count) {
            return;
        }
        listView.positionViewAtIndex(targetRow, ListView.Contain);
        const item = listView.itemAtIndex(targetRow);
        if (!item) {
            return;
        }
        let targetColumn = column + columns;
        if (rows !== 0) {
            // A shorter row: its last tile
            targetColumn = Math.min(targetColumn, item.size - 1);
        } else if (targetColumn < 0 || targetColumn >= item.size) {
            return;
        }
        item.tileAt(targetColumn).forceActiveFocus(Qt.TabFocusReason);
    }

    function applyView(): void {
        const view = page.listView;
        if (page.tiles) {
            // No reuse of the rows of tiles: a row that is kept aside would keep its
            // applications, and a row made again must not get the tiles of another one
            listReusedItems = view.reuseItems;
            view.reuseItems = false;
            // Without a model while the delegate changes: a delegate of one view must never be
            // made for the model of the other
            view.model = null;
            view.delegate = tileRow;
            view.section.property = "section";
            view.model = tileRows;
            makeTileRows();
        } else {
            forgetTileRows();
            view.model = null;
            view.delegate = listRow;
            view.section.property = "type";
            view.model = page.model;
            view.reuseItems = view.reuseItems || listReusedItems;
        }
        view.currentIndex = -1;
    }
    onTilesChanged: applyView()

    Component {
        id: listRow

        SoukInstalledDelegate {
            maximumContentWidth: page.maximumRowWidth
        }
    }

    Component {
        id: tileRow

        Item {
            id: rowItem

            required property int index
            required property int first
            required property int size
            readonly property real sideSpace: Math.max(0, Math.round((width - page.tilesWidth) / 2))

            function tileAt(column: int): Item {
                return tilesOfRow.itemAt(Math.max(0, Math.min(column, tilesOfRow.count - 1)));
            }

            objectName: "installedTileRow"
            width: ListView.view ? ListView.view.width - ListView.view.leftMargin - ListView.view.rightMargin : 0
            height: tilesLine.height

            Row {
                id: tilesLine

                x: rowItem.sideSpace
                spacing: page.tileSpacing

                Repeater {
                    id: tilesOfRow

                    model: rowItem.size
                    delegate: SoukInstalledTile {
                        id: tile

                        required property int index

                        width: page.tileWidth
                        application: page.applicationAt(rowItem.first + index)
                        gridRow: rowItem.index
                        gridColumn: index
                        onMoveRequested: (rows, columns) => page.focusTile(tile.gridRow, tile.gridColumn, rows, columns)
                        onActiveFocusChanged: {
                            if (activeFocus) {
                                // Tab reached a tile that the list had made out of sight
                                page.listView.positionViewAtIndex(tile.gridRow, ListView.Contain);
                            }
                        }
                    }
                }
            }
        }
    }

    // Names of the sections, from AbstractResource::Type (role "type" of
    // ResourcesProxyModel, a number): the strings of UpdateModel.cpp
    function sectionName(type: string): string {
        switch (Number(type)) {
        case Discover.AbstractResource.Application:
            return i18ndc("libdiscover", "@item:inlistbox", "Applications");
        case Discover.AbstractResource.Addon:
            return i18ndc("libdiscover", "@item:inlistbox", "Addons");
        case Discover.AbstractResource.ApplicationSupport:
            return i18ndc("libdiscover", "@item:inlistbox", "Application Support");
        default:
            return i18ndc("libdiscover", "@item:inlistbox", "System Software");
        }
    }

    Component {
        id: sectionHeader

        Kirigami.ListSectionHeader {
            id: sectionItem

            required property string section
            // Lot 14: in line with the rows and the tiles
            readonly property real sideSpace: Math.max(0, Math.round((width - page.maximumRowWidth) / 2))

            objectName: "installedSection"
            width: ListView.view ? ListView.view.width - ListView.view.leftMargin - ListView.view.rightMargin : implicitWidth
            leftPadding: Kirigami.Units.largeSpacing + sideSpace
            rightPadding: Kirigami.Units.largeSpacing + sideSpace
            text: page.sectionName(sectionItem.section)
        }
    }

    Component.onCompleted: {
        page.model.grouped = true;
        const view = page.listView;
        view.section.criteria = ViewSection.FullString;
        view.section.delegate = sectionHeader;
        page.actions = [page.actions[0], listAction, tilesAction];
        applyView();
    }
}
