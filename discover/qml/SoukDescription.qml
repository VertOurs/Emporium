/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.kirigami as Kirigami

/*
 * The description of an application, as text one can read (lot 14, point 9).
 * Owner's request of 2026-12-10: "under the screenshots the text looks like
 * old HTML without formatting".
 *
 * What a description is:
 *   - for an application with AppStream metadata, the markup of its
 *     <description>: paragraphs, lists, emphasis and code (<p>, <ul>, <ol>,
 *     <li>, <em>, <code>), which Discover gave to a rich text as it is: no
 *     room between the lines, the paragraphs and the items;
 *   - for a package without metadata, the plain text of the package, cut by
 *     hand at 72 columns; as rich text its line breaks were lost and the
 *     paragraphs made one block.
 *
 * format() makes of both a rich text with the same few elements, each with
 * room under it and between its lines, and leaves the rest out: SoukMarkup.qml
 * does it (since lot 17, which also uses it for the changelog of an update).
 * The keyboard path "Application page: the icon is in the middle of the
 * banner…" gives it markup, plain text and bad input.
 */
Kirigami.SelectableLabel {
    id: root

    // The description as the source gives it
    property string description: ""

    // Whether a description is written in English (lot 14, point 11): the page of an installed
    // application then shows, above it, the comment of its desktop file in the language of the
    // session, when there is one. AppStream gives a text in the language of the session or, when
    // the publisher did not translate it, in English, and does not say which it gave: the most
    // common words of English are counted. At least 12 words are needed to tell, and one word in
    // twelve must be one of them (a third are in plain English, none in French or German).
    readonly property list<string> englishWords: ["the", "and", "of", "to", "is", "for", "with", "your", "you", "that", "it", "are", "this", "can", "be", "from", "which", "has", "have", "will"]

    function looksEnglish(raw: string): bool {
        const words = raw.slice(0, SoukMarkup.maximumLength).replace(/<[^>]*>/g, " ").toLowerCase().split(/[^a-zà-öø-ÿœ']+/).filter(word => word.length > 0);
        if (words.length < 12) {
            return false;
        }
        const english = words.filter(word => englishWords.includes(word)).length;
        return english * 12 >= words.length;
    }

    function format(raw: string): string {
        return SoukMarkup.description(raw);
    }

    textFormat: TextEdit.RichText
    wrapMode: TextEdit.WordWrap
    text: format(description)
    onLinkActivated: link => Qt.openUrlExternally(link)
}
