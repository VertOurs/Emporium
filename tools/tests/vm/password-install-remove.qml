/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

/*
 * Gesture 1 of "Point 8 of the quality lot" (docs/internal/STATE.md): install
 * an RPM (KMines) from its page, then remove it right after. Starting state
 * (set by the host): KMines not installed, no Flathub, so that the page
 * offers the RPM of Mageia.
 *
 * Expected: one password window for the installation, where the host types
 * the password; the removal asks one more (another action, package-remove,
 * docs/POLKIT.md), or none once the option chosen in docs/POLKIT.md is in
 * place: 1 or 2 windows in all. The scenario checks that KMines is installed,
 * then removed, by what the backend says; the host counts the windows.
 *
 *   tools/vm-acceptance.sh password-install-remove      in the VM
 *   tools/check-real.sh vm-password-install-remove      on the bench
 */
VmScenario {
    id: root

    function openKMines(then: var): void {
        app.openApplication("appstream://org.kde.kmines");
        root.waitFor(() => {
            const button = root.findItem(root.page, item => item.objectName === "installOrRemoveButton" && item.visible && item.enabled);
            return button !== null && root.installControl()?.application.state !== undefined;
        }, 120, "the page of KMines has its Install or Remove button", then);
    }

    function install(ok: bool): void {
        if (!root.check(ok, "the page of KMines opens with its button")) {
            root.end();
            return;
        }
        root.check(!root.installControl().application.isInstalled, "KMines is absent at the start");
        root.check(/mageia/i.test(root.installControl().application.displayOrigin), `the page offers the package of Mageia: "${root.installControl().application.displayOrigin}"`);
        root.shot("kmines-before", () => root.pressButton(() => {
            root.password("type", word => root.check(word === "typed", `the installation opened a password window and the password was typed: ${word}`));
            root.waitFor(() => root.installControl()?.application.isInstalled === true && root.installControl()?.isActive === false, 600, "KMines is installed", installed => {
                root.check(installed, "KMines is installed, by what the backend says");
                root.shot("kmines-installed", () => root.pressButton(() => root.remove()));
            });
        }));
    }

    // The button looked up after the picture, not before it: a page made again meanwhile has
    // another one, or none for a moment (lot 17, point 5)
    function pressButton(then: var): void {
        root.waitFor(() => root.installControl()?.enabled === true, 120, "the page still shows the button of KMines, after the picture", still => {
            if (!root.check(still, "the page still shows the button of KMines, after the picture")) {
                root.end();
                return;
            }
            root.say(`pressing "${root.installControl().action.text}"`);
            root.installControl().click();
            then();
        });
    }

    function remove(): void {
        // A second window, or none with the option of docs/POLKIT.md: both are right
        root.password("type", word => root.check(word === "typed" || word === "none", `the removal: password window ${word === "typed" ? "opened, the password was typed" : "not asked"}`));
        root.waitFor(() => root.installControl()?.application.isInstalled === false && root.installControl()?.isActive === false, 600, "KMines is removed", removed => {
            root.check(removed, "KMines is removed, by what the backend says");
            root.shot("kmines-removed", () => root.end());
        });
    }

    onBegin: {
        root.windows(1, 2);
        root.openKMines(ok => root.install(ok));
    }
}
