/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma Singleton

import QtQml

/*
 * Texts that come from outside the program, before they are shown.
 *
 * Who writes them: the name, the summary, the author, the version and the
 * licenses of an application come from a catalogue (Flathub, a Flatpak
 * repository the user added, a mirror of the distribution), written by
 * whoever publishes there; the name and the description of a source come
 * from the repository itself. None of them is rich text.
 *
 * A Qt Quick label guesses its format by default (Text.AutoText): a text
 * that holds a tag is then read as rich text, and an image it names
 * (<img src="…">) is fetched from the network, without a click. So:
 *
 *   - a label of Emporium that shows such a text says
 *     "textFormat: Text.PlainText" and gets the text as it is;
 *   - where the label belongs to a component that does not let its format
 *     be set (Kirigami.PlaceholderMessage, the delegates of FormCard, a
 *     menu item), the text goes through inAutoText();
 *   - where the text enters a text that is rich on purpose (an inline
 *     message, a dialog with links), it goes through escaped().
 *
 * The keyboard path "A name and a summary that hold a tag…" of
 * tools/tests/interactions.qml checks it with a name that holds a tag.
 */
QtObject {
    // No text of a catalogue is longer than this on screen
    readonly property int maximumLength: 2000

    // For a text that is rich on purpose: the outside text is shown letter for letter
    function escaped(text: string): string {
        return text.substring(0, maximumLength).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
    }

    // For a label that guesses its format and cannot be told otherwise. Without a "<" the
    // text cannot hold a tag and stays as it is. With one, the "<" are written as entities:
    // the label then either reads the text as rich text and shows "<" (the entity makes it
    // guess so), or shows the entity itself; in both cases no tag is left.
    function inAutoText(text: string): string {
        const cut = text.substring(0, maximumLength);
        return cut.indexOf("<") < 0 ? cut : cut.replace(/&/g, "&amp;").replace(/</g, "&lt;");
    }
}
