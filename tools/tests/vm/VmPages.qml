/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * The work of pages-light.qml and pages-dark.qml (gesture 5 of "Point 8 of
 * the quality lot", docs/internal/STATE.md): Explore, the page of KMines,
 * Installed, Sources and About, one picture each, then (lot 21) a page with
 * "What's New" and Explore once the refresh of the start is over, where the
 * warning about the repositories of urpmi must still be if it is due, in the colour scheme the
 * host applied to the session before the start. The scenario checks that
 * each page opens with what it is about, and that the window has the
 * colours of the scheme (a dark background in Breeze Dark); a person judges
 * the pictures. Changes nothing on the system.
 */
VmScenario {
    id: root

    // "light" or "dark"
    property string theme: "light"

    function luminance(color: color): real {
        return 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b;
    }

    function explore(): void {
        root.appRoot.currentTopLevel = root.appRoot.topBrowsingComp;
        const tiles = () => root.countItems(root.findItem(root.page, item => root.typeName(item) === "SoukTileGrid"), item => root.typeName(item) === "SoukCategoryTile" && item.visible);
        const cards = () => root.countItems(root.findItem(root.page, item => root.typeName(item) === "SoukSelection"), item => root.typeName(item) === "SoukAppCard" && item.visible);
        root.waitFor(() => tiles() > 0 && cards() > 0, 180, "Explore has its categories and its selection", ok => {
            root.check(ok, `Explore shows category tiles (${tiles()}) and the selection (${cards()} cards)`);
            root.shot(`explore-${root.theme}`, () => root.application());
        });
    }

    function application(): void {
        app.openApplication("appstream://org.kde.kmines");
        root.waitFor(() => root.typeName(root.page) === "SoukApplicationPage" && root.findItem(root.page, item => item.objectName === "bannerActions" && item.visible) !== null,
                     60, "the page of KMines is open", ok => {
            root.check(ok, "the page of KMines opens with its buttons: " + root.typeName(root.page));
            const icon = root.findItem(root.page, item => item.objectName === "applicationIcon");
            root.check(icon !== null && icon.visible, "the banner shows the icon of KMines");
            root.shot(`application-${root.theme}`, () => root.installed());
        });
    }

    function installed(): void {
        root.appRoot.currentTopLevel = root.appRoot.topInstalledComp;
        root.waitFor(() => root.typeName(root.page) === "SoukInstalledPage" && (root.page.model?.rowCount() ?? 0) > 0, 120, "Installed lists applications", ok => {
            root.check(ok, `the Installed page lists applications: ${root.page?.model?.rowCount() ?? 0}`);
            root.shot(`installed-${root.theme}`, () => root.sources());
        });
    }

    function sources(): void {
        root.appRoot.currentTopLevel = root.appRoot.topSourcesComp;
        root.waitFor(() => root.typeName(root.page) === "SoukSourcesPage" && root.findItem(root.page, item => item.objectName === "flathub" && item.visible) !== null,
                     60, "the Sources page shows the line of Flathub", ok => {
            root.check(ok, "the Sources page opens with the line of Flathub: " + root.typeName(root.page));
            root.shot(`sources-${root.theme}`, () => root.about());
        });
    }

    function about(): void {
        app.openMode("About");
        root.waitFor(() => root.typeName(root.page) === "SoukAboutPage" && root.findItem(root.page, item => item.objectName === "basedOn" && item.visible) !== null,
                     30, "the About page is open", ok => {
            const basedOn = root.findItem(root.page, item => item.objectName === "basedOn");
            root.check(ok, `the About page says what it is based on: "${basedOn?.text ?? ""}"`);
            // The colours of the window: the scheme the host applied
            const background = root.page.Kirigami.Theme.backgroundColor;
            const level = root.luminance(background);
            root.check(root.theme === "dark" ? level < 0.4 : level > 0.6,
                       `the background of the page is ${root.theme === "dark" ? "dark" : "light"}, as the colour scheme of the session: ${background} (luminance ${level.toFixed(2)})`);
            root.shot(`about-${root.theme}`, () => root.notes(0));
        });
    }

    // Lot 21: the page of an application whose publisher wrote notes for the last version. The
    // catalogue changes, so several are tried, among those that had some on 26 Dec. 2026; none
    // with notes that day is said, and is no failure of the program.
    readonly property list<string> noted: ["com.rosegardenmusic.rosegarden", "com.play0ad.zeroad", "org.kde.kid3", "org.keepassxc.KeePassXC"]
    function notes(index: int): void {
        if (index >= root.noted.length) {
            root.say("none of the applications tried has notes in the catalogue of today: no picture of \"What's New\"");
            root.exploreAgain();
            return;
        }
        app.openApplication("appstream://" + root.noted[index]);
        const label = () => root.findItem(root.page, item => item.objectName === "applicationChangelog");
        root.waitFor(() => root.typeName(root.page) === "SoukApplicationPage" && root.page.application.appstreamId.startsWith(root.noted[index]) && (label()?.visible ?? false),
                     5, `the page of ${root.noted[index]} has "What's New"`, ok => {
            if (!ok) {
                root.notes(index + 1);
                return;
            }
            const shown = label();
            root.check(shown.height > 0 && shown.text.length > 0, `"What's New" shows on the page of ${root.page.application.name}`);
            // The section at the top of the window
            const flickable = root.page.flickable;
            const wanted = flickable.contentY + shown.mapToItem(flickable, 0, 0).y - Kirigami.Units.gridUnit * 6;
            flickable.contentY = Math.max(0, Math.min(wanted, flickable.contentHeight - flickable.height));
            root.shot(`whats-new-${root.theme}`, () => root.exploreAgain());
        });
    }

    // The warning about the repositories of urpmi went away with the refresh of the start
    function exploreAgain(): void {
        root.appRoot.currentTopLevel = root.appRoot.topBrowsingComp;
        root.waitFor(() => Discover.ResourcesModel.fetchingUpdatesProgress >= 100 && !app.updatesSearching, 300, "the refresh of the start is over", ok => {
            root.check(ok, "the refresh of the start is over");
            root.say(`the message above Explore: ${Discover.ResourcesModel.inlineMessage?.message ?? "none"}`);
            root.shot(`explore-refreshed-${root.theme}`, () => root.end());
        });
    }

    onBegin: {
        root.windows(0, 0);
        root.judge(`Pages en ${root.theme === "dark" ? "Breeze sombre" : "Breeze"} : chaque icône s'affiche (les icônes d'une couleur sont claires sur le thème sombre, le logo Flatpak est sur la ligne de Flathub), aucun texte n'est coupé ni ne se chevauche ; « Changements récents » est lisible, et l'avertissement sur les dépôts d'urpmi, s'il y a lieu, est encore là sur la dernière image d'Explorer.`);
        root.explore();
    }
}
