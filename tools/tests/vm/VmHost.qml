/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQml.Models
import QtQuick
import org.kde.discover as Discover

/*
 * What a scenario of tools/tests/vm/ asks the host (tools/vm-acceptance.sh in
 * the VM, tools/check-real.sh on the bench) for what it cannot do from inside
 * the program. A request is one line of the log, and the scenario waits for
 * the answer:
 *
 *   vm: SHOT: <name>                 a picture of the whole screen
 *   vm: PASSWORD: wait|type|cancel   the password window: wait until it is
 *                                    open, type the password, or press Escape
 *   vm: HOST: <check>                a check only the host can make
 *
 * Four lines tell the host something, without an answer:
 *
 *   vm: WINDOWS: <min>-<max>         password windows of the gesture
 *   vm: LATE-PASSWORD: <seconds>     a window that opens this long after the
 *                                    last password typed is right too: polkit
 *                                    no longer keeps the answer
 *                                    (auth_admin_keep, docs/POLKIT.md). The
 *                                    host types the password in it and
 *                                    expects one window more. One that opens
 *                                    earlier is not asked for: closed, KO
 *   vm: JUDGE: <text>                what a person judges on the pictures
 *   vm: ERROR: <text>                an error message Emporium showed
 *
 * The error messages (first full run in the VM, 18 Dec.: the window "Update
 * Issue" of Emporium over the pages, and a scenario that still said PASS).
 * This file is the code that every scenario of tools/tests/vm/ shares
 * (VmScenario.qml has one, group-nonfree.qml too), so it watches them for
 * all: what feeds the window "Update Issue" of SoukWindow.qml
 * (ResourcesModel.passiveMessage, Transaction.passiveMessage, unableToFind
 * of the program), the error dialog of a transaction (distroErrorMessage),
 * the error page (openErrorPage) and the sheet of the Updates page
 * (ResourcesUpdatesModel.passiveMessage, SoukUpdatesPage.qml). Each one is a
 * line "vm: ERROR:" and a failed check of the verdict of the scenario
 * ("Emporium showed an error: <text>"): the scenario cannot say PASS. A
 * window already open when the script starts is found by looking at the
 * window itself. A picture asked for while such a window is open is
 * "vm: SHOT: <name> sheet": the report marks it (not for the README).
 * Nothing here closes or hides a window, nothing changes the program.
 *
 * The answer of request number n is one word in the file
 * build-vm-acceptance/ack/<n> of the tree, written by the host (the user of
 * the tree, or root on the bench; nobody else can write there). It is read
 * with an XMLHttpRequest: the program runs with QML_XHR_ALLOW_FILE_READ=1.
 * Only the first word of the first line is used, 16 characters at most.
 */
Item {
    id: host

    property double startedAt: Date.now()
    property int requests: 0
    readonly property url ackDirectory: Qt.resolvedUrl("../../../build-vm-acceptance/ack/")

    // The window of the program: the scenario that holds this host has it (set from C++)
    readonly property var appRoot: host.parent?.appRoot ?? null
    // The error messages shown, as written in the lines "vm: ERROR:"
    property var errors: []
    // The window "Update Issue" of SoukWindow.qml, once found (watchWindows())
    property var messagesSheet: null
    property int searches: 0
    // The ResourcesUpdatesModel of the Updates page, when it is the current page. Read
    // once the page is there, not bound: UpdateModel.backend has no signal of change
    // (a binding on it is a warning of Qt in the log)
    readonly property var updateModel: host.appRoot?.pageStack?.currentItem?.updateModel ?? null
    property var updatesBackend: null
    onUpdateModelChanged: host.updatesBackend = host.updateModel?.backend ?? null

    // A step that was given an answer failed with a script error
    signal failed(string what)

    function say(text: string): void {
        console.log("vm:", ((Date.now() - startedAt) / 1000).toFixed(1), text);
    }

    function guarded(step: var, argument: var): void {
        try {
            step(argument);
        } catch (error) {
            host.failed(`the step ran without a script error: ${error}`);
        }
    }

    // One request, its answer given to then(word)
    function ask(request: string, then: var): void {
        host.requests++;
        console.log("vm:", request);
        answer.createObject(host, { number: host.requests, request: request, then: then });
    }

    function shot(name: string, then: var): void {
        host.ask("SHOT: " + name + (host.errorWindowOpen() ? " sheet" : ""), then);
    }

    // --- The error messages of Emporium ---------------------------------------------

    // The text of a message on one line, without markup, 300 characters at most
    function plain(text: var): string {
        return String(text ?? "").replace(/<[^>]*>/g, " ").replace(/\s+/g, " ").trim().slice(0, 300);
    }

    function recordError(where: string, text: var): void {
        const message = `${where}: ${host.plain(text) || "(no text)"}`;
        host.errors = host.errors.concat([message]);
        console.log("vm:", "ERROR:", message);
        const verdict = host.findObject(host.parent, object => object !== host.parent && typeof object.check === "function"
                                        && typeof object.end === "function" && object.tag !== undefined, 2);
        if (verdict) {
            verdict.check(false, `Emporium showed an error: ${message}`);
        } else {
            host.say(`MISMATCH: Emporium showed an error: ${message} (the verdict of the scenario was not found)`);
        }
    }

    // findObject(start, accept, depth): the first object under start (its
    // children, and its resources, where a Popup declared in an item is kept)
    // that accept() takes; depth levels at most, 50000 objects at most
    function findObject(start: var, accept: var, depth: int): var {
        const stack = start ? [[start, 0]] : [];
        let visited = 0;
        while (stack.length > 0 && visited < 50000) {
            const [object, level] = stack.pop();
            visited++;
            try {
                if (accept(object)) {
                    return object;
                }
            } catch (error) {
                // an object that cannot be read is not the one searched
            }
            if (level >= depth) {
                continue;
            }
            for (const list of [object.children, object.resources]) {
                if (!list) {
                    continue;
                }
                for (let i = 0; i < list.length; i++) {
                    stack.push([list[i], level + 1]);
                }
            }
        }
        return null;
    }

    function topItem(): var {
        let item = host.appRoot?.contentItem ?? null;
        while (item?.parent) {
            item = item.parent;
        }
        return item;
    }

    // The sheet of the errors of the Updates page (SoukUpdatesPage.qml), when it is the current page
    function updatesSheet(): var {
        const page = host.appRoot?.pageStack?.currentItem ?? null;
        if (!page || page.updateModel === undefined) {
            return null;
        }
        return host.findObject(page, object => typeof object.errorMessage === "string" && typeof object.visible === "boolean", 40);
    }

    // Whether an error window of Emporium is open now. When the window
    // "Update Issue" was not found, one shown during the scenario counts as
    // still open: no scenario closes it.
    function errorWindowOpen(): bool {
        if (host.messagesSheet?.visible || host.updatesSheet()?.visible) {
            return true;
        }
        return host.messagesSheet === null && host.errors.length > 0;
    }

    // The texts the window "Update Issue" shows: the property "message" of its rows
    function sheetTexts(): var {
        const texts = [];
        const content = host.messagesSheet?.contentItem ?? null;
        host.findObject(content, object => {
            if (typeof object.message === "string" && object.message.length > 0) {
                texts.push(host.plain(object.message));
            }
            return false;
        }, 40);
        return texts;
    }

    function watchWindows(): void {
        if (!host.appRoot) {
            return;
        }
        if (!host.messagesSheet && host.searches < 30) {
            host.searches++;
            host.messagesSheet = host.findObject(host.topItem(), object => typeof object.showTechnicalDetails === "boolean"
                                                 && typeof object.addMessage === "function", 200);
            if (host.messagesSheet) {
                host.say(`the window "Update Issue" of Emporium is found (search ${host.searches}), open: ${host.messagesSheet.visible}`);
            } else if (host.searches === 30) {
                host.say("NOT found: the window \"Update Issue\" of Emporium (an error shown counts as open until the end)");
            }
        }
        // A window opened by a message sent before this script was there
        if (host.errors.length === 0 && host.messagesSheet?.visible) {
            const texts = host.sheetTexts();
            host.recordError("Update Issue (open before the script)", texts.length > 0 ? texts.join(" | ") : "its text was not read");
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: true
        onTriggered: host.watchWindows()
    }

    Connections {
        target: Discover.ResourcesModel
        function onPassiveMessage(message: string): void {
            host.recordError("Update Issue", message);
        }
    }

    Connections {
        target: app
        ignoreUnknownSignals: true
        function onUnableToFind(resid: string): void {
            host.recordError("Update Issue", `Unable to find resource: ${resid}`);
        }
        function onOpenErrorPage(errorMessage, errorExplanation, buttonText, buttonIcon, buttonUrl): void {
            host.recordError("Error page", `${errorMessage} ${errorExplanation}`);
        }
    }

    Connections {
        target: host.updatesBackend
        ignoreUnknownSignals: true
        function onPassiveMessage(message: string): void {
            host.recordError("Updates page", message);
        }
    }

    Instantiator {
        model: Discover.TransactionModel

        delegate: Connections {
            required property Discover.Transaction transaction

            target: transaction

            function onPassiveMessage(message: string): void {
                host.recordError("Update Issue", message);
            }
            function onDistroErrorMessage(message: string): void {
                host.recordError("Error dialog", message);
            }
        }
    }

    function password(verb: string, then: var): void {
        host.ask("PASSWORD: " + verb, then);
    }

    function hostCheck(name: string, then: var): void {
        host.ask("HOST: " + name, then);
    }

    function windows(minimum: int, maximum: int): void {
        console.log("vm:", "WINDOWS:", `${minimum}-${maximum}`);
    }

    function latePassword(seconds: int): void {
        console.log("vm:", "LATE-PASSWORD:", seconds);
    }

    function judge(text: string): void {
        console.log("vm:", "JUDGE:", text);
    }

    Component {
        id: answer

        Timer {
            id: reader

            property int number
            property string request
            property var then
            property double since: Date.now()
            property bool reading: false

            interval: 300
            repeat: true
            running: true
            onTriggered: {
                if (reader.reading) {
                    return;
                }
                // Ten minutes at most: the host waits 90 s for a password window
                if (Date.now() - reader.since > 600000) {
                    reader.stop();
                    host.say(`no answer of the host to "${reader.request}" within 10 minutes`);
                    host.guarded(reader.then, "timeout");
                    reader.destroy();
                    return;
                }
                reader.reading = true;
                const read = new XMLHttpRequest();
                read.onreadystatechange = () => {
                    if (read.readyState !== XMLHttpRequest.DONE) {
                        return;
                    }
                    reader.reading = false;
                    const word = (read.responseText ?? "").split("\n")[0].trim().slice(0, 16);
                    if (word.length === 0 || !reader.running) {
                        return;
                    }
                    reader.stop();
                    host.say(`the host answered "${word}" to "${reader.request}"`);
                    host.guarded(reader.then, word);
                    reader.destroy();
                };
                read.open("GET", host.ackDirectory + reader.number);
                read.send();
            }
        }
    }
}
