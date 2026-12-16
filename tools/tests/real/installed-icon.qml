/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

/*
 * For a test bench with the real backends, never run by tools/check.sh. It
 * changes nothing on the system.
 *
 *   emporium --test tools/tests/real/installed-icon.qml --backends packagekit-backend
 *
 * With kcolorchooser installed as an RPM and no Flathub: the only
 * description of the application on the machine is the metainfo file of the
 * RPM, which names no icon. Owner's acceptance test of 2026-12-15: its page
 * showed the generic icon of a package. The script opens the page and leaves
 * the icon the time to be looked for; a script cannot read which picture an
 * icon shows, so tools/check-real.sh reads the decision in the log
 * ("InstalledDesktopIcon: … using "kcolorchooser" of
 * "org.kde.kcolorchooser.desktop""). Checked here: the page is the one of
 * KColorChooser, installed, from Mageia. Lines start with "installed-icon:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    property int waited: 0

    Verdict {
        id: verdict
        tag: "installed-icon:"
    }

    // PackageKit loads the catalog, then asks which package owns the metainfo
    // files the catalog does not know
    Timer {
        interval: 20000
        running: true
        onTriggered: {
            app.openApplication("appstream://org.kde.kcolorchooser");
            afterPage.start();
        }
    }
    Timer {
        id: afterPage
        interval: 1000
        repeat: true
        onTriggered: {
            const resource = root.page?.application;
            if ((!resource || resource.name !== "KColorChooser") && ++root.waited < 60) {
                return;
            }
            stop();
            console.log("installed-icon: page of", resource?.name, "from", resource?.displayOrigin, resource?.isInstalled ? "(installed)" : "(not installed)");
            verdict.check(resource?.name === "KColorChooser", `the page is the one of KColorChooser: "${resource?.name ?? ""}"`);
            verdict.check(resource?.displayOrigin === "Mageia" && resource?.isInstalled === true, "installed, from Mageia");
            end.start();
        }
    }
    // The icon is looked for once the page asks for it
    Timer {
        id: end
        interval: 5000
        onTriggered: verdict.end()
    }
}
