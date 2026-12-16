/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

/*
 * A line of a card of the Sources pages that says a repository is being
 * added, with a sign of work (lot 14, point 1).
 *
 * Owner's acceptance test of 2026-12-16: a repository added with "Add
 * Source…" of the simple Sources page "only showed after a restart". The
 * Flatpak backend of Discover gives a new remote its line once the catalog
 * of the remote is downloaded (FlatpakBackend::loadRemote(), then
 * integrateRemote()): 1 to 3 seconds on the bench, as long as the download
 * takes elsewhere, and nothing on the page said that anything was going on.
 * The line of Flathub has said so since lot 12; this is the same for any
 * other repository.
 *
 * start(address) is called when the backend accepted an address
 * (SoukAddFlatpakRepoDialog.qml). The line shows until the backend lists one
 * more source, says something (a failure is told as a message), or three
 * minutes have passed, as for Flathub. Nothing is asked from the backend:
 * the line only watches Discover.SourcesModel.
 *
 * The name shown is the one the backend will give the remote: the name of
 * the file without ".flatpakrepo" (FlatpakBackend::addSourceFromFlatpakRepo()).
 * The address is typed by the user; only its last part is shown, as text.
 */
FormCard.AbstractFormDelegate {
    id: row

    // The backend whose sources the card lists
    required property Discover.AbstractSourcesBackend backend

    // The name of the repository being added; "" when none
    property string pendingName: ""
    readonly property bool pending: pendingName.length > 0
    property int sourcesAtStart: 0

    function nameOf(address: string): string {
        const last = address.replace(/[?#].*$/, "").replace(/\/+$/, "").split("/").pop() ?? "";
        let name = last;
        try {
            name = decodeURIComponent(last);
        } catch (error) {
            // not an encoded address: shown as typed
        }
        return name.replace(/\.flatpakrepo$/i, "").slice(0, 64);
    }

    // How many sources the backend lists, and whether one has this name
    function count(name: string): var {
        const model = Discover.SourcesModel;
        let sources = 0;
        let named = false;
        for (let line = 0; line < model.rowCount(); line++) {
            const index = model.index(line, 0);
            const id = model.data(index, Discover.AbstractSourcesBackend.IdRole) ?? "";
            if (id.length > 0 && model.data(index, Discover.SourcesModel.SourcesBackend) === row.backend) {
                sources++;
                named = named || id === name;
            }
        }
        return { sources, named };
    }

    function start(address: string): void {
        const name = nameOf(address);
        const now = count(name);
        if (name.length === 0 || now.named) {
            // Nothing to wait for: the backend leaves a repository it already has as it is
            console.info("SoukAddingSourceRow:", name.length === 0 ? "no name in the address" : name + " is already in the list", "- no line");
            return;
        }
        console.info("SoukAddingSourceRow: adding", name, "- the line shows until the backend lists it");
        sourcesAtStart = now.sources;
        pendingName = name;
        timeout.restart();
    }

    function end(why: string): void {
        if (pending) {
            console.info("SoukAddingSourceRow: adding", pendingName, "is over:", why);
            timeout.stop();
            pendingName = "";
        }
    }

    function check(): void {
        if (pending && count(pendingName).sources > sourcesAtStart) {
            end("the backend lists one more source");
        }
    }

    visible: pending
    text: i18ndc("emporium", "@info shown while a Flatpak repository is being added, %1 is its name, e.g. flathub-beta", "Adding %1…", pendingName)

    // A piece of information, not a button
    background: null
    hoverEnabled: false
    focusPolicy: Qt.NoFocus
    Accessible.role: Accessible.StaticText
    Accessible.name: text
    Accessible.description: description.text

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing

        RowLayout {
            objectName: "busySign"
            visible: row.pending

            QQC2.BusyIndicator {
                implicitWidth: Kirigami.Units.iconSizes.smallMedium
                implicitHeight: Kirigami.Units.iconSizes.smallMedium
                running: row.pending
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            QQC2.Label {
                Layout.fillWidth: true
                text: row.text
                textFormat: Text.PlainText
                elide: Text.ElideRight
                Accessible.ignored: true
            }
            QQC2.Label {
                id: description

                Layout.fillWidth: true
                text: i18ndc("emporium", "@info shown while a Flatpak repository is being added", "The list of its applications is being downloaded.")
                wrapMode: Text.Wrap
                color: Kirigami.Theme.disabledTextColor
                Accessible.ignored: true
            }
        }
    }

    Connections {
        target: Discover.SourcesModel
        enabled: row.pending
        function onRowsInserted() {
            row.check();
        }
    }

    // A failure to add a source is told by the backend of the applications, as a message
    Connections {
        target: Discover.ResourcesModel
        enabled: row.pending
        function onPassiveMessage(message) {
            row.end("the backend said: " + message);
        }
    }

    Timer {
        id: timeout
        interval: 180000
        onTriggered: row.end("no answer after three minutes")
    }
}
