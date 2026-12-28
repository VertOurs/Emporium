/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover
import org.kde.discover.app as DiscoverApp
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
        // The dummy backend gets sources named like those of Mageia 10 and of fwupd, in the
        // state of a new system; "then" runs once the page is there
        { name: "sources", width: 1280, run: () => { root.addMageiaSources(); app.openMode("Sources"); }, then: () => { root.newSystemSources(); root.showFlathub(); } },
        // A group being changed: the sign of work and the count next to the switch, which has not moved yet
        { name: "sources-busy", width: 1280, run: () => app.openMode("Sources"), then: () => { root.showFlathub(); root.showGroupBusy(); } },
        { name: "sources-advanced", width: 1280, run: () => app.openMode("Sources"), then: () => root.appRoot.pageStack.currentItem.openAdvancedSettings() },
        { name: "about", width: 1280, run: () => app.openMode("About") },
        { name: "plasma", width: 1280, run: () => app.openMode("Plasma") },
        { name: "explore-narrow", width: 480, run: () => app.openMode("Browsing") },
        { name: "application-narrow", width: 480, run: () => app.openApplication("dummy://dummy.1") },
        // The message of an application installed from a package without AppStream metadata
        // (any resource stands for the package here)
        { name: "application-installed", width: 1280, run: () => app.openApplication("dummy://dummy.1"),
          then: () => { const page = root.appRoot.pageStack.currentItem; page.installedPackage = page.application; } },
        // Lot 21: "What's New" of the same page, long notes folded
        { name: "application-whats-new", width: 1280, run: () => app.openApplication("dummy://dummy.1"), then: () => root.showWhatsNew() },
        { name: "installed-narrow", width: 480, run: () => app.openMode("Installed") },
        // Lot 13: the rows of a list of applications on a narrow window (they take the width)
        { name: "search-narrow", width: 480, run: () => { app.openMode("Browsing"); app.openSearch("dummy"); } },
        { name: "sources-narrow", width: 480, run: () => app.openMode("Sources"), then: () => { root.showFlathub(); root.showGroupBusy(); } },
        // Lot 14: the page of the keyboard shortcuts (it was a dialog)
        { name: "shortcuts", width: 1280, run: () => app.openMode("Shortcuts") },
        { name: "shortcuts-narrow", width: 480, run: () => app.openMode("Shortcuts") },
        // Lot 14: the Installed page as tiles ("tiles" sets the choice of the page for the step;
        // every other step shows the list)
        { name: "installed-tiles", width: 1280, tiles: true, run: () => app.openMode("Installed") },
        { name: "installed-tiles-narrow", width: 480, tiles: true, run: () => app.openMode("Installed") },
        // Lot 14: the Updates page on a narrow window (the versions go under the name), and with
        // the details of a row open
        { name: "updates-narrow", width: 480, run: () => app.openMode("Update") },
        { name: "updates-details", width: 1280, run: () => app.openMode("Update"), then: () => root.setFirstUpdateOpen(true) },
        // Lot 14: the line of the tasks at the bottom of the window, while the percentage is not
        // known, then at 40 %, under the Updates page (the page of an application and the lists
        // show the progress themselves). Last: the footer keeps what is set here. The details
        // opened for updates-details are closed first: the model of the updates keeps them open.
        { name: "tasks-unknown", width: 1280, run: () => app.openMode("Update"), then: () => { root.setFirstUpdateOpen(false); root.showTasks(0); } },
        { name: "tasks-progress", width: 1280, run: () => app.openMode("Update"), then: () => { root.setFirstUpdateOpen(false); root.showTasks(40); } },
        { name: "tasks-unknown-narrow", width: 480, run: () => app.openMode("Update"), then: () => { root.setFirstUpdateOpen(false); root.showTasks(0); } },
        { name: "tasks-progress-narrow", width: 480, run: () => app.openMode("Update"), then: () => { root.setFirstUpdateOpen(false); root.showTasks(40); } },
    ]
    property int currentStep: -1

    readonly property var mageiaSources: [
        "mageia-x86_64", "updates-x86_64", "mageia-x86_64-nonfree", "updates-x86_64-nonfree", "mageia-x86_64-tainted", "updates-x86_64-tainted",
        "mageia-i686", "updates-i686", "mageia-i686-nonfree", "updates-i686-nonfree", "mageia-i686-tainted", "updates-i686-tainted",
        "updates_testing-x86_64", "backports-x86_64", "mageia-x86_64-debuginfo", "mageia-x86_64-source", "lvfs", "lvfs-testing", "vendor-directory",
    ]
    property bool mageiaSourcesAdded: false

    function addMageiaSources(): void {
        if (!mageiaSourcesAdded) {
            mageiaSourcesAdded = true;
            const backend = Discover.SourcesModel.sources[0];
            // instead of the ten sources the dummy backend comes with
            for (let number = 0; number < 10; number++) {
                backend.removeSource("DummySource" + number);
            }
            for (const id of mageiaSources) {
                backend.addSource(id);
            }
        }
    }

    // Mageia and the firmware on, the rest off
    function newSystemSources(): void {
        const page = appRoot.pageStack.currentItem;
        for (const id of mageiaSources) {
            if (!/^(mageia|updates)-x86_64$|^lvfs$|^vendor-directory$/.test(id)) {
                const source = page.sourceById(id);
                Discover.SourcesModel.setData(Discover.SourcesModel.index(source.index, 0), Qt.Unchecked, Qt.CheckStateRole);
            }
        }
    }

    // The line of Flathub belongs to the Flatpak backend: here the dummy backend stands for it
    function showFlathub(): void {
        const page = appRoot.pageStack.currentItem;
        page.flathubBackendName = "dummy-backend";
        if (page.flathubSource === null) {
            Discover.SourcesModel.sources[0].addSource("flathub");
        }
    }

    // What the page shows while the second of the four repositories of a group is being
    // turned on. The dummy backend changes a source at once, so the state of the page is set
    // by hand; nothing is changed.
    function showGroupBusy(): void {
        const page = appRoot.pageStack.currentItem;
        page.chainWanted = true;
        page.chainTotal = 4;
        page.chainQueue = ["mageia-x86_64-nonfree", "updates-x86_64-tainted", "mageia-x86_64-tainted"];
        page.chainWaitingFor = "mageia-x86_64-nonfree";
        page.chainGroup = "nonfree";
    }

    // The section "What's New" of the page of an application, near the top of the window
    function showWhatsNew(): void {
        const page = appRoot.pageStack.currentItem;
        const section = findSection(page);
        const flickable = page.flickable;
        const wanted = flickable.contentY + section.mapToItem(flickable, 0, 0).y - Kirigami.Units.gridUnit * 6;
        flickable.contentY = Math.max(0, Math.min(wanted, flickable.contentHeight - flickable.height));
    }
    function findSection(item: Item): Item {
        if (item.objectName === "whatsNew") {
            return item;
        }
        for (const child of item.children) {
            const found = findSection(child);
            if (found) {
                return found;
            }
        }
        return null;
    }

    // The details of the first update of the list, open as Return or a click opens them, or
    // closed again: the list is then as it was before
    function setFirstUpdateOpen(open: bool): void {
        const view = appRoot.pageStack.currentItem.updatesView;
        const chosen = view.currentIndex;
        view.currentIndex = 0;
        view.currentItem.model.extended = open;
        if (!open) {
            view.currentIndex = chosen;
        }
    }

    // The line of the tasks as it is while one task runs; no task runs
    property Item tasksBackdrop: null
    function showTasks(progress: int): void {
        appRoot.footer.transactions = 1;
        const line = appRoot.footer.children.find(item => item.objectName === "tasksProgress");
        line.progress = progress;
        if (!tasksBackdrop) {
            // The line paints no background: on a screen the window shows through. A part of
            // the window grabbed on its own (grab() below) has nothing behind it and comes out
            // black, so the colour of the window is put under the line for the picture.
            tasksBackdrop = Qt.createQmlObject("import QtQuick; Rectangle { anchors.fill: parent; z: -1 }", line);
            tasksBackdrop.color = appRoot.color;
        }
    }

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
        DiscoverApp.DiscoverSettings.installedPageTiles = step.tiles === true;
        step.run();
        if (step.then) {
            afterRun.restart();
        }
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
        id: afterRun
        interval: 1500
        onTriggered: root.steps[root.currentStep].then()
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
