/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtTest

/*
 * Gesture 2 of "Point 8 of the quality lot" (docs/internal/STATE.md; lot 13,
 * point 1): start the installation of KMines; while the password window is
 * open, the Cancel button of Emporium is grey and a click on it does nothing
 * (before lot 13 that click made packagekitd crash). The password window is
 * then closed with Escape, as with its own "Cancel": nothing is installed and
 * the Install button is back. Starting state: KMines not installed, no
 * Flathub. The host checks after the scenario that packagekitd did not stop
 * on its assertion "emitted_finished" and that nothing crashed.
 *
 * The click is a real mouse event sent to the window of Emporium (TestEvent),
 * in the middle of the Cancel button; a click by a person goes through the
 * compositor first, which a script cannot do.
 *
 *   tools/vm-acceptance.sh password-cancel      in the VM
 *   tools/check-real.sh vm-password-cancel      on the bench
 */
VmScenario {
    id: root

    Item {
        // Inside the window, so that the events go to it
        parent: root.appRoot?.contentItem ?? null

        TestEvent {
            id: events
        }
    }

    function start(ok: bool): void {
        if (!root.check(ok, "the page of KMines opens with its Install button")) {
            root.end();
            return;
        }
        root.check(!root.installControl().application.isInstalled, "KMines is absent at the start");
        root.say(`pressing "${root.installControl().action.text}"`);
        root.installControl().click();
        root.password("wait", word => root.whileOpen(word));
    }

    function whileOpen(word: string): void {
        if (!root.check(word === "open", `a password window is open: ${word}`)) {
            root.end();
            return;
        }
        const cancel = root.findItem(root.installControl(), item => item.objectName === "cancelTransactionButton");
        root.check(root.installControl()?.isActive === true, "the installation is waiting for the password");
        root.check(root.installControl()?.cancelAction.enabled === false, "while the window is open, Cancel of Emporium is grey (off)");
        if (root.check(cancel !== null && cancel.visible, "the Cancel button of Emporium shows")) {
            root.check(!cancel.enabled, "the Cancel button itself is off");
            const ok = events.mouseClick(cancel, cancel.width / 2, cancel.height / 2, Qt.LeftButton, Qt.NoModifier, -1);
            root.say(`a click in the middle of Cancel: ${ok ? "sent" : "NOT sent"}`);
        }
        // A click that does nothing: the installation still waits, and Cancel was not asked
        root.waitFor(() => root.installControl()?.isActive === false || root.installControl()?.cancelAction.asked === true, 2, "something happened after the click on Cancel", happened => {
            root.check(!happened && root.installControl()?.isActive === true, "the click on the grey Cancel did nothing: the installation still waits for the password");
            root.shot("cancel-grey", () => {
                root.password("cancel", closed => {
                    root.check(closed === "cancelled", `the password window was closed with Escape: ${closed}`);
                    root.waitFor(() => root.installControl()?.isActive === false, 120, "the installation is over", over => root.after(over));
                });
            });
        });
    }

    function after(over: bool): void {
        root.check(over, "the installation stops once the password window is closed");
        root.waitFor(() => {
            const button = root.findItem(root.page, item => item.objectName === "installOrRemoveButton" && item.visible && item.enabled);
            return button !== null && root.installControl()?.application.isInstalled === false;
        }, 30, "the Install button is back", back => {
            root.check(back, "nothing is installed and the Install button is back");
            root.shot("after-cancel", () => root.end());
        });
    }

    onBegin: {
        root.windows(1, 1);
        app.openApplication("appstream://org.kde.kmines");
        root.waitFor(() => {
            const button = root.findItem(root.page, item => item.objectName === "installOrRemoveButton" && item.visible && item.enabled);
            return button !== null && root.installControl() !== null;
        }, 120, "the page of KMines has its Install button", ok => root.start(ok));
    }
}
