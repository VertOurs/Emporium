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
 * One source (a repository, a Flatpak remote, a firmware remote) as a
 * switch: a row of Discover.SourcesModel. Used by the Sources page for the
 * Flatpak remotes and the sources it has no group for, and by its advanced
 * settings for every source.
 *
 * The switch and the per-source buttons come from SourcesPage.qml of
 * Discover (same calls); the name and the description come from
 * SoukSourceLabels when it knows the source.
 */
FormCard.FormSwitchDelegate {
    id: delegate

    required property int index
    required property var model

    // The backend whose sources the card lists: a row of another backend is hidden
    required property Discover.AbstractSourcesBackend backend
    // Only the rows matching this text are shown (search field of the advanced settings)
    property string filter: ""
    // Advanced settings: the technical name under the description, and the
    // buttons that change the priority of a source or remove it
    property bool advanced: false
    // The main page hides the sources that are part of a group
    property bool hideGrouped: false
    // Sources the page shows in another way (Flathub, as one switch)
    property list<string> hiddenIds: []
    // False hides the row whatever it is
    property bool shown: true

    readonly property var modelIndex: Discover.SourcesModel.index(index, 0)
    readonly property string sourceId: model.sourceId ?? ""
    readonly property bool mine: model.sourcesBackend === backend
    readonly property var described: SoukSourceLabels.describe(sourceId)
    readonly property string plainDescription: (described?.description ?? "") || (model.toolTip ?? "")

    function escaped(text: string): string {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }

    objectName: "source-" + sourceId
    // Lot 16 (V1 audit, V1-UI-03): a row without an identifier is no source. While Flatpak has
    // no repository, its backend lists one placeholder named "-" (FlatpakSourcesBackend.cpp,
    // m_noSourcesItem): it showed as a greyed switch drawn "on" under the switch of Flathub.
    visible: shown && mine && sourceId.length > 0 && (model.display ?? "").length > 0
        && !(hideGrouped && SoukSourceLabels.groupOf(sourceId) !== null)
        && hiddenIds.indexOf(sourceId) < 0
        && (text + " " + sourceId + " " + plainDescription).toLowerCase().indexOf(filter.toLowerCase()) >= 0
    enabled: model.enabled && (Discover.SourcesModel.flags(modelIndex) & Qt.ItemIsUserCheckable)

    // The name and the description of a source that SoukSourceLabels does not know come from
    // the source itself (the title of a Flatpak repository, written by whoever publishes it),
    // and this delegate does not let the format of its labels be set: SoukText.qml
    text: SoukText.inAutoText((described?.name ?? "") || (model.display ?? ""))
    // The technical name in small letters, for whoever knows it under that name
    description: advanced && text !== sourceId
        ? (plainDescription.length > 0 ? escaped(plainDescription) + "<br>" : "") + "<font size=\"2\">" + escaped(sourceId) + "</font>"
        : SoukText.inAutoText(plainDescription)
    Accessible.description: plainDescription + (advanced ? " " + sourceId : "")
    // The model is the truth. No binding on "checked": FormSwitchDelegate assigns it when its
    // switch moves, which removes a binding, and the switch then no longer follows a change
    // made elsewhere (a group of the Sources page, another program).
    readonly property bool on: model.checkState !== Qt.Unchecked
    onOnChanged: checked = on
    Component.onCompleted: checked = on
    onToggled: {
        Discover.SourcesModel.setData(modelIndex, checked ? Qt.Checked : Qt.Unchecked, Qt.CheckStateRole);
        // Back to what the model says: the change may take time, or be refused
        checked = on;
    }

    trailing: RowLayout {
        spacing: 0

        // "Show contents" of SourcesPage.qml was an arrow nobody understood (owner, 2026-12-10)
        QQC2.Button {
            objectName: "viewApplications-" + delegate.sourceId
            visible: !delegate.advanced && delegate.backend.canFilterSources
            text: i18ndc("emporium", "@action:button lists the applications of one source", "View Applications")
            onClicked: Navigation.openApplicationListSource(delegate.sourceId)
        }
        QQC2.ToolButton {
            visible: delegate.advanced && delegate.backend.canMoveSources
            enabled: delegate.backend.firstSourceId !== delegate.sourceId
            icon.name: "go-up"
            text: i18n("Increase priority")
            display: QQC2.AbstractButton.IconOnly
            onClicked: {
                if (!delegate.backend.moveSource(delegate.sourceId, -1)) {
                    applicationWindow().showPassiveNotification(i18n("Failed to increase '%1' preference", SoukText.inAutoText(delegate.model.display ?? "")))
                }
            }
            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: hovered || visualFocus
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        }
        QQC2.ToolButton {
            visible: delegate.advanced && delegate.backend.canMoveSources
            enabled: delegate.backend.lastSourceId !== delegate.sourceId
            icon.name: "go-down"
            text: i18n("Decrease priority")
            display: QQC2.AbstractButton.IconOnly
            onClicked: {
                if (!delegate.backend.moveSource(delegate.sourceId, +1)) {
                    applicationWindow().showPassiveNotification(i18n("Failed to decrease '%1' preference", SoukText.inAutoText(delegate.model.display ?? "")))
                }
            }
            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: hovered || visualFocus
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        }
        QQC2.ToolButton {
            visible: delegate.advanced && delegate.backend.supportsAdding
            icon.name: "edit-delete"
            text: i18n("Remove repository")
            display: QQC2.AbstractButton.IconOnly
            onClicked: {
                if (!delegate.backend.removeSource(delegate.sourceId)) {
                    console.warn("Failed to remove the source", delegate.model.display)
                }
            }
            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: hovered || visualFocus
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        }
    }
}
