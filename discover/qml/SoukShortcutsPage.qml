/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

/*
 * "Keyboard Shortcuts" (lot 14, point 10). The shortcuts were a small window
 * with two columns of text (SoukWindow.qml, lot 7), which the owner found
 * "very spartan". This is a page in the style of Preferences: cards in the
 * middle, one per group, and the keys drawn as keys (SoukKeys.qml).
 *
 * What it lists is not written here: SoukWindow.qml builds the groups from
 * its own actions and Shortcut objects (shortcutGroups), so that a shortcut
 * that changes there changes here. The keyboard path "F5 refreshes from any
 * page…" fails when a shortcut the program declares is not on the page.
 */
FormCard.FormCardPage {
    id: page

    readonly property string name: title
    readonly property bool isHome: true
    // [{ title, rows: [{ keys, what }] }]
    readonly property var groups: applicationWindow().shortcutGroups

    title: applicationWindow().plainText(i18ndc("emporium", "@action:inmenu", "&Keyboard Shortcuts"))

    Repeater {
        model: page.groups

        delegate: ColumnLayout {
            id: group

            required property var modelData
            required property int index

            Layout.fillWidth: true
            spacing: 0

            FormCard.FormHeader {
                objectName: "shortcutGroup"
                Layout.topMargin: group.index === 0 ? Kirigami.Units.largeSpacing : 0
                title: group.modelData.title
            }

            FormCard.FormCard {
                Repeater {
                    model: group.modelData.rows

                    delegate: FormCard.AbstractFormDelegate {
                        id: row

                        required property var modelData
                        // What the keys are, as text (tools/tests/interactions.qml)
                        readonly property string keys: modelData.keys

                        objectName: "shortcutRow"
                        text: modelData.what

                        // A line of text, not a button
                        background: null
                        hoverEnabled: false
                        focusPolicy: Qt.NoFocus
                        Accessible.role: Accessible.StaticText
                        Accessible.name: i18ndc("emporium", "@info accessible text of one keyboard shortcut, %1 is what it does, %2 the keys", "%1: %2", text, keys)

                        contentItem: RowLayout {
                            spacing: Kirigami.Units.largeSpacing

                            QQC2.Label {
                                Layout.fillWidth: true
                                text: row.text
                                wrapMode: Text.Wrap
                                Accessible.ignored: true
                            }

                            SoukKeys {
                                Layout.alignment: Qt.AlignVCenter
                                keys: row.keys
                            }
                        }
                    }
                }
            }
        }
    }
}
