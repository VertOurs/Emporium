/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * For a test bench with the real Flatpak backend, never run by
 * tools/check.sh: this script really adds and removes a Flatpak remote.
 *
 *   emporium --test tools/tests/real/add-repo-simple-page.qml --backends flatpak-backend
 *
 * Lot 14, point 1 (owner's acceptance test of 2026-12-16): "Add Source…" of
 * the card "Flatpak" of the simple Sources page added the repository, but
 * its line only showed after Emporium was started again; the same button of
 * the advanced settings listed it at once.
 *
 * Starting with Flathub added and no remote named flathub-beta, the script
 * opens the Sources page, presses "Add Source…" of the card "Flatpak", types
 * the address below in the dialog and accepts. Expected, and checked by the
 * script (code 1 otherwise), without starting the program again: the
 * backend lists the remote, and the page shows its line, between the switch
 * of Flathub and the button "Add Source…". It then removes the remote, the
 * line goes away, and the same is done with a .flatpakrepo file (download it
 * first: curl -o /tmp/flathub-beta.flatpakrepo <the address>). The line of
 * a repository only comes once its catalog is downloaded: as soon as the
 * dialog closes, the card must show a line that says the repository is
 * being added, with a sign of work, and that line goes away when the line
 * of the repository comes. The script prints how long the backend and the
 * page took.
 *
 * Lot 22, part A4 (V1 audit, UI-17). First, while the page settles, three
 * texts the backend cannot use: a word ("abc"), a file that does not exist, a
 * path from the home directory. Expected for each: the dialog stays open with
 * the text in its field and a sentence under it, nothing is being added and
 * the backend says nothing (the dialog closed, then an error window opened or
 * the line "Adding…" stayed for three minutes). Last, an address that is well
 * written and cannot be reached (the domain "invalid" never exists, RFC
 * 6761): nothing is known of it while it is typed, so the dialog closes and
 * the line "Adding…" shows; then the backend says that it could not add the
 * source, and the line must go with that message. Both use the waits the
 * script already had: they add no time to the run.
 *
 * Lines start with "add-repo-simple:".
 */
Item {
    id: root

    // Set from C++ (DiscoverTestExecutor)
    property QtObject appRoot

    readonly property string address: "https://dl.flathub.org/beta-repo/flathub-beta.flatpakrepo"
    readonly property string file: "/tmp/flathub-beta.flatpakrepo"
    readonly property string remote: "flathub-beta"
    readonly property Item page: appRoot?.pageStack.currentItem ?? null

    property int step: 0

    function typeName(object: QtObject): string {
        return object ? object.toString().replace(/_QMLTYPE_.*|\(.*/, "") : "null";
    }

    function find(item: Item, accept: var): Item {
        if (!item) {
            return null;
        }
        if (accept(item)) {
            return item;
        }
        for (const child of item.children) {
            const found = find(child, accept);
            if (found) {
                return found;
            }
        }
        return null;
    }

    function flatpakSources(): var {
        for (const backend of Discover.SourcesModel.sources) {
            if (backend.resourcesBackend?.name === "flatpak-backend") {
                return backend;
            }
        }
        return null;
    }

    // What the Flatpak backend lists, whatever the page shows
    function remotes(): string {
        const model = Discover.SourcesModel;
        const flatpak = root.flatpakSources();
        const rows = [];
        for (let row = 0; row < model.rowCount(); row++) {
            const index = model.index(row, 0);
            const id = model.data(index, Discover.AbstractSourcesBackend.IdRole);
            if (id && model.data(index, Discover.SourcesModel.SourcesBackend) === flatpak) {
                rows.push(id);
            }
        }
        return rows.join(", ");
    }

    function known(): bool {
        return root.remotes().split(", ").includes(root.remote);
    }

    // The line of the remote on the page: there, visible, and with a height
    function line(): Item {
        return root.find(root.page, item => item.objectName === "source-" + root.remote && item.visible && item.height > 0);
    }

    function describeLine(): string {
        const any = root.find(root.page, item => item.objectName === "source-" + root.remote);
        if (!any) {
            return "no line named source-" + root.remote;
        }
        return `a line named source-${root.remote}, visible: ${any.visible}, height: ${any.height}, text: "${any.text}"`;
    }

    function add(text: string): void {
        const button = root.find(root.page, item => item.objectName === "addFlatpakRepo" && item.visible);
        if (!verdict.check(button !== null, 'the card "Flatpak" of the Sources page has the button "Add Source…"')) {
            return;
        }
        button.clicked();
        const field = root.find(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible);
        if (!verdict.check(field !== null, "the button opens the dialog that asks for an address or a file")) {
            return;
        }
        field.text = text;
        console.log("add-repo-simple: typing", text);
        root.acceptedAt = Date.now();
        root.knownAfter = -1;
        root.shownAfter = -1;
        field.accepted();
        // The line of the repository only comes once its catalog is downloaded (2 to 3 seconds
        // on the bench, as long as it takes elsewhere): until then the card must say that the
        // repository is being added, as the line of Flathub does
        const adding = root.addingLine();
        verdict.check(adding !== null && root.find(adding, item => item.objectName === "busySign" && item.visible) !== null,
                      `${text === root.file ? "file" : "address"}: as soon as the dialog closes, a line of the card says that the repository is being added, with a sign of work (${adding ? '"' + adding.text + '"' : "no such line"})`);
    }

    function addingLine(): Item {
        return root.find(root.page, item => item.objectName === "addingSource" && item.visible);
    }

    // Lot 22, part A4: texts the backend refuses, typed one after the other once the page has
    // its button. Each is looked at one second after Return (a dialog that closes takes a
    // moment to go), then "Cancel".
    readonly property var refusedTexts: ["abc", "/nowhere/a.flatpakrepo", "~/a.flatpakrepo"]
    readonly property string unreachable: "https://emporium-test.invalid/nowhere.flatpakrepo"
    property int refusedIndex: -1
    property var messages: []

    function typeRefused(): void {
        const text = root.refusedTexts[root.refusedIndex];
        const button = root.find(root.page, item => item.objectName === "addFlatpakRepo" && item.visible);
        button.clicked();
        const field = root.find(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible);
        if (!verdict.check(field !== null, `"${text}": the dialog opens`)) {
            return;
        }
        field.text = text;
        console.log("add-repo-simple: typing", text);
        field.accepted();
    }

    function checkRefused(): void {
        const text = root.refusedTexts[root.refusedIndex];
        const field = root.find(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible);
        verdict.check(field !== null, `"${text}": the dialog is still open one second after Return`);
        verdict.check(field?.text === text, `"${text}": the text is still in the field`);
        const problem = root.find(root.appRoot.overlay, item => item.objectName === "flatpakRepoProblem" && item.visible);
        verdict.check(problem !== null && problem.text.length > 0, `"${text}": a sentence under the field says what to do: ${problem?.text ?? "none"}`);
        verdict.check(root.addingLine() === null, `"${text}": no line says that a repository is being added`);
        verdict.check(root.messages.length === 0, `"${text}": the backend said nothing: ${root.messages.join(" / ")}`);
        const cancel = root.find(root.appRoot.overlay, item => item.visible && root.typeName(item).includes("Button") && (item.text ?? "").replace("&", "") === "Cancel");
        if (cancel) {
            cancel.click();
        }
    }

    // How many dialogs "Add Source…" show, one that is closing included
    function dialogsOpen(): int {
        return root.count(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible);
    }

    function count(item: Item, accept: var): int {
        if (!item) {
            return 0;
        }
        let found = accept(item) ? 1 : 0;
        for (const child of item.children) {
            found += count(child, accept);
        }
        return found;
    }

    Timer {
        id: refusedTimer

        interval: 1000
        repeat: true
        property bool typed: false
        onTriggered: {
            if (!typed) {
                if (root.find(root.page, item => item.objectName === "addFlatpakRepo" && item.visible) === null || root.dialogsOpen() > 0) {
                    // The page is not there yet, or the dialog before is still closing: the
                    // next text would be typed into it (seen on a busy bench)
                    return;
                }
                if (root.refusedIndex + 1 >= root.refusedTexts.length) {
                    root.refusedIndex = root.refusedTexts.length;
                    stop();
                    return;
                }
                root.refusedIndex++;
                root.typeRefused();
            } else {
                root.checkRefused();
            }
            typed = !typed;
        }
    }

    // When the backend lists the remote and when the page shows its line, in
    // milliseconds after the dialog was accepted (-1: not yet)
    property double acceptedAt: 0
    property int knownAfter: -1
    property int shownAfter: -1

    Timer {
        interval: 100
        running: root.acceptedAt > 0
        repeat: true
        onTriggered: {
            if (root.knownAfter < 0 && root.known()) {
                root.knownAfter = Date.now() - root.acceptedAt;
                console.log("add-repo-simple: the backend lists", root.remote, "after", root.knownAfter, "ms");
            }
            if (root.shownAfter < 0 && root.line() !== null) {
                root.shownAfter = Date.now() - root.acceptedAt;
                console.log("add-repo-simple: the page shows its line after", root.shownAfter, "ms");
            }
        }
    }

    function checkListed(how: string): void {
        verdict.check(root.known(), `${how}: the backend lists the remote ${root.remote} (${root.remotes()})`);
        const shown = root.line();
        verdict.check(shown !== null, `${how}: the Sources page shows its line without a restart (${root.describeLine()})`);
        verdict.check(root.addingLine() === null, `${how}: the line that said "being added" is gone`);
        if (shown) {
            const flathub = root.find(root.page, item => item.objectName === "flathub");
            const button = root.find(root.page, item => item.objectName === "addFlatpakRepo");
            const y = item => item.mapToItem(root.page, 0, 0).y;
            verdict.check(y(flathub) < y(shown) && y(shown) < y(button),
                          `${how}: the line is between the switch of Flathub and "Add Source…" (${y(flathub)} < ${y(shown)} < ${y(button)})`);
        }
    }

    function remove(): void {
        console.log("add-repo-simple: removing", root.remote, "->", root.flatpakSources().removeSource(root.remote));
    }

    Verdict {
        id: verdict
        tag: "add-repo-simple:"
    }

    Connections {
        target: Discover.ResourcesModel
        function onPassiveMessage(message) {
            console.log("add-repo-simple: message of the backend:", message);
            root.messages = root.messages.concat([message]);
        }
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: {
            if (refusedTimer.running) {
                // On a slow machine the texts that are refused take more than a step
                console.log("add-repo-simple: the texts that are refused are still being typed: one step more");
                return;
            }
            root.step++;
            console.log("add-repo-simple: step", root.step, "- remotes:", root.remotes(), "- page:", root.typeName(root.page));
            switch (root.step) {
            case 1:
                root.appRoot.currentTopLevel = root.appRoot.topSourcesComp;
                root.messages = [];
                refusedTimer.start();
                break;
            case 2:
                verdict.check(root.typeName(root.page) === "SoukSourcesPage", "the Sources page is open: " + root.typeName(root.page));
                verdict.check(root.refusedIndex >= root.refusedTexts.length, `the ${root.refusedTexts.length} texts that are refused were typed`);
                verdict.check(root.messages.length === 0, "the backend said nothing about them later: " + root.messages.join(" / "));
                verdict.check(root.remotes().split(", ").includes("flathub"), "Flathub is there at the start: " + root.remotes());
                verdict.check(!root.known() && root.line() === null, `at the start no remote is named ${root.remote}`);
                root.add(root.address);
                break;
            case 3:
                root.checkListed("address");
                root.remove();
                break;
            case 4:
                verdict.check(!root.known() && root.line() === null, "removing it took it off the backend and off the page: " + root.describeLine());
                root.add(root.file);
                break;
            case 5:
                root.checkListed("file");
                root.remove();
                break;
            case 6: {
                verdict.check(!root.known() && root.line() === null, "removing it took it off again: " + root.describeLine());
                root.messages = [];
                const button = root.find(root.page, item => item.objectName === "addFlatpakRepo" && item.visible);
                button.clicked();
                const field = root.find(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible);
                field.text = root.unreachable;
                console.log("add-repo-simple: typing", root.unreachable);
                field.accepted();
                verdict.check(root.addingLine() !== null, `an address that cannot be reached: the dialog closes and a line says that the repository is being added (${root.addingLine()?.text ?? "no such line"})`);
                break;
            }
            case 7:
                verdict.check(root.find(root.appRoot.overlay, item => item.objectName === "flatpakRepoAddress" && item.visible) === null, "an address that cannot be reached: the dialog is closed");
                verdict.check(root.messages.some(message => message.includes("emporium-test.invalid")), "the backend said that it could not add it: " + root.messages.join(" / "));
                verdict.check(root.addingLine() === null, "and the line that said \"being added\" went with that message");
                verdict.check(root.remotes().split(", ").every(row => !row.startsWith("nowhere")), "nothing was added: " + root.remotes());
                running = false;
                verdict.end();
                break;
            default:
                running = false;
                verdict.end();
            }
        }
    }
}
