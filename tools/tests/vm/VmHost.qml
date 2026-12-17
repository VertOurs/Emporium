/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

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
 * Two lines tell the host what to expect, without an answer:
 *
 *   vm: WINDOWS: <min>-<max>         password windows of the gesture
 *   vm: JUDGE: <text>                what a person judges on the pictures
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
        host.ask("SHOT: " + name, then);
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
