/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * Gesture 6 of "Point 8 of the quality lot" (docs/internal/STATE.md): the
 * window maximised, KMines removed from the Installed page: the window stays
 * maximised (D4 of 8 Dec., docs/internal/STATE.md). Then un-maximised: the
 * tabs stay at the top (D6), unless the window is narrower than the width
 * they need (the header then puts them at the bottom, on purpose). The
 * scenario maximises the window itself; the compositor decides, so every
 * step waits for the state of the window. Starting state: KMines installed
 * as an RPM, no Flathub. One password window, for the removal.
 *
 *   tools/vm-acceptance.sh maximized-remove      in the VM
 *   tools/check-real.sh vm-maximized-remove      on the bench
 */
VmScenario {
    id: root

    property var kmines: null

    // The row of KMines in the model of the Installed page
    function kminesRow(): int {
        const model = root.page?.model;
        for (let row = 0; model && row < Math.min(model.rowCount(), 2000); row++) {
            const resource = model.data(model.index(row, 0), Discover.ResourcesProxyModel.ApplicationRole);
            if (resource && (resource.appstreamId === "org.kde.kmines" || resource.packageName === "kmines")) {
                return row;
            }
        }
        return -1;
    }

    // The Remove button of KMines on the page: its row is brought into view first. Looked up
    // right before each use, never kept (lot 17, point 5): on 22 Dec. PackageKit took 26 s to
    // start, the list was made again while the picture was taken, the button kept from before
    // was gone and the scenario stopped on "Cannot read property 'action' of null"
    function kminesControl(): Item {
        const row = root.kminesRow();
        if (row < 0) {
            return null;
        }
        const view = root.findItem(root.page, item => typeof item.positionViewAtIndex === "function" && item.visible);
        if (view) {
            view.positionViewAtIndex(row, 1 /* ListView.Center, GridView.Center */);
        }
        const button = root.findItem(root.page, item => item.objectName === "installOrRemoveButton" && item.visible && item.enabled
                                     && (item.parent?.application?.appstreamId === "org.kde.kmines" || item.parent?.application?.packageName === "kmines"));
        return button ? button.parent : null;
    }

    function removeIt(ok: bool): void {
        if (!root.check(ok, "the Installed page lists KMines with its Remove button")) {
            root.end();
            return;
        }
        root.check(root.kminesControl().application.isInstalled, "KMines is installed at the start");
        root.shot("installed-maximized", () => {
            root.waitFor(() => root.kminesControl() !== null, 120, "the Installed page still shows KMines with its button, after the picture", still => {
                if (root.check(still, "after the picture the Installed page still lists KMines with its Remove button")) {
                    root.press();
                } else {
                    root.end();
                }
            });
        });
    }

    function press(): void {
        const control = root.kminesControl();
        root.kmines = control.application;
        root.say(`pressing "${control.action.text}" on the row of ${root.kmines.name}`);
        control.click();
        root.password("type", word => root.check(word === "typed", `the removal opened a password window and the password was typed: ${word}`));
        root.waitFor(() => !root.kmines.isInstalled && Discover.TransactionModel.count === 0, 600, "KMines is removed", removed => {
            root.check(removed, "KMines is removed, by what the backend says");
            root.waitFor(() => false, 3, "a moment for the window to change, if it does", () => {
                root.check(root.appRoot.visibility === Window.Maximized, `the window stays maximised after the removal (D4): visibility ${root.appRoot.visibility}`);
                root.shot("removed-maximized", () => root.unmaximize());
            });
        });
    }

    function unmaximize(): void {
        root.appRoot.showNormal();
        root.waitFor(() => root.appRoot.visibility === Window.Windowed, 20, "the window is no longer maximised", normal => {
            root.check(normal, `the window is no longer maximised: visibility ${root.appRoot.visibility}`);
            // The header puts the tabs at the bottom below the width they need (SoukWindow.qml)
            const needed = root.appRoot.header?.tabsMinimumWidth ?? 0;
            root.say(`width of the window: ${root.appRoot.width}, width the tabs need at the top: ${needed}`);
            root.check(root.appRoot.tabsInHeader || root.appRoot.width < needed,
                       `un-maximised, the tabs stay at the top (D6): ${root.appRoot.tabsInHeader ? "at the top" : "at the bottom"}, the window is ${root.appRoot.width} px wide`);
            root.shot("unmaximized", () => root.end());
        });
    }

    onBegin: {
        root.windows(1, 1);
        root.appRoot.showMaximized();
        root.waitFor(() => root.appRoot.visibility === Window.Maximized, 20, "the window is maximised", maximized => {
            root.check(maximized, `the window is maximised: visibility ${root.appRoot.visibility}`);
            root.appRoot.currentTopLevel = root.appRoot.topInstalledComp;
            root.waitFor(() => root.typeName(root.page) === "SoukInstalledPage" && root.kminesControl() !== null, 120, "the Installed page shows KMines", ok => root.removeIt(ok));
        });
    }
}
