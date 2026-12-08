/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

/*
 * Settings of Emporium: the preferred source of applications, then the
 * sources themselves (Flatpak remotes, repositories of the distribution),
 * one switch each.
 *
 * It replaces SourcesPage.qml and uses the same models and the same calls:
 * Discover.SourcesModel, Discover.ResourcesModel.currentApplicationBackend
 * (what "Make Default" set in Discover), AddSourceDialog. What it keeps and
 * drops from SourcesPage.qml is listed in CHANGELOG.md.
 */
FormCard.FormCardPage {
    id: page

    // The header search field filters the sources, as in SourcesPage.qml
    property string search
    readonly property string name: title
    readonly property bool isHome: true

    title: i18n("Settings")

    Component.onCompleted: Qt.callLater(Discover.SourcesModel.showingNow)

    // The backends that have sources, Flatpak first
    readonly property list<Discover.AbstractSourcesBackend> sourcesBackends: {
        const backends = Array.from(Discover.SourcesModel.sources);
        const rank = backend => backend.resourcesBackend?.name === "flatpak-backend" ? 0 : 1;
        return backends.sort((left, right) => rank(left) - rank(right));
    }
    // Those among them that provide applications: the choices of the preferred source
    readonly property list<Discover.AbstractResourcesBackend> applicationBackends:
        sourcesBackends.map(backend => backend.resourcesBackend).filter(backend => backend && backend.hasApplications)

    // What a source of applications is, in a few words
    function backendDescription(backend: Discover.AbstractResourcesBackend): string {
        switch (backend.name) {
        case "flatpak-backend":
            return i18ndc("emporium", "@info description of a source of applications", "Applications published by their developers, most of them on Flathub. Often more recent; they run in a sandbox.");
        case "packagekit-backend":
            return i18ndc("emporium", "@info description of a source of applications, %1 is the name of the distribution", "Packages prepared and tested by %1. They integrate best with the system.", Discover.ResourcesModel.distroName);
        default:
            return "";
        }
    }

    // --- Messages of the backends (SourcesPage.qml: header) -----------------

    Repeater {
        model: Discover.SourcesModel.sources

        delegate: Kirigami.InlineMessage {
            id: inlineDelegate

            required property Discover.AbstractSourcesBackend modelData

            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            text: modelData.inlineAction?.toolTip ?? ""
            visible: modelData.inlineAction?.visible ?? false
            actions: Kirigami.Action {
                icon.name: inlineDelegate.modelData.inlineAction?.iconName ?? ""
                text: inlineDelegate.modelData.inlineAction?.text ?? ""
                onTriggered: inlineDelegate.modelData.inlineAction?.trigger()
            }
        }
    }

    // --- Preferred source -----------------------------------------------------

    FormCard.FormHeader {
        visible: preferredCard.visible
        title: i18ndc("emporium", "@title:group", "Preferred Source")
    }

    FormCard.FormCard {
        id: preferredCard

        visible: page.applicationBackends.length > 1

        FormCard.FormTextDelegate {
            text: i18ndc("emporium", "@info", "When an application exists in several sources")
            description: i18ndc("emporium", "@info", "Emporium lists it once and installs it from the preferred source. The other sources stay available on the page of the application.")
            descriptionItem.wrapMode: Text.Wrap
        }

        Repeater {
            model: page.applicationBackends

            delegate: FormCard.FormRadioDelegate {
                id: choice

                required property Discover.AbstractResourcesBackend modelData

                objectName: "preferredSource-" + modelData.name
                text: modelData.displayName
                description: page.backendDescription(modelData)
                checked: Discover.ResourcesModel.currentApplicationBackend === modelData
                onToggled: {
                    if (checked) {
                        // Stored by ResourcesModel in emporiumrc, [ResourcesModel] currentApplicationBackend
                        Discover.ResourcesModel.currentApplicationBackend = modelData;
                    }
                    checked = Qt.binding(() => Discover.ResourcesModel.currentApplicationBackend === choice.modelData);
                }
            }
        }
    }

    // --- Updates --------------------------------------------------------------

    FormCard.FormHeader {
        title: i18nc("@info", "Updates")
    }

    FormCard.FormCard {
        FormCard.FormButtonDelegate {
            icon.name: "system-software-update"
            text: i18n("Configure Updates…")
            onClicked: KCMUtils.KCMLauncher.openSystemSettings("kcm_updates")
        }
    }

    // --- Sources, one card per backend --------------------------------------------

    Repeater {
        model: page.sourcesBackends

        delegate: ColumnLayout {
            id: backendItem

            required property Discover.AbstractSourcesBackend modelData
            readonly property Discover.AbstractSourcesBackend backend: modelData
            readonly property Discover.AbstractResourcesBackend resourcesBackend: backend.resourcesBackend

            Layout.fillWidth: true
            spacing: 0

            Connections {
                target: backendItem.backend
                function onPassiveMessage(message) {
                    applicationWindow().showPassiveNotification(message)
                }
                function onProceedRequest(title, description) {
                    const dialog = sourceProceedDialog.createObject(applicationWindow(), {
                        sourcesBackend: backendItem.backend,
                        title,
                        description,
                    })
                    dialog.open()
                }
            }

            Component {
                id: addSourceDialogComponent
                AddSourceDialog {
                    source: backendItem.backend
                    onClosed: destroy()
                }
            }

            FormCard.FormHeader {
                title: backendItem.resourcesBackend.displayName
            }

            FormCard.FormCard {
                Repeater {
                    model: Discover.SourcesModel

                    delegate: FormCard.FormSwitchDelegate {
                        id: sourceDelegate

                        required property int index
                        required property var model
                        readonly property var modelIndex: Discover.SourcesModel.index(index, 0)
                        readonly property bool mine: model.sourcesBackend === backendItem.backend

                        objectName: "source-" + model.sourceId
                        visible: mine && model.display.length > 0 && model.display.toLowerCase().indexOf(page.search.toLowerCase()) >= 0
                        enabled: model.enabled && (Discover.SourcesModel.flags(modelIndex) & Qt.ItemIsUserCheckable)

                        text: model.display
                        description: model.toolTip ?? ""
                        checked: model.checkState !== Qt.Unchecked
                        onToggled: {
                            Discover.SourcesModel.setData(modelIndex, checked ? Qt.Checked : Qt.Unchecked, Qt.CheckStateRole);
                            // The model is the truth: the switch follows it again (the change may be refused)
                            checked = Qt.binding(() => sourceDelegate.model.checkState !== Qt.Unchecked);
                        }

                        trailing: RowLayout {
                            spacing: 0

                            QQC2.ToolButton {
                                visible: backendItem.backend.canMoveSources
                                enabled: backendItem.backend.firstSourceId !== sourceDelegate.model.sourceId
                                icon.name: "go-up"
                                text: i18n("Increase priority")
                                display: QQC2.AbstractButton.IconOnly
                                onClicked: {
                                    if (!backendItem.backend.moveSource(sourceDelegate.model.sourceId, -1)) {
                                        applicationWindow().showPassiveNotification(i18n("Failed to increase '%1' preference", sourceDelegate.model.display))
                                    }
                                }
                                QQC2.ToolTip.text: text
                                QQC2.ToolTip.visible: hovered || visualFocus
                                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                            }
                            QQC2.ToolButton {
                                visible: backendItem.backend.canMoveSources
                                enabled: backendItem.backend.lastSourceId !== sourceDelegate.model.sourceId
                                icon.name: "go-down"
                                text: i18n("Decrease priority")
                                display: QQC2.AbstractButton.IconOnly
                                onClicked: {
                                    if (!backendItem.backend.moveSource(sourceDelegate.model.sourceId, +1)) {
                                        applicationWindow().showPassiveNotification(i18n("Failed to decrease '%1' preference", sourceDelegate.model.display))
                                    }
                                }
                                QQC2.ToolTip.text: text
                                QQC2.ToolTip.visible: hovered || visualFocus
                                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                            }
                            QQC2.ToolButton {
                                visible: backendItem.backend.canFilterSources
                                icon.name: sourceDelegate.mirrored ? "go-next-symbolic-rtl" : "go-next-symbolic"
                                text: i18n("Show contents")
                                display: QQC2.AbstractButton.IconOnly
                                onClicked: Navigation.openApplicationListSource(sourceDelegate.model.sourceId)
                                QQC2.ToolTip.text: text
                                QQC2.ToolTip.visible: hovered || visualFocus
                                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                            }
                            QQC2.ToolButton {
                                visible: backendItem.backend.supportsAdding
                                icon.name: "edit-delete"
                                text: i18n("Remove repository")
                                display: QQC2.AbstractButton.IconOnly
                                onClicked: {
                                    if (!backendItem.backend.removeSource(sourceDelegate.model.sourceId)) {
                                        console.warn("Failed to remove the source", sourceDelegate.model.display)
                                    }
                                }
                                QQC2.ToolTip.text: text
                                QQC2.ToolTip.visible: hovered || visualFocus
                                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                            }
                        }
                    }
                }

                FormCard.FormButtonDelegate {
                    visible: backendItem.backend.supportsAdding
                    icon.name: "list-add"
                    text: i18n("Add Source…")
                    onClicked: addSourceDialogComponent.createObject(applicationWindow(), {
                        displayName: backendItem.resourcesBackend.displayName,
                    }).open()
                }

                // Other actions of the backend, e.g. "Add Flathub"
                Repeater {
                    model: backendItem.backend.actions

                    delegate: FormCard.FormButtonDelegate {
                        required property Discover.DiscoverAction modelData

                        visible: modelData.visible
                        enabled: modelData.enabled
                        icon.name: modelData.iconName
                        text: modelData.text
                        onClicked: modelData.trigger()
                    }
                }
            }
        }
    }

    // Asked by a backend before it changes a source (SourcesPage.qml: sourceProceedDialog)
    Component {
        id: sourceProceedDialog

        Kirigami.OverlaySheet {
            id: sheet

            property Discover.AbstractSourcesBackend sourcesBackend
            property alias description: descriptionLabel.text
            property bool acted: false

            parent: page.QQC2.Overlay.overlay
            showCloseButton: false

            implicitWidth: Kirigami.Units.gridUnit * 30

            Kirigami.SelectableLabel {
                id: descriptionLabel
                width: parent.width
                textFormat: TextEdit.RichText
                wrapMode: TextEdit.Wrap
            }

            footer: QQC2.DialogButtonBox {
                QQC2.Button {
                    QQC2.DialogButtonBox.buttonRole: QQC2.DialogButtonBox.AcceptRole
                    text: i18n("Proceed")
                    icon.name: "dialog-ok"
                }

                QQC2.Button {
                    QQC2.DialogButtonBox.buttonRole: QQC2.DialogButtonBox.RejectRole
                    text: i18n("Cancel")
                    icon.name: "dialog-cancel"
                }

                onAccepted: {
                    sheet.sourcesBackend.proceed()
                    sheet.acted = true
                    sheet.close()
                }

                onRejected: {
                    sheet.sourcesBackend.cancel()
                    sheet.acted = true
                    sheet.close()
                }
            }

            onOpened: descriptionLabel.forceActiveFocus(Qt.PopupFocusReason)

            onClosed: {
                if (!acted) {
                    sourcesBackend.cancel()
                }
                destroy();
            }
        }
    }
}
