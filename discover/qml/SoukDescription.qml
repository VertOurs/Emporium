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
 * room under it and between its lines. Nothing else is kept: who writes
 * this text is the catalog of a distribution or of a Flatpak remote (a user
 * can add a remote) and the packager of an RPM. So no picture (a rich text
 * of Qt would download it), no table, no style, no script, no attribute;
 * of a link only a web address. At most maximumLength characters are read.
 * The keyboard path "Application page: the icon is in the middle of the
 * banner…" gives it markup, plain text and bad input.
 */
Kirigami.SelectableLabel {
    id: root

    // The description as the source gives it
    property string description: ""

    readonly property int maximumLength: 20000
    // Room under a paragraph or a list, and under an item, in pixels; height of a line, in percent
    readonly property int blockSpacing: Kirigami.Units.largeSpacing + Kirigami.Units.smallSpacing
    readonly property int itemSpacing: Kirigami.Units.smallSpacing
    readonly property int lineHeight: 135

    function escaped(text: string): string {
        return text.replace(/&(?![a-zA-Z]+;|#[0-9]+;)/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }

    function paragraph(text: string): string {
        return `<p style="margin-top:0px; margin-bottom:${blockSpacing}px; line-height:${lineHeight}%;">${text}</p>`;
    }

    function listStart(ordered: bool): string {
        return `<${ordered ? "ol" : "ul"} style="margin-top:0px; margin-bottom:${blockSpacing}px;">`;
    }

    function item(text: string): string {
        return `<li style="margin-bottom:${itemSpacing}px; line-height:${lineHeight}%;">${text}`;
    }

    // The plain text of a package: a blank line ends a paragraph, a line that starts with a dash,
    // a star or a bullet is an item of a list, an indented line goes on with the item above
    function fromPlainText(text: string): string {
        let output = "";
        let words = [];
        let items = [];
        const endParagraph = () => {
            if (words.length > 0) {
                output += paragraph(escaped(words.join(" ")));
                words = [];
            }
        };
        const endList = () => {
            if (items.length > 0) {
                output += listStart(false) + items.map(text => item(escaped(text)) + "</li>").join("") + "</ul>";
                items = [];
            }
        };
        for (const line of text.split("\n")) {
            const bullet = line.match(/^\s*[-*•]\s+(.*)$/);
            if (line.trim().length === 0) {
                endParagraph();
                endList();
            } else if (bullet) {
                endParagraph();
                items.push(bullet[1].trim());
            } else if (items.length > 0 && /^\s/.test(line)) {
                items[items.length - 1] += " " + line.trim();
            } else {
                endList();
                words.push(line.trim());
            }
        }
        endParagraph();
        endList();
        return output;
    }

    // AppStream markup: the elements of a description, with room around them; the rest is left out
    function fromMarkup(text: string): string {
        const inline = ["em", "code", "i", "b", "strong"];
        const dropped = ["script", "style"];
        let output = "";
        let skipping = "";
        let position = 0;
        const tag = /<(\/?)([a-zA-Z][a-zA-Z0-9]*)((?:\s[^<>]*)?)>/g;
        const text_ = piece => escaped(piece.replace(/&lt;/g, "<").replace(/&gt;/g, ">"));
        for (let match = tag.exec(text); match !== null; match = tag.exec(text)) {
            if (skipping === "") {
                output += text_(text.slice(position, match.index));
            }
            position = tag.lastIndex;
            const closing = match[1] === "/";
            const name = match[2].toLowerCase();
            if (skipping !== "") {
                if (closing && name === skipping) {
                    skipping = "";
                }
            } else if (dropped.includes(name)) {
                skipping = closing ? "" : name;
            } else if (name === "p") {
                output += closing ? "</p>" : paragraph("").replace("</p>", "");
            } else if (name === "ul" || name === "ol") {
                output += closing ? `</${name}>` : listStart(name === "ol");
            } else if (name === "li") {
                output += closing ? "</li>" : item("");
            } else if (name === "br") {
                output += "<br>";
            } else if (inline.includes(name)) {
                output += `<${closing ? "/" : ""}${name}>`;
            } else if (name === "a") {
                const address = closing ? null : match[3].match(/\shref\s*=\s*"(https?:\/\/[^"<>\s]+)"/i);
                output += closing ? "</a>" : (address ? `<a href="${address[1]}">` : "<a>");
            }
            // anything else (pictures, tables, headings of a web page…): the element is left out, its text stays
        }
        if (skipping === "") {
            output += text_(text.slice(position));
        }
        return output;
    }

    // Whether a description is written in English (lot 14, point 11): the page of an installed
    // application then shows, above it, the comment of its desktop file in the language of the
    // session, when there is one. AppStream gives a text in the language of the session or, when
    // the publisher did not translate it, in English, and does not say which it gave: the most
    // common words of English are counted. At least 12 words are needed to tell, and one word in
    // twelve must be one of them (a third are in plain English, none in French or German).
    readonly property list<string> englishWords: ["the", "and", "of", "to", "is", "for", "with", "your", "you", "that", "it", "are", "this", "can", "be", "from", "which", "has", "have", "will"]

    function looksEnglish(raw: string): bool {
        const words = raw.slice(0, maximumLength).replace(/<[^>]*>/g, " ").toLowerCase().split(/[^a-zà-öø-ÿœ']+/).filter(word => word.length > 0);
        if (words.length < 12) {
            return false;
        }
        const english = words.filter(word => englishWords.includes(word)).length;
        return english * 12 >= words.length;
    }

    function format(raw: string): string {
        const text = raw.slice(0, maximumLength).trim();
        if (text.length === 0) {
            return "";
        }
        return /<\s*\/?\s*(p|ul|ol|li|br|em|code)\b/i.test(text) ? fromMarkup(text) : fromPlainText(text);
    }

    textFormat: TextEdit.RichText
    wrapMode: TextEdit.WordWrap
    text: format(description)
    onLinkActivated: link => Qt.openUrlExternally(link)
}
