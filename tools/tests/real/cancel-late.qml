/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

/*
 * For a test bench with the real backends (a mageia:10 container), never run
 * by tools/check.sh: this script really installs or removes a package.
 *
 *   emporium --test tools/tests/real/cancel-late.qml --backends packagekit-backend
 *
 * It opens the page of the application below, presses its Install or Remove
 * button (whichever the page shows), and once the package manager is at work
 * (progress at 50 % or more: PackageKit's status is "install" or "remove")
 * it presses Cancel if Cancel is on. The log says what the button was, and
 * at the end whether the application is installed and whether the task was
 * reported as cancelled. Lines start with "cancel-late:".
 *
 * With EMPORIUM_TRUST_ALLOW_CANCEL=1 in the environment Cancel follows
 * PackageKit's allow-cancel alone, as in Discover (CancelOutcome.h): on the
 * dnf5 backend the button is then on and the script presses it.
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    // The application to install or remove: any AppStream identifier of the catalog
    readonly property string application: "appstream://org.kde.kmines"

    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    // The InstallApplicationButton of the page: a loader, with "listener" and "cancelAction"
    property Item control: null
    property int stage: 0
    property double startedAt: 0
    property bool pressed: false
    property bool cancelledSeen: false
    property string lastLine: ""
    property int waited: 0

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
        console.log("cancel-late:", ((Date.now() - startedAt) / 1000).toFixed(2), text);
    }

    Connections {
        target: root.control?.listener ?? null
        function onCancelled() {
            root.cancelledSeen = true;
            root.say("the task was reported as CANCELLED");
        }
    }

    Timer {
        interval: 5000
        running: true
        onTriggered: {
            root.startedAt = Date.now();
            app.openApplication(root.application);
            tick.start();
        }
    }

    Timer {
        id: tick

        interval: 50
        repeat: true
        onTriggered: {
            root.waited++;
            if (root.waited > 20 * 240) {
                root.say("GIVING UP after 4 minutes at stage " + root.stage);
                Qt.quit();
                return;
            }
            switch (root.stage) {
            case 0: {
                const button = root.findItem(root.page, item => item.objectName === "installOrRemoveButton");
                if (!button || !button.enabled || !button.visible) {
                    return;
                }
                root.control = button.parent;
                root.say(`page of ${root.control.application.name} (${root.control.application.displayOrigin}), installed: ${root.control.application.isInstalled}; pressing "${button.text}"`);
                root.control.click();
                root.stage = 1;
                return;
            }
            case 1: {
                const listener = root.control.listener;
                const line = `active: ${listener.isActive}, Cancel ${root.control.cancelAction.enabled ? "on" : "off"}, progress ${listener.progress} %, "${listener.statusText}"`;
                if (line !== root.lastLine) {
                    root.lastLine = line;
                    root.say(line);
                }
                if (!root.pressed && listener.isActive && listener.progress >= 50) {
                    root.pressed = true;
                    if (root.control.cancelAction.enabled) {
                        root.say("the package manager is at work and Cancel is on: pressing Cancel");
                        root.control.cancelAction.trigger();
                    } else {
                        root.say("the package manager is at work and Cancel is off: nothing to press");
                    }
                }
                if (!listener.isActive && root.lastLine.startsWith("active: false") && root.pressed) {
                    root.stage = 2;
                    end.start();
                }
                return;
            }
            }
        }
    }

    Timer {
        id: end

        // The state of the package is asked again to PackageKit after the task
        interval: 5000
        onTriggered: {
            root.say(`END: installed: ${root.control.application.isInstalled}, reported as cancelled: ${root.cancelledSeen}`);
            Qt.quit();
        }
    }
}
