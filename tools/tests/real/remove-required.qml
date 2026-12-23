/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real backends, never run by tools/check.sh.
 * Nothing is removed when the program does what it must.
 *
 *   emporium --test tools/tests/real/remove-required.qml --backends packagekit-backend
 *
 * Lot 16, point 3 (V1 audit, V1-CPP-12). With Konsole and Yakuake installed
 * as RPMs: Yakuake requires Konsole. PackageKit 1.3.5 (dnf5) never removes
 * the packages that depend on the one it is asked to remove: the removal of
 * Konsole asked the password, then failed with "Transaction failed: " and
 * no reason.
 *
 * The script opens the page of Konsole and presses "Remove". Expected: a
 * dialog says that Konsole cannot be removed and that Yakuake needs it
 * (named as the application, or by its package name, "yakuake", when the
 * backend does not know the application yet), in plain text; the task is over; Konsole is still installed; the window
 * "Update Issue" did not open. tools/check-real.sh checks that polkit was
 * asked nothing (no password) and that rpm still has both packages. Lines
 * start with "remove-required:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    // Looked up again at each tick, never kept (lot 17, point 5)
    property Item control: null
    function currentControl(): Item {
        return root.findItem(root.page, item => item.cancelAction !== undefined && item.listener !== undefined && item.application);
    }
    property int stage: 0
    property int waited: 0
    property double startedAt: 0
    property var messages: []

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

    function say(text: string): void {
        console.log("remove-required:", ((Date.now() - startedAt) / 1000).toFixed(2), text);
    }

    Verdict {
        id: verdict
        tag: "remove-required:"
    }

    // The messages of the window "Update Issue": none is expected
    Instantiator {
        model: Discover.TransactionModel
        delegate: Connections {
            required property Discover.Transaction transaction
            target: transaction
            function onPassiveMessage(message) {
                root.messages.push(message);
            }
        }
    }

    Timer {
        interval: 5000
        running: true
        onTriggered: {
            root.startedAt = Date.now();
            app.openApplication("appstream://org.kde.konsole.desktop");
            tick.start();
        }
    }

    Timer {
        id: tick

        interval: 100
        repeat: true
        onTriggered: {
            root.waited++;
            if (root.waited > 10 * 240) {
                root.say("GIVING UP after 4 minutes at stage " + root.stage);
                verdict.check(false, "the dialog came within 4 minutes (stopped at stage " + root.stage + ")");
                stop();
                verdict.end();
                return;
            }
            if (root.stage > 0) {
                root.control = root.currentControl();
                if (!root.control) {
                    return;
                }
            }
            switch (root.stage) {
            case 0: {
                const button = root.findItem(root.page, item => item.objectName === "installOrRemoveButton");
                if (!button || !button.enabled || !button.visible || !button.parent.application.isInstalled) {
                    return;
                }
                root.control = button.parent;
                root.say(`page of ${root.control.application.name} (${root.control.application.displayOrigin}), installed: ${root.control.application.isInstalled}; pressing "${button.text}"`);
                verdict.check(root.control.application.name === "Konsole", `the page is the one of Konsole: "${root.control.application.name}"`);
                root.stage = 1;
                root.control.click();
                return;
            }
            case 1: {
                const explanation = root.findItem(root.appRoot.overlay, item => item.objectName === "refusedExplanation" && item.visible);
                if (!explanation) {
                    return;
                }
                root.say("the dialog says: " + explanation.text);
                // "Yakuake" when the catalogue already gave the backend that application, its
                // package name "yakuake" otherwise (seen right after the package was installed)
                verdict.check(explanation.text.includes("Konsole") && explanation.text.toLowerCase().includes("yakuake"),
                              `the dialog names Konsole and what requires it, Yakuake: "${explanation.text}"`);
                verdict.check(explanation.textFormat === Text.PlainText, "in plain text");
                root.stage = 2;
                root.waited = 0;
                return;
            }
            case 2: {
                // A moment more: a task that went on would be at work by now
                if (root.waited < 50) {
                    return;
                }
                verdict.check(!root.control.listener.isActive, "the task is over");
                verdict.check(root.control.application.isInstalled, "Konsole is still installed");
                verdict.check(root.messages.length === 0, "the window \"Update Issue\" got no message: " + root.messages.join(" | "));
                stop();
                verdict.end();
                return;
            }
            }
        }
    }
}
