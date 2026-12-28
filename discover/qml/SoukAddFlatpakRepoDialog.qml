/*
 *   SPDX-FileCopyrightText: 2014 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

// A few of its lines come from discover/qml/AddSourceDialog.qml of KDE
// Discover, tag v6.6.7, whose licence and copyright line are the ones above.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * Advanced settings of the Sources page: add another Flatpak repository,
 * from its address or from a .flatpakrepo file (owner's request of
 * 2026-12-12, lot 12 point 13).
 *
 * It replaces AddSourceDialog.qml of Discover for the Flatpak backend. That
 * dialog has one text field ("Enter a Flatpak repository URI
 * (*.flatpakrepo):") and gives its text to the backend as it is: a file had
 * to be typed as a file:// address, and a plain path such as
 * /home/me/x.flatpakrepo was taken for a web address and failed. Kept: the
 * title, the Add and Cancel buttons, Return in the field, the same call
 * (AbstractSourcesBackend.addSource). Added: a button that opens a file
 * chooser, and a path is turned into a file address.
 *
 * Lot 22 (V1 audit, UI-17): the dialog only closes once the backend took the
 * address. In Discover, and here until then, "Add" and Return closed it
 * before the backend was asked (Dialog.accept() closes), so that the field
 * turned red in a dialog that was gone: "~/a.flatpakrepo" closed it without
 * a word, "abc" closed it and an error window opened later. When the address
 * is refused the dialog stays, the text stays in the field, the focus goes
 * back to it, and a sentence under the field says what to do, with an icon
 * and in the colour of the text (the meaning is not in a colour); a screen
 * reader is told. The sentence goes as soon as one types. Which addresses are
 * refused is decided by the backend (FlatpakRepoAddress.h for Flatpak); here
 * only the sentence is chosen, from what was typed.
 *
 * What is typed here is typed by the user; the backend of Discover reads the
 * file or downloads the address and adds the remote (with the question about
 * its key that Flatpak asks). The host of an address typed here is contacted:
 * see docs/PRIVACY.md.
 */
Kirigami.PromptDialog {
    id: root

    required property string displayName
    required property Discover.AbstractSourcesBackend source

    // Lot 14: the backend took this address; the repository comes in the list a moment later,
    // once its catalog is downloaded (SoukAddingSourceRow.qml says so meanwhile)
    signal adding(address: string)

    // What the backend is given: an address as typed, or the file address of a path
    function addressFor(text: string): string {
        const typed = text.trim();
        if (typed.startsWith("/")) {
            return "file://" + typed.split("/").map(encodeURIComponent).join("/");
        }
        if (typed.startsWith("~/")) {
            return "";
        }
        return typed;
    }

    // Whether what was typed names a file: a path, or a file address
    function namesFile(text: string): bool {
        const typed = text.trim();
        return typed.startsWith("/") || typed.startsWith("~") || typed.toLowerCase().startsWith("file:");
    }

    // Why the last address was refused, as a sentence that says what to do; "" when none was
    property string problem: ""

    // "Add", and Return in the field. The dialog closes (accept()) only once the backend took
    // the address.
    function tryToAdd(): void {
        const address = addressFor(repository.text);
        if (address.length > 0 && source.addSource(address)) {
            console.info("SoukAddFlatpakRepoDialog: the backend took", address);
            adding(address);
            accept();
            return;
        }
        console.info("SoukAddFlatpakRepoDialog:", address.length > 0 ? "the backend refused " + address : "nothing usable was typed", "- the dialog stays open");
        problem = namesFile(repository.text)
            ? i18ndc("emporium", "@info shown under the field when the file typed cannot be used", "This file cannot be read. Type its full path, starting with /, or choose it with the button next to the field.")
            : i18ndc("emporium", "@info shown under the field when the address typed cannot be used", "This is not the address of a repository. It starts with https:// or http://.");
        repository.forceActiveFocus(Qt.TabFocusReason);
        // Qt 6.8 and later; the description of the field says it again when the field is read
        repository.Accessible.announce(problem, Accessible.Assertive);
    }

    preferredWidth: Kirigami.Units.gridUnit * 26
    title: i18n("Add New %1 Repository", displayName)
    standardButtons: QQC2.Dialog.NoButton

    onVisibleChanged: {
        if (visible) {
            repository.forceActiveFocus();
        }
    }

    onRejected: close()

    customFooterActions: [
        Kirigami.Action {
            text: i18n("Add")
            icon.name: "list-add"
            onTriggered: root.tryToAdd()
        },
        Kirigami.Action {
            text: i18n("Cancel")
            icon.name: "dialog-cancel"
            onTriggered: root.reject()
        }
    ]

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: i18ndc("emporium", "@info", "Type the address of a Flatpak repository (it ends with .flatpakrepo), or choose a .flatpakrepo file that you downloaded.")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            QQC2.TextField {
                id: repository

                objectName: "flatpakRepoAddress"
                Layout.fillWidth: true
                focus: true
                placeholderText: "https://…/….flatpakrepo"
                onAccepted: root.tryToAdd()
                onTextChanged: root.problem = ""
                Accessible.description: root.problem
            }

            QQC2.Button {
                objectName: "flatpakRepoChooseFile"
                icon.name: "document-open"
                text: i18ndc("emporium", "@action:button opens a file chooser", "Choose a File…")
                onClicked: fileDialog.open()
            }
        }

        // Lot 22: why the address was refused and what to do. An icon and the colour of the
        // text: the meaning is not in a colour.
        RowLayout {
            Layout.fillWidth: true
            visible: root.problem.length > 0
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.alignment: Qt.AlignTop
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
                source: "dialog-error"
                animated: false
            }
            QQC2.Label {
                objectName: "flatpakRepoProblem"
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: root.problem
                Accessible.role: Accessible.AlertMessage
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Kirigami.Theme.disabledTextColor
            text: i18ndc("emporium", "@info", "Only add a repository you trust: its applications are not checked by your distribution.")
        }
    }

    Dialogs.FileDialog {
        id: fileDialog

        nameFilters: [i18ndc("emporium", "@item:inlistbox kind of file, keep the pattern as it is", "Flatpak repository files (*.flatpakrepo)")]
        onAccepted: repository.text = selectedFile.toString()
    }
}
