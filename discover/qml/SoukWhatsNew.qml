/*
 *   SPDX-FileCopyrightText: 2012 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2022 Nate Graham <nate@kde.org>
 *   SPDX-FileCopyrightText: 2023 ivan tkachenko <me@ratijas.tk>
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

/*
 * "What's New" on the page of an application: what its publisher says of the
 * last version (lot 21, docs/internal/STATE.md). It takes the place of the
 * changelog section of ApplicationPage.qml (Discover v6.6.7), of which it keeps
 * the heading.
 *
 * In Discover, and here until lot 21, the section was visible when its label
 * was: an item in a hidden section is never visible, so the section never
 * showed. It now follows the text: a text without anything to read (tags and
 * blanks, "<br>" for KMines) leaves it hidden.
 *
 * Whose text it is. The page keeps the same section when it shows another
 * source of the application (the menu of the sources, an installed source).
 * The text is dropped at that moment and asked again; an answer of the source
 * that was there before is no longer listened to.
 *
 * Which text it is. changelogFetched() is also emitted when nobody here asked:
 * PackageKit answers about an update with a text of its own ("Update State:",
 * "Restart:"…), and an error there gives an empty text (PackageKitBackend.cpp,
 * PackageKitResource::updateDetail()). Taken as they are, they would replace
 * the notes or make them go away. The backends of Mageia answer
 * fetchChangelog() before it returns: only what comes during that call is
 * shown, and any other signal makes the section ask again, since the notes
 * may have changed.
 *
 * Who writes the text: whoever publishes the application, or packages it. Only
 * a few elements stay, no picture, and it is cut (SoukMarkup.changelog()).
 */
ColumnLayout {
    id: root

    // The application: Discover.AbstractResource, or an object of a test with
    // the function and the signal used here
    required property QtObject application

    // The text of the backend
    property string notes: ""
    // PackageKit puts an empty line before them (AppPackageKitResource::changelog())
    readonly property string text: SoukMarkup.changelog(notes).replace(/^(?:\s|<br>)+/, "")

    // Long notes are folded to about that many lines
    readonly property int foldedLines: 15
    readonly property real foldedHeight: foldedLines * metrics.lineSpacing * SoukMarkup.lineHeight / 100
    // A few lines more than that are shown rather than hidden behind a button
    readonly property bool tooLong: notesLabel.contentHeight > foldedHeight * 1.2
    property bool unfolded: false
    readonly property bool folded: tooLong && !unfolded

    // Whether fetchChangelog() runs, and whether it has answered the last time
    property bool asking: false
    property bool answered: false

    function ask(): void {
        if (!root.source) {
            root.notes = "";
            return;
        }
        root.answered = false;
        root.asking = true;
        root.source.fetchChangelog();
        root.asking = false;
        if (!root.answered) {
            root.notes = "";
        }
    }

    // The height to show while folded: the lines that are whole. Its arguments
    // are there so that it is computed again when they change.
    function wholeLines(limit: real, contentHeight: real, width: real): real {
        if (contentHeight <= limit) {
            return contentHeight;
        }
        const edit = notesLabel.contentItem as TextEdit;
        const top = edit.positionToRectangle(edit.positionAt(0, limit)).y;
        return top > 0 ? top : limit;
    }

    spacing: Kirigami.Units.smallSpacing
    visible: SoukMarkup.hasText(text)

    // The application whose answers are listened to. It changes here, and not by a binding, so
    // that its signal is connected before it is asked: the answer comes at once.
    property QtObject source: null
    property bool ready: false

    function follow(): void {
        root.notes = "";
        root.unfolded = false;
        root.source = root.application;
        root.ask();
    }

    onApplicationChanged: {
        if (ready) {
            follow();
        }
    }
    Component.onCompleted: {
        ready = true;
        follow();
    }

    Connections {
        target: root.source

        function onChangelogFetched(changelog: string): void {
            if (root.asking) {
                root.answered = true;
                root.notes = changelog;
            } else if (root.answered) {
                Qt.callLater(root.ask);
            }
        }
    }

    FontMetrics {
        id: metrics
        font: notesLabel.font
    }

    Kirigami.Heading {
        objectName: "applicationChangelogTitle"
        text: i18n("What's New")
        level: 2
        type: Kirigami.Heading.Type.Primary
        wrapMode: Text.Wrap
    }

    Item {
        Layout.fillWidth: true
        // As the description, above: longer lines are hard to read
        Layout.maximumWidth: Kirigami.Units.gridUnit * 44
        implicitHeight: root.folded ? root.wholeLines(root.foldedHeight, notesLabel.contentHeight, notesLabel.width) : notesLabel.implicitHeight
        clip: root.folded

        // The label of the description: its web links open outside
        SoukDescription {
            id: notesLabel

            objectName: "applicationChangelog"
            anchors {
                left: parent.left
                right: parent.right
            }
            text: root.text
        }
    }

    QQC2.Button {
        objectName: "applicationChangelogMore"
        visible: root.folded
        text: i18nc("@action:button", "See More")
        icon.name: "go-down-symbolic"
        onClicked: {
            // The button goes away: the keyboard goes on from the notes
            notesLabel.contentItem.forceActiveFocus(Qt.TabFocusReason);
            root.unfolded = true;
        }
    }
}
