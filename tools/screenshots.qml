/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * Takes one screenshot per page. Run by tools/check.sh --screenshots through
 * "emporium --test", which loads the dummy backend and sets appRoot to
 * the main window.
 *
 * The files go to docs/screenshots/<page>-<light|dark>.png; light or dark is
 * whatever colour scheme the application is actually rendered with.
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property string directory: Qt.resolvedUrl("../docs/screenshots").toString().replace(/^file:\/\//, "")
    // An item of the window, to read the colours the window is rendered with
    readonly property Item themedItem: appRoot ? appRoot.pageStack : null
    readonly property string suffix: themedItem && Kirigami.ColorUtils.brightnessForColor(themedItem.Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark ? "dark" : "light"

    // Each step prepares a page; the screenshot is taken once it has settled.
    readonly property var steps: [
        { name: "explore", width: 1280, run: () => app.openMode("Browsing") },
        { name: "category", width: 1280, run: () => app.openCategory("dummy with stuff") },
        { name: "application", width: 1280, run: () => app.openApplication("dummy://dummy.1") },
        { name: "search", width: 1280, run: () => { app.openMode("Browsing"); app.openSearch("dummy"); } },
        { name: "installed", width: 1280, run: () => app.openMode("Installed") },
        { name: "updates", width: 1280, run: () => app.openMode("Update") },
        { name: "sources", width: 1280, run: () => app.openMode("Sources") },
        { name: "about", width: 1280, run: () => app.openMode("About") },
        { name: "plasma", width: 1280, run: () => app.openMode("Plasma") },
        { name: "explore-narrow", width: 480, run: () => app.openMode("Browsing") },
        { name: "application-narrow", width: 480, run: () => app.openApplication("dummy://dummy.1") },
        { name: "installed-narrow", width: 480, run: () => app.openMode("Installed") },
        { name: "sources-narrow", width: 480, run: () => app.openMode("Sources") },
    ]
    property int currentStep: -1

    function next(): void {
        currentStep++;
        if (currentStep >= steps.length) {
            console.log("screenshots: done");
            Qt.quit();
            return;
        }
        const step = steps[currentStep];
        appRoot.width = step.width;
        appRoot.height = 800;
        step.run();
        settle.restart();
    }

    // A window cannot be grabbed as a whole from QML, so grab its three parts
    // (header, pages, footer) into temporary files and stack them in
    // "composite" below. tools/check.sh removes the temporary files.
    property var parts: []
    property var partFiles: []

    function grab(): void {
        parts = [appRoot.header, appRoot.pageStack, appRoot.footer].filter(item => item && item.visible && item.height > 0);
        partFiles = [];
        grabNextPart();
    }

    function grabNextPart(): void {
        const index = partFiles.length;
        const path = `${root.directory}/.part-${currentStep}-${index}.png`;
        const ok = parts[index].grabToImage(result => {
            if (!result.saveToFile(path)) {
                console.warn("screenshots: could not save", path);
            }
            partFiles.push(path);
            if (partFiles.length < parts.length) {
                grabNextPart();
            } else {
                composite.show(partFiles);
            }
        });
        if (!ok) {
            console.warn("screenshots: could not grab a part of", steps[currentStep].name);
            root.next();
        }
    }

    Column {
        id: composite

        // Rendered inside the window, hidden behind the pages
        parent: root.appRoot?.pageStack ?? null
        z: -1000

        function show(files: var): void {
            images.model = files;
            save.restart();
        }

        Repeater {
            id: images
            delegate: Image {
                required property string modelData
                source: "file://" + modelData
                cache: false
                asynchronous: false
            }
        }

        Timer {
            id: save
            interval: 500
            onTriggered: {
                const step = root.steps[root.currentStep];
                const path = `${root.directory}/${step.name}-${root.suffix}.png`;
                composite.grabToImage(result => {
                    if (result.saveToFile(path)) {
                        console.log("screenshots: saved", path);
                    } else {
                        console.warn("screenshots: could not save", path);
                    }
                    images.model = [];
                    root.next();
                });
            }
        }
    }

    Timer {
        id: settle
        // Long enough for the dummy backend to answer and animations to end
        interval: 4000
        onTriggered: root.grab()
    }

    // Give the dummy backend time to load its applications, then start.
    Timer {
        interval: 5000
        running: true
        onTriggered: root.next()
    }
}
