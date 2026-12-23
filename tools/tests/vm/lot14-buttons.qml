/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.kirigami as Kirigami

/*
 * Lot 14, second pass, points 1 and 2 ("Lot 14 acceptance test, second
 * pass", docs/internal/STATE.md), on KMines installed as an RPM with Flathub
 * added for the user (so that its page has the three buttons "Remove",
 * "Launch" and "From Mageia"); Firefox is never started.
 *
 * 1. Window maximised: the buttons are one under the other at the right of
 *    the banner, as wide as each other; their right edge is the one of the
 *    information tiles; the icon and the name are in the middle of the
 *    banner (the checks of the keyboard path "Application page: the icon is
 *    in the middle of the banner…" of tools/tests/interactions.qml).
 * 2. Window narrow (26 grid units, the tabs go to the bottom): the buttons
 *    are under the name, over the width.
 * 3. "Launch": KMines starts (checked by the host, which stops it).
 * No password window.
 *
 *   tools/vm-acceptance.sh lot14-buttons      in the VM
 *   tools/check-real.sh vm-lot14-buttons      on the bench
 */
VmScenario {
    id: root

    function banner(): Item {
        return root.findItem(root.page, item => item.objectName === "applicationBanner");
    }

    function actions(): Item {
        return root.findItem(root.page, item => item.objectName === "bannerActions" && item.visible);
    }

    function buttons(): var {
        const block = root.actions();
        return block ? Array.from(block.children).filter(child => child.visible && child.height > 0) : [];
    }

    // Where the buttons are: the layout places a button that has just shown at the
    // next frame, so the checks wait until this has not changed for 2 seconds
    function geometry(): string {
        return root.buttons().map(button => `${Math.round(button.x)},${Math.round(button.y)},${Math.round(button.width)}`).join(" ");
    }

    function openPage(then: var): void {
        app.openApplication("appstream://org.kde.kmines");
        // The source button comes once Flathub has answered too
        let last = "";
        let since = Date.now();
        root.waitFor(() => {
            const ready = root.typeName(root.page) === "SoukApplicationPage" && root.page.application?.isInstalled && root.buttons().length >= 3;
            const now = ready ? root.geometry() : "";
            if (now !== last) {
                last = now;
                since = Date.now();
            }
            return ready && Date.now() - since >= 2000;
        }, 120, "the page of KMines has its three buttons, in place", then);
    }

    function wide(ok: bool): void {
        root.check(ok, `the page of KMines installed from Mageia has three buttons: ${root.buttons().map(button => button.text).join(", ")}`);
        const banner = root.banner();
        const block = root.actions();
        const buttons = root.buttons();
        const tiles = root.findItem(root.page, item => item.objectName === "informationTiles");
        if (!root.check(banner !== null && block !== null && tiles !== null, "the page has its banner, its block of buttons and its tiles")) {
            root.end();
            return;
        }
        root.check(/mageia/i.test(root.page.application.displayOrigin), `the page shows the source of the installed package: "${root.page.application.displayOrigin}"`);
        const rightEdge = item => item.mapToItem(root.page, item.width, 0).x;
        root.check(Math.abs(rightEdge(block) - rightEdge(tiles)) <= 2, `the buttons end at the right edge of the tiles: ${Math.round(rightEdge(block))} and ${Math.round(rightEdge(tiles))}`);
        for (let index = 0; index < buttons.length; index++) {
            root.check(Math.abs(buttons[index].width - block.width) <= 1, `button ${index + 1} ("${buttons[index].text}") is as wide as the block: ${Math.round(buttons[index].width)} of ${Math.round(block.width)}`);
            if (index > 0) {
                root.check(buttons[index].y >= buttons[index - 1].y + buttons[index - 1].height, `button ${index + 1} is under button ${index}`);
            }
        }
        const icon = root.findItem(root.page, item => item.objectName === "applicationIcon");
        const name = root.findItem(banner, item => item.text === root.page.application.name && item.level === 1);
        const middle = item => item.mapToItem(banner, item.width / 2, 0).x;
        root.check(icon !== null && Math.abs(middle(icon) - banner.width / 2) <= 2, `the icon is in the middle of the banner: ${icon ? Math.round(middle(icon)) : "none"} of ${Math.round(banner.width)}`);
        root.check(name !== null && Math.abs(middle(name) - banner.width / 2) <= 2, `the name is in the middle of the banner: ${name ? Math.round(middle(name)) : "none"} of ${Math.round(banner.width)}`);
        root.check(block.mapToItem(banner, 0, 0).x > middle(icon) + icon.width / 2, "the buttons are at the right of the icon");
        root.shot("buttons-maximized", () => root.goNarrow());
    }

    function goNarrow(): void {
        root.appRoot.showNormal();
        root.waitFor(() => root.appRoot.visibility === Window.Windowed, 20, "the window is no longer maximised", () => {
            // The page is opened again on a narrow window rather than made narrow (the
            // carousel of Discover reports binding loops when the window shrinks under it)
            root.appRoot.currentTopLevel = root.appRoot.topBrowsingComp;
            root.appRoot.width = Kirigami.Units.gridUnit * 26;
            root.waitFor(() => Math.abs(root.appRoot.width - Kirigami.Units.gridUnit * 26) <= 2, 20, "the window is narrow", narrow => {
                root.check(narrow, `the window is narrow: ${root.appRoot.width} px, ${Kirigami.Units.gridUnit * 26} asked`);
                root.openPage(ok => root.narrow(ok));
            });
        });
    }

    function narrow(ok: bool): void {
        root.check(ok, "narrow window: the page of KMines has its three buttons");
        const banner = root.banner();
        const block = root.actions();
        const buttons = root.buttons();
        if (!root.check(banner !== null && block !== null, "narrow window: the banner and its buttons")) {
            root.end();
            return;
        }
        root.check(!root.appRoot.tabsInHeader, "narrow window: the tabs are at the bottom");
        const name = root.findItem(banner, item => item.text === root.page.application.name && item.level === 1);
        root.check(name !== null && block.mapToItem(banner, 0, 0).y >= name.mapToItem(banner, 0, name.height).y, "narrow window: the buttons are under the name");
        root.check(block.width > banner.width - Kirigami.Units.gridUnit * 5, `narrow window: the buttons take the width: ${Math.round(block.width)} of ${Math.round(banner.width)}`);
        for (let index = 0; index < buttons.length; index++) {
            root.check(Math.abs(buttons[index].width - block.width) <= 1, `narrow window: button ${index + 1} ("${buttons[index].text}") takes the width of the block`);
        }
        root.shot("buttons-narrow", () => root.launch());
    }

    function launch(): void {
        const launcher = root.buttons().find(button => button.text === root.page.application.executeLabel);
        if (!root.check(launcher !== undefined, `the page has the button "${root.page.application.executeLabel}"`)) {
            root.end();
            return;
        }
        // The button carries the action of the page: what a click does
        const text = launcher.text;
        root.say(`pressing "${text}"`);
        launcher.action.trigger();
        root.hostCheck("kmines-running", word => {
            root.check(word === "yes", `"${text}" starts KMines: ${word}`);
            root.end();
        });
    }

    onBegin: {
        root.windows(0, 0);
        root.judge("Fenêtre maximisée : « Supprimer », « Lancer » et « De Mageia » l'un sous l'autre à droite de la bannière, de même largeur, alignés sur le bord droit des tuiles ; l'icône, le nom et l'auteur au milieu.");
        root.judge("Fenêtre étroite : les trois boutons sous le nom, sur toute la largeur ; rien n'est coupé.");
        root.appRoot.showMaximized();
        root.waitFor(() => root.appRoot.visibility === Window.Maximized, 20, "the window is maximised", maximized => {
            root.check(maximized, `the window is maximised: visibility ${root.appRoot.visibility}`);
            root.openPage(ok => root.wide(ok));
        });
    }
}
