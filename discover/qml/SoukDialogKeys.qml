/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

/*
 * The keyboard in the dialogs and the sheets of the window (lot 22, part A),
 * for all of them at once: none of them is changed for it.
 *
 * 1. Return and Enter press the button that has the keyboard focus. A button
 *    of Qt Quick Controls only listens to Space, and a dialog is where one
 *    expects Return to answer. The keys are listened to on the item of the
 *    dialog, the child of the overlay of the window that holds the focus: a
 *    Shortcut of the window is off while a modal dialog is open, and the
 *    overlay itself comes after the dialog, which takes every key. They get
 *    there only when nothing inside the dialog took them, so that a text
 *    field, a list, a radio button or a menu keeps what it does with them.
 *    - Only a plain button (T.Button: a button of a dialog, a tool button) is
 *      pressed. "Cancel" with the focus cancels: the key presses what has the
 *      focus and never the default button.
 *    - A key that is held down (auto-repeat) presses nothing: the press that
 *      opened the dialog must not answer it as well.
 *    - A button that is off does nothing.
 *
 * 2. When the dialog closes, the keyboard focus goes back to what had it
 *    before the dialog took it, which is what opened it, with its focus frame
 *    when the keyboard is in use. Qt Quick gave it back without the frame, or
 *    to the content of the window, from where Tab went on at the search
 *    field. When that item is gone, hidden or off (the Remove button that a
 *    task replaced by its progress), the focus goes to the page, which gives
 *    it to what it kept in focus. When the page changed while the dialog was
 *    open (an entry of the menu), nothing is done: the new page has already
 *    placed the focus.
 *
 * 3. "byKeyboard" says whether the user last moved the focus with the
 *    keyboard (Tab, Shift+Tab, a shortcut) rather than with the mouse. A
 *    control says why it got the focus (focusReason); a focus that the
 *    program moved (a dialog that opens, a button that replaces another one)
 *    changes nothing. It decides the frame above, and whether a list that
 *    gets the focus chooses its first row (part B1, ApplicationsListPage.qml).
 *
 * One dialog at a time is listened to, the one with the focus, and only
 * guarded references to items are kept: a dialog that is destroyed leaves
 * nothing here.
 */
QtObject {
    id: root

    required property Kirigami.ApplicationWindow appWindow

    // The item of the dialog that has the keyboard focus, null when the focus is in the window
    property Item dialogItem: null
    // What had the focus in the window before a dialog took it, and on which page
    property Item opener: null
    property Item openerPage: null
    // Whether the user last moved the focus with the keyboard
    property bool byKeyboard: false
    // A dialog lost the focus: its item until it is closed, and whether the focus is still to
    // be given back
    property Item closingItem: null
    property bool returning: false

    // The child of the overlay an item is in: the item of its dialog, sheet or menu
    function dialogItemOf(item: Item): Item {
        const overlay = root.appWindow.overlay;
        for (let ancestor = item; ancestor; ancestor = ancestor.parent) {
            if (ancestor.parent === overlay) {
                return ancestor;
            }
        }
        return null;
    }

    function listenTo(item: Item): void {
        if (item === root.dialogItem) {
            return;
        }
        if (root.dialogItem) {
            root.dialogItem.Keys.returnPressed.disconnect(root.press);
            root.dialogItem.Keys.enterPressed.disconnect(root.press);
        }
        root.dialogItem = item;
        if (item) {
            item.Keys.returnPressed.connect(root.press);
            item.Keys.enterPressed.connect(root.press);
        }
    }

    // Return or Enter that nothing in the dialog took
    function press(event: var): void {
        const button = root.appWindow.activeFocusItem as T.Button;
        if (!button) {
            event.accepted = false;
            return;
        }
        event.accepted = true;
        if (!event.isAutoRepeat && button.enabled) {
            button.click();
        }
    }

    function usable(item: Item): bool {
        if (!item || !item.visible || !item.enabled) {
            return false;
        }
        // Still in the window
        for (let ancestor = item; ancestor; ancestor = ancestor.parent) {
            if (!ancestor.visible) {
                return false;
            }
            if (ancestor === root.appWindow.contentItem || ancestor === root.appWindow.header || ancestor === root.appWindow.footer) {
                return true;
            }
        }
        return false;
    }

    function stopReturning(): void {
        if (root.closingItem) {
            root.closingItem.visibleChanged.disconnect(root.closed);
        }
        root.closingItem = null;
        root.returning = false;
        giveUp.stop();
    }

    // The dialog that lost the focus is closed (Qt Quick hides its item at the end of its
    // closing animation, then places the focus itself): after that
    function closed(): void {
        if (root.returning && !(root.closingItem?.visible ?? false)) {
            Qt.callLater(root.giveFocusBack);
        }
    }

    function giveFocusBack(): void {
        if (!root.returning) {
            return;
        }
        root.stopReturning();
        const target = root.opener;
        const page = root.appWindow.pageStack.currentItem;
        if (root.dialogItemOf(root.appWindow.activeFocusItem) !== null || page !== root.openerPage) {
            // Another dialog has the keyboard, or the page changed and placed the focus
            return;
        }
        const reason = root.byKeyboard ? Qt.TabFocusReason : Qt.PopupFocusReason;
        if (root.usable(target)) {
            target.forceActiveFocus(reason);
        } else {
            // Gone, hidden or off (a button that a task replaced): what the page keeps in focus
            console.info("SoukDialogKeys: what opened the dialog is gone: the focus goes to the page");
            page?.forceActiveFocus(reason);
        }
        // An item that already had the focus, given back by Qt Quick without a frame, keeps
        // the reason it got it for
        const focused = root.appWindow.activeFocusItem as T.Control;
        if (root.byKeyboard && focused && !focused.visualFocus && root.dialogItemOf(focused) === null) {
            focused.focusReason = Qt.TabFocusReason;
        }
    }

    function focusMoved(): void {
        const focused = root.appWindow.activeFocusItem;
        // Why a control got the focus; nothing for another item, or when the program moved it
        const why = (focused as T.Control)?.focusReason;
        if (why === Qt.TabFocusReason || why === Qt.BacktabFocusReason || why === Qt.ShortcutFocusReason) {
            root.byKeyboard = true;
        } else if (why === Qt.MouseFocusReason) {
            root.byKeyboard = false;
        }
        const inside = root.dialogItemOf(focused);
        if (inside) {
            // A dialog has the keyboard (the same one, or another one that opened while the
            // first one closes: it will give the focus back in its turn)
            root.stopReturning();
            root.listenTo(inside);
            return;
        }
        if (root.dialogItem !== null) {
            root.returning = true;
            root.closingItem = root.dialogItem;
            root.listenTo(null);
            root.closingItem.visibleChanged.connect(root.closed);
            giveUp.restart();
            root.closed();
        } else if (focused && !root.returning) {
            root.opener = focused;
            root.openerPage = root.appWindow.pageStack.currentItem;
        }
    }

    readonly property Connections watch: Connections {
        target: root.appWindow

        function onActiveFocusItemChanged(): void {
            root.focusMoved();
        }
    }

    // A dialog that lost the focus without closing (none does today), or that was destroyed
    // before the end of its animation: no focus is moved long after the fact
    readonly property Timer giveUp: Timer {
        id: giveUp

        interval: 2000
        onTriggered: {
            if (root.closingItem === null) {
                root.giveFocusBack();
            } else {
                root.stopReturning();
            }
        }
    }
}
