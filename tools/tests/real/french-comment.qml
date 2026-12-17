/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real backends, never run by tools/check.sh. It
 * changes nothing on the system.
 *
 *   LANG=fr_FR.UTF-8 emporium --test tools/tests/real/french-comment.qml --backends packagekit-backend,flatpak-backend
 *
 * Lot 14, point 11: Firefox has no French description. Flathub has its
 * summary and description in English only (the catalog read on the bench on
 * 2026-12-16: one <description>, no xml:lang), and the RPM of Mageia 10 has
 * no AppStream metadata, so its page shows the text of Flathub (lot 13). But
 * the desktop file the RPM installs is translated:
 * /usr/share/applications/firefox.desktop has "Comment[fr]=…".
 *
 * With firefox installed as an RPM and Flathub added, in French. The script
 * opens the page of Firefox. Expected, and checked by the script (code 1
 * otherwise): the page shows the installed source, Mageia; at the top of
 * the description a line in French, which tools/check-real.sh compares with
 * the Comment[fr] of the desktop file; under it the description of the
 * publisher, unchanged, in English. Lines start with "french-comment:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property string application: "appstream://org.mozilla.firefox"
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

    Verdict {
        id: verdict
        tag: "french-comment:"
    }

    // The backends need a moment: PackageKit loads the catalog and gives Firefox its package
    Timer {
        interval: 25000
        running: true
        onTriggered: {
            app.openApplication(root.application);
            look.start();
        }
    }

    Timer {
        id: look
        interval: 1000
        repeat: true
        property int waited: 0
        onTriggered: {
            const resource = root.page?.application;
            // The page first shows the preferred source, then the installed one (lot 12)
            if ((!resource || !resource.isInstalled) && ++waited < 60) {
                return;
            }
            stop();
            verdict.check(resource?.displayOrigin === "Mageia" && resource?.isInstalled === true, `the page shows the installed source, Mageia: "${resource?.displayOrigin}"`);
            const description = root.findItem(root.page, item => item.objectName === "applicationDescription");
            // What the page was given, not what the rich text made of it (a whole document)
            const text = (description?.description ?? "").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
            console.log("french-comment: summary:", resource?.comment, "- description:", JSON.stringify(text.slice(0, 80)));
            const line = root.findItem(root.page, item => item.objectName === "translatedComment" && item.visible);
            if (verdict.check(line !== null && line.text.length > 0, "the top of the description has a line in the language of the session")) {
                console.log("french-comment: the line says:", line.text);
                verdict.check(line.mapToItem(root.page, 0, 0).y < description.mapToItem(root.page, 0, 0).y, "it is above the description of the publisher");
                verdict.check(line.text !== resource.comment, `it is not the summary of the catalog again: "${resource.comment}"`);
            }
            verdict.check(text.startsWith("When it comes to your life online"), `the description of the publisher is still there, as it is: "${text.slice(0, 40)}…"`);
            verdict.end();
        }
    }
}
