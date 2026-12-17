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

    property Item control

    function openKMines(then: var): void {
        app.openApplication("appstream://org.kde.kmines");
        root.waitFor(() => {
            const button = root.findItem(root.page, item => item.objectName === "installOrRemoveButton" && item.visible && item.enabled);
            root.control = button ? button.parent : null;
            return root.control !== null && root.control.application.state !== undefined;
        }, 120, "the page of KMines has its Install or Remove button", then);
    }

    function install(ok: bool): void {
        if (!root.check(ok, "the page of KMines opens with its button")) {
            root.end();
            return;
        }
        root.check(!root.control.application.isInstalled, "KMines is not installed at the start");
        root.check(/mageia/i.test(root.control.application.displayOrigin), `the page offers the package of Mageia: "${root.control.application.displayOrigin}"`);
        root.shot("kmines-before", () => {
            root.say(`pressing "${root.control.action.text}"`);
            root.control.click();
            root.password("type", word => root.check(word === "typed", `the installation opened a password window and the password was typed: ${word}`));
            root.waitFor(() => root.control.application.isInstalled && !root.control.isActive, 600, "KMines is installed", installed => {
                root.check(installed, "KMines is installed, by what the backend says");
                root.shot("kmines-installed", () => root.remove());
            });
        });
    }

    function remove(): void {
        root.say(`pressing "${root.control.action.text}"`);
        root.control.click();
        // A second window, or none with the option of docs/POLKIT.md: both are right
        root.password("type", word => root.check(word === "typed" || word === "none", `the removal: password window ${word === "typed" ? "opened, the password was typed" : "not asked"}`));
        root.waitFor(() => !root.control.application.isInstalled && !root.control.isActive, 600, "KMines is removed", removed => {
            root.check(removed, "KMines is removed, by what the backend says");
            root.shot("kmines-removed", () => root.end());
        });
    }

    onBegin: {
        root.windows(1, 2);
        root.openKMines(ok => root.install(ok));
    }
}
