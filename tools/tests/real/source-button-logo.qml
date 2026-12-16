/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real backends, never run by tools/check.sh.
 *
 *   emporium --test tools/tests/real/source-button-logo.qml --backends packagekit-backend,flatpak-backend
 *
 * Lot 14, point 2 (owner's log of 2026-12-16, 24 times): "qt.svg: Cannot
 * open file '/home/…/Emporium/https:/dl.flathub.org/repo/logo.svg'". The
 * page of an application has a button that says where it comes from and
 * opens the choice of the source. The icon of a source is a name of the
 * theme or, for Flathub, the address of its logo. The desktop style draws
 * the icon of a button with QIcon(text) as soon as the text has a "/"
 * (kquickstyleitem.cpp of qqc2-desktop-style 6.22): an address is taken for
 * a file of the current directory.
 *
 * Starting with Flathub added, KMines not installed (the catalogs of Mageia
 * and of Flathub both have it): the script opens its page, which shows the
 * source Flathub. Expected, and checked by the script (code 1 otherwise): the icon
 * of that source is an address; the button of the source is there; what it
 * gives its style to draw is a name of the theme, never an address. The
 * script then has the button drawn (there is no screen on the bench, so
 * nothing draws it otherwise): tools/check-real.sh fails if the log has the
 * line of qt.svg. Lines start with "source-button:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property string application: "appstream://org.kde.kmines"
    readonly property Item page: appRoot?.pageStack.currentItem ?? null

    function findItem(item: Item, accept: var): Item {
        if (!item) {
            return null;
        }
        if (accept(item)) {
            return item;
        }
        for (const child of item.children) {
            const found = findItem(child, accept);
            if (found) {
                return found;
            }
        }
        return null;
    }

    // The button that says "From Flathub": a button of the page whose text is that sentence
    function sourceButton(resource: var): Item {
        const text = i18nc("@item:inlistbox %1 is the name of an app source e.g. \"Flathub\" or \"Ubuntu\"", "From %1", resource.displayOrigin);
        return root.findItem(root.page, item => item.visible && item.text === text && item.icon !== undefined && item.down !== undefined);
    }

    Verdict {
        id: verdict
        tag: "source-button:"
    }

    // The backends need a moment: PackageKit loads the catalog
    Timer {
        interval: 20000
        running: true
        onTriggered: {
            app.openApplication(root.application);
            afterPage.start();
        }
    }

    Timer {
        id: afterPage
        interval: 1000
        repeat: true
        property int waited: 0
        onTriggered: {
            const resource = root.page?.application;
            const button = resource ? root.sourceButton(resource) : null;
            // The second source comes a moment after the first
            if ((!resource || !button) && ++waited < 120) {
                return;
            }
            // Flathub was added a moment before the program started: on a slow build its
            // catalog is not read yet when the page opens, and the page then shows Mageia. Seen
            // in CI on 16 Dec. (job "sanitizers", commit ae83b694c). The application is opened
            // again every 10 seconds until Flathub answers, for two minutes at most.
            if (resource && !resource.displayOrigin.startsWith("Flathub") && ++waited < 120) {
                if (waited % 10 === 0) {
                    console.log("source-button: after", waited, "s the page shows", resource.displayOrigin, "- Flathub has not answered yet, opening the application again");
                    app.openApplication(root.application);
                }
                return;
            }
            stop();
            const sourceIcon = resource?.sourceIcon ?? "";
            console.log("source-button: page of", resource?.name, "- source:", resource?.displayOrigin, "- icon of the source:", sourceIcon);
            verdict.check((resource?.displayOrigin ?? "").startsWith("Flathub"), `the page shows the source Flathub: "${resource?.displayOrigin ?? ""}"`);
            verdict.check(sourceIcon.includes("/"), `the icon of that source is an address: "${sourceIcon}"`);
            if (!verdict.check(button !== null, "the page has the button that says where the application comes from")) {
                verdict.end();
                return;
            }
            const name = button.icon.name;
            const address = button.icon.source.toString();
            console.log("source-button: the button gives its style the name", JSON.stringify(name), "and the address", JSON.stringify(address));
            verdict.check(address === "" && !name.includes("/"),
                          `the button gives its style no address to draw: name "${name}", address "${address}"`);
            verdict.check(name.length > 0, `it has an icon of the theme: "${name}"`);
            // No screen here: have it drawn, as a screen would
            const grabbed = button.grabToImage(result => {
                console.log("source-button: the button was drawn:", result.url.toString().length > 0);
                verdict.end();
            });
            if (!verdict.check(grabbed, "the button can be drawn")) {
                verdict.end();
            }
        }
    }
}
