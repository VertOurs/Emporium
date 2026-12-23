/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

/*
 * The work of cancel-late.qml, cancel-late-trusting.qml, cancel-early.qml,
 * cancel-flatpak.qml and install-flatpak.qml, which only choose the
 * application, the moment and what is expected (see cancel-late.qml).
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    // The application to install or remove: any AppStream identifier of the catalog
    property string application: "appstream://org.kde.kmines"
    // Cancel is tried once the progress reaches this percentage
    property int cancelAt: 50
    // false: the task is left to run to its end
    property bool cancel: true
    // true: Cancel is pressed as soon as it can be, before the backend is at work
    property bool cancelAtOnce: false
    // More than 0: Cancel is pressed once it has been on for that many
    // milliseconds in a row while the task is active (the simulation that
    // starts every task lasts far less). For the scenario where polkit holds
    // its answer, as a password window does: Cancel must be off all that time.
    property int cancelWhenOnFor: 0
    // Prefix of the lines printed
    property string tag: "cancel-late:"

    // What the script expects (docs/TESTING.md, "Scripts on the real backends").
    // "on" or "off": the state of the Cancel button when the script tries it; "": not checked
    property string expectedCancelButton: ""
    // true: the task ends as cancelled and changes nothing; false: it ends as
    // done (installed becomes removed, or the reverse), never as cancelled
    property bool expectedCancelled: false
    // false: whether a cancelled task is also reported as cancelled is not checked
    // (the Flatpak backend stops the task without that report)
    property bool expectedCancelReport: true
    // The source the page names, for instance "Flathub (user)"; "": not checked
    property string expectedOrigin: ""

    readonly property Item page: appRoot?.pageStack.currentItem ?? null
    // The InstallApplicationButton of the page: a loader, with "listener" and "cancelAction".
    // Looked up again at each tick (lot 17, point 5): an item kept while the page is made again
    // is destroyed, and the next line reads null (vm/maximized-remove.qml, 22 Dec.)
    property Item control: null
    function currentControl(): Item {
        return root.findItem(root.page, item => item.cancelAction !== undefined && item.listener !== undefined && item.application);
    }
    property int stage: 0
    property double startedAt: 0
    property bool pressed: false
    // Cancel was pressed because it stayed on (cancelWhenOnFor)
    property bool pressedWhileHeld: false
    property double onSince: 0
    property bool cancelledSeen: false
    property bool installedAtStart: false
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

    function pressCancel(): void {
        root.control.cancelAction.trigger();
    }

    function say(text: string): void {
        console.log(root.tag, ((Date.now() - startedAt) / 1000).toFixed(2), text);
    }

    Verdict {
        id: verdict
        tag: root.tag
    }

    Connections {
        target: root.control?.listener ?? null
        function onCancelled() {
            root.cancelledSeen = true;
            root.say("the task was reported as CANCELLED");
        }
    }

    // cancelAtOnce: the moment Cancel is on can be shorter than a tick of the timer below. Seen
    // in CI on 16 Dec. (job "coverage", commit ae83b694c): the backend logged "waiting for its
    // turn - Cancel is on" then "at work - Cancel is off" between two ticks, the script never
    // saw the button on and gave up after 4 minutes. So Cancel is pressed when the button
    // says it is on, not when the timer next looks: right after the change, not inside it
    // (pressing changes what "enabled" is bound to, a binding loop for Qt).
    Connections {
        target: root.control?.cancelAction ?? null
        function onEnabledChanged() {
            Qt.callLater(root.pressAtOnce);
        }
    }

    function pressAtOnce(): void {
        if (root.stage !== 1 || root.pressed || !root.cancelAtOnce || !root.control || !root.control.listener.isActive || !root.control.cancelAction.enabled) {
            return;
        }
        root.pressed = true;
        root.say(`the task has just started (progress ${root.control.listener.progress} %) and Cancel is on: pressing Cancel`);
        verdict.check(true, "Cancel is on when the task starts");
        root.pressCancel();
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
                verdict.check(false, "the task ended within 4 minutes (stopped at stage " + root.stage + ")");
                tick.stop();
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
                if (!button || !button.enabled || !button.visible) {
                    return;
                }
                root.control = button.parent;
                root.installedAtStart = root.control.application.isInstalled;
                root.say(`page of ${root.control.application.name} (${root.control.application.displayOrigin}), installed: ${root.control.application.isInstalled}; pressing "${button.text}"`);
                if (root.expectedOrigin.length > 0) {
                    verdict.check(root.control.application.displayOrigin === root.expectedOrigin,
                                  `the page names the source "${root.expectedOrigin}": "${root.control.application.displayOrigin}"`);
                }
                // Stage 1 first: Cancel may come on while click() runs
                root.stage = 1;
                root.control.click();
                return;
            }
            case 1: {
                const listener = root.control.listener;
                const on = root.control.cancelAction.enabled;
                const line = `active: ${listener.isActive}, Cancel ${root.control.cancelAction.enabled ? "on" : "off"}, progress ${listener.progress} %, "${listener.statusText}"`;
                if (line !== root.lastLine) {
                    root.lastLine = line;
                    root.say(line);
                }
                if (listener.isActive && on) {
                    if (root.onSince === 0) {
                        root.onSince = Date.now();
                    }
                } else {
                    root.onSince = 0;
                }
                if (root.cancelWhenOnFor > 0 && !root.pressed && root.onSince > 0 && Date.now() - root.onSince >= root.cancelWhenOnFor) {
                    root.pressed = true;
                    root.pressedWhileHeld = true;
                    root.say(`Cancel has been on for ${((Date.now() - root.onSince) / 1000).toFixed(1)} s (progress ${listener.progress} %): pressing Cancel`);
                    root.pressCancel();
                }
                // Left to run: the end is when the task has been seen at work, then stops
                if (!root.cancel && listener.isActive && listener.progress > 0) {
                    root.pressed = true;
                }
                // The button may have been on before the task was active
                root.pressAtOnce();
                if (!root.pressed && !root.cancelAtOnce && listener.isActive && listener.progress >= root.cancelAt) {
                    root.pressed = true;
                    if (root.expectedCancelButton.length > 0) {
                        verdict.check((root.expectedCancelButton === "on") === on,
                                      `at ${listener.progress} % Cancel is ${root.expectedCancelButton}: it is ${on ? "on" : "off"}`);
                    }
                    if (on) {
                        root.say(`progress at ${listener.progress} % and Cancel is on: pressing Cancel`);
                        root.pressCancel();
                    } else {
                        root.say(`progress at ${listener.progress} % and Cancel is off: nothing to press`);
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
            root.control = root.currentControl();
            if (!root.control) {
                // The page is being made again; "tick" still runs and gives up after 4 minutes
                end.start();
                return;
            }
            tick.stop();
            const installed = root.control.application.isInstalled;
            root.say(`END: installed: ${installed}, reported as cancelled: ${root.cancelledSeen}`);
            if (root.cancelWhenOnFor > 0) {
                verdict.check(!root.pressedWhileHeld,
                              `Cancel never stayed on for ${root.cancelWhenOnFor / 1000} s while polkit held its answer: ${root.pressedWhileHeld ? "it did, and was pressed" : "it did not"}`);
            }
            if (root.expectedCancelled) {
                if (root.expectedCancelReport) {
                    verdict.check(root.cancelledSeen, "the task is reported as cancelled");
                }
                verdict.check(installed === root.installedAtStart, `nothing changed: installed was ${root.installedAtStart}, is ${installed}`);
            } else {
                verdict.check(!root.cancelledSeen, "the task is not reported as cancelled");
                verdict.check(installed !== root.installedAtStart, `the work was done: installed was ${root.installedAtStart}, is ${installed}`);
            }
            verdict.end();
        }
    }
}
