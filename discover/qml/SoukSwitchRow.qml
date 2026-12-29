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
 * A line of a card with a switch for something that takes time: a group of
 * repositories (several changes, a password), Flathub being added.
 *
 * Owner's acceptance test of 2026-12-12 on the switch of the non-free
 * repositories: it moved before the work was over (at "4 of 4" one way, at
 * "2 of 4" the other), nothing showed that work had started, and the count
 * was written far from the switch. Hence:
 *   - "on" is what the system says; "checked" is what the switch shows. While
 *     "busy" the switch keeps what it showed and moves once, at the end, to
 *     what the system then says (so a change that was refused moves nothing);
 *   - a busy indicator shows as soon as "busy" is set, right next to the
 *     switch, with "busyText" (the count) beside it;
 *   - a click or Space only asks: the handler of toggled() does the work.
 *
 * Layout and colours follow FormSwitchDelegate of Kirigami Addons 1.11
 * (text, description under it in the disabled colour, switch at the end).
 */
FormCard.AbstractFormDelegate {
    id: row

    // What the system says
    property bool on: false
    // Work in progress for this line
    property bool busy: false
    // A few characters shown next to the switch while busy, e.g. "2 of 4"
    property string busyText: ""
    property string description: ""
    // What the switch shows is "checked", the property every button has. The
    // line is not "checkable": a click does not move it, follow() does.
    // The icon is one flat shape (a logo): drawn in the colour of the text,
    // so that it shows in a dark theme too
    property bool monochromeIcon: false
    // Buttons shown before the switch
    property alias extras: extrasRow.data

    // toggled(), the signal every button has, is emitted here when the user
    // asks for the other state (a click anywhere on the line, Space, Return)

    function follow(): void {
        if (!busy) {
            checked = on;
        }
    }
    onOnChanged: follow()
    onBusyChanged: follow()
    Component.onCompleted: follow()

    // A click anywhere on the line, Space or Return
    onClicked: toggled()

    Accessible.role: Accessible.CheckBox
    Accessible.checkable: true
    Accessible.checked: checked
    Accessible.description: busy && busyText.length > 0 ? description + " " + busyText : description
    Accessible.onToggleAction: toggled()

    contentItem: RowLayout {
        spacing: 0

        Kirigami.Icon {
            Layout.rightMargin: visible ? Kirigami.Units.largeSpacing : 0
            visible: row.icon.name.length > 0
            source: row.icon.name
            isMask: row.monochromeIcon
            color: row.monochromeIcon ? Kirigami.Theme.textColor : "transparent"
            implicitWidth: visible ? row.icon.width : 0
            implicitHeight: visible ? row.icon.height : 0
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            QQC2.Label {
                Layout.fillWidth: true
                text: row.text
                elide: Text.ElideRight
                wrapMode: Text.Wrap
                maximumLineCount: 2
                color: row.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                Accessible.ignored: true
            }
            QQC2.Label {
                Layout.fillWidth: true
                visible: row.description !== ""
                text: row.description
                wrapMode: Text.Wrap
                // Second to the title; as grey as the title when the row is off
                color: row.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                opacity: row.enabled ? SoukStyle.secondaryTextOpacity : 1
                Accessible.ignored: true
            }
        }

        RowLayout {
            id: extrasRow

            Layout.leftMargin: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing
        }

        // The sign of work, right next to the switch
        RowLayout {
            objectName: "busySign"

            Layout.leftMargin: Kirigami.Units.largeSpacing
            visible: row.busy
            spacing: Kirigami.Units.smallSpacing

            QQC2.BusyIndicator {
                implicitWidth: Kirigami.Units.iconSizes.smallMedium
                implicitHeight: Kirigami.Units.iconSizes.smallMedium
                running: row.busy
            }
            QQC2.Label {
                visible: text.length > 0
                text: row.busyText
                Accessible.ignored: true
            }
        }

        QQC2.Switch {
            id: switchItem

            Layout.leftMargin: Kirigami.Units.largeSpacing
            // the line has the focus and the keys
            focusPolicy: Qt.NoFocus
            enabled: row.enabled
            checked: row.checked
            spacing: 0
            contentItem: null
            topPadding: 0
            leftPadding: 0
            rightPadding: 0
            bottomPadding: 0
            Accessible.ignored: true

            onToggled: {
                // A click on the switch itself moved it: back to what the line shows, and ask
                checked = Qt.binding(() => row.checked);
                row.toggled();
            }
        }
    }
}
