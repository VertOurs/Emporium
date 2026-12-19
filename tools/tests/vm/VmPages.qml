/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.kirigami as Kirigami

/*
 * The work of pages-light.qml and pages-dark.qml (gesture 5 of "Point 8 of
 * the quality lot", docs/internal/STATE.md): Explore, the page of KMines,
 * Installed, Sources and About, one picture each, in the colour scheme the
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
            root.shot(`about-${root.theme}`, () => root.end());
        });
    }

    onBegin: {
        root.windows(0, 0);
        root.judge(`Pages en ${root.theme === "dark" ? "Breeze sombre" : "Breeze"} : chaque icône s'affiche (les icônes d'une couleur sont claires sur le thème sombre, le logo Flatpak est sur la ligne de Flathub), aucun texte n'est coupé ni ne se chevauche.`);
        root.explore();
    }
}
