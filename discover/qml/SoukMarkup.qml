/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma Singleton

import QtQuick
import org.kde.kirigami as Kirigami

/*
 * Long texts that come from outside the program and are rich on purpose: the
 * description of an application (SoukDescription.qml, lot 14) and the list of
 * changes of an update (SoukUpdatesPage.qml and "What's New",
 * SoukWhatsNew.qml, lot 17). For a name or a summary, which are not
 * rich text: SoukText.qml.
 *
 * Who writes them: the catalogue of a distribution or of a Flatpak remote (a
 * user can add a remote) and the packager of an RPM. A few elements are kept,
 * each with room under it and between its lines. Nothing else is: no picture
 * (a rich text of Qt would download it as soon as it is shown), no table, no
 * style, no script, no attribute; of a link only a web address. Of an element
 * that is left out the text stays. At most maximumLength characters of a
 * description are read, maximumChangelogLength of a list of changes (the one
 * of a system update holds the notes of every package).
 *
 * Checked by the keyboard paths "Application page: the icon is in the middle
 * of the banner…" and "The changelog of an update…" of
 * tools/tests/interactions.qml.
 */
QtObject {
    readonly property int maximumLength: 20000
    readonly property int maximumChangelogLength: 200000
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
        const blocks = ["p", "div", "blockquote", "pre"];
        const dropped = ["script", "style"];
        let output = "";
        let skipping = "";
        let position = 0;
        const tag = /<(\/?)([a-zA-Z][a-zA-Z0-9]*)((?:[\s\/][^<>]*)?)>/g;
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
            } else if (blocks.includes(name)) {
                output += closing ? "</p>" : paragraph("").replace("</p>", "");
            } else if (name === "ul" || name === "ol") {
                output += closing ? `</${name}>` : listStart(name === "ol");
            } else if (name === "li") {
                output += closing ? "</li>" : item("");
            } else if (/^h[1-6]$/.test(name)) {
                // "What's new" of AppStream: the version, then its notes
                output += closing ? "</b></p>" : paragraph("").replace("</p>", "<b>");
            } else if (name === "br") {
                output += "<br>";
            } else if (inline.includes(name)) {
                output += `<${closing ? "/" : ""}${name}>`;
            } else if (name === "a") {
                const address = closing ? null : match[3].match(/\shref\s*=\s*["'](https?:\/\/[^"'<>\s]+)["']/i);
                output += closing ? "</a>" : (address ? `<a href="${address[1]}">` : "<a>");
            }
            // anything else (pictures, tables…): the element is left out, its text stays
        }
        if (skipping === "") {
            output += text_(text.slice(position));
        }
        return output;
    }

    function description(raw: string): string {
        const text = raw.slice(0, maximumLength).trim();
        if (text.length === 0) {
            return "";
        }
        return /<\s*\/?\s*(p|ul|ol|li|br|em|code)\b/i.test(text) ? fromMarkup(text) : fromPlainText(text);
    }

    // The changes of an update: the backends give markup (AppStreamUtils::changelogToHtml(), the
    // notes of PackageKit made into HTML), a few give plain text
    function changelog(raw: string): string {
        const text = raw.slice(0, maximumChangelogLength).trim();
        if (text.length === 0) {
            return "";
        }
        return /<\s*\/?\s*[a-z][a-z0-9]*[^<>]*>/i.test(text) ? fromMarkup(text) : fromPlainText(text);
    }

    // Whether a text made by this file has something to read: not tags, blanks and hard spaces
    // alone ("<br>", which the notes of KMines are)
    function hasText(markup: string): bool {
        return /\S/.test(markup.replace(/<[^>]*>/g, "").replace(/&(nbsp|#160|#xa0);/gi, " "));
    }
}
