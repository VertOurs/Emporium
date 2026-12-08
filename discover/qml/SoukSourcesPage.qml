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
import org.kde.discover.app as DiscoverApp
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

/*
 * Settings of Emporium, in two tabs: "General" (the preferred source of
 * applications, reviews, updates) and "Repositories" (the Flatpak remotes,
 * then the repositories of the distribution, one switch each, with a name
 * and a description in plain words for the ones of Mageia).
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

    // A search filters the repositories: show them
    onSearchChanged: if (search.length > 0) { tabs.currentIndex = 1; }

    readonly property bool generalTab: tabs.currentIndex === 0

    // The repositories of Mageia in plain words. The identifiers are those of
    // /etc/yum.repos.d/mageia-*.repo (package mageia-repos): "mageia-x86_64",
    // "updates-x86_64", then the same with "-nonfree" or "-tainted". The
    // others (32-bit, sources, debug, testing, backports) keep the name dnf
    // gives them and are only listed when "Show all repositories" is on.
    // The list keeps the order PackageKit gives: no text may say "above".
    function describeRepository(id: string): var {
        const match = /^(mageia|updates)-(x86_64|aarch64)(?:-(nonfree|tainted))?$/.exec(id);
        if (!match) {
            return null;
        }
        const updates = match[1] === "updates";
        switch (match[3]) {
        case "nonfree":
            return updates
                ? { name: i18ndc("emporium", "@item a Mageia repository", "Updates of the non-free software"), description: i18ndc("emporium", "@info", "Security and bug fixes for the non-free software.") }
                : { name: i18ndc("emporium", "@item a Mageia repository", "Non-free software"), description: i18ndc("emporium", "@info", "Software that is not free: NVIDIA drivers, firmware, Steam.") };
        case "tainted":
            return updates
                ? { name: i18ndc("emporium", "@item a Mageia repository", "Updates of the patent-restricted software"), description: i18ndc("emporium", "@info", "Security and bug fixes for the patent-restricted software.") }
                : { name: i18ndc("emporium", "@item a Mageia repository", "Patent-restricted software"), description: i18ndc("emporium", "@info", "Free software that patents restrict in some countries: some audio and video codecs, DVD playback.") };
        default:
            return updates
                ? { name: i18ndc("emporium", "@item a Mageia repository", "Updates of Mageia"), description: i18ndc("emporium", "@info", "Security and bug fixes. Keep it on.") }
                : { name: i18ndc("emporium", "@item a Mageia repository", "Mageia"), description: i18ndc("emporium", "@info", "The main repository: the free software Mageia maintains.") };
        }
    }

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

    // The two tabs. First item of the page content, not its header: the Tab
    // key reaches a page header after the content.
    QQC2.TabBar {
        id: tabs

        Layout.topMargin: Kirigami.Units.largeSpacing
        Layout.alignment: Qt.AlignHCenter

        QQC2.TabButton {
            objectName: "generalTab"
            text: i18ndc("emporium", "@title:tab", "General")
            width: Math.max(implicitWidth, Kirigami.Units.gridUnit * 8)
        }
        QQC2.TabButton {
            objectName: "repositoriesTab"
            text: i18ndc("emporium", "@title:tab", "Repositories")
            width: Math.max(implicitWidth, Kirigami.Units.gridUnit * 8)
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
        visible: preferredCard.visible && page.generalTab
        title: i18ndc("emporium", "@title:group", "Preferred Source")
    }

    FormCard.FormCard {
        id: preferredCard

        visible: page.applicationBackends.length > 1 && page.generalTab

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

    // --- Reviews ---------------------------------------------------------------

    FormCard.FormHeader {
        visible: page.generalTab
        title: i18n("Reviews")
    }

    FormCard.FormCard {
        visible: page.generalTab

        FormCard.FormSwitchDelegate {
            objectName: "showReviewsSwitch"
            text: i18ndc("emporium", "@option:check", "Show reviews and ratings")
            description: i18ndc("emporium", "@info", "They come from the Open Desktop Ratings Service (odrs.gnome.org). While this is off, Emporium does not contact it.")
            checked: DiscoverApp.DiscoverSettings.showReviews
            onToggled: applicationWindow().showReviewsAction.trigger()
        }
    }

    FormCard.FormHeader {
        visible: page.generalTab
        title: i18nc("@info", "Updates")
    }

    FormCard.FormCard {
        visible: page.generalTab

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

            // Whether the repositories without a description are listed too
            property bool showAll: false
            readonly property bool isDistribution: resourcesBackend.name === "packagekit-backend"

            Layout.fillWidth: true
            spacing: 0
            visible: !page.generalTab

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
                        // Plain words for the main repositories of the distribution
                        readonly property var described: backendItem.isDistribution ? page.describeRepository(model.sourceId) : null
                        readonly property bool shown: !backendItem.isDistribution || described !== null || backendItem.showAll || page.search.length > 0
                            || model.checkState !== Qt.Unchecked

                        objectName: "source-" + model.sourceId
                        visible: mine && shown && model.display.length > 0 && (text + model.display).toLowerCase().indexOf(page.search.toLowerCase()) >= 0
                        enabled: model.enabled && (Discover.SourcesModel.flags(modelIndex) & Qt.ItemIsUserCheckable)

                        text: described?.name ?? model.display
                        description: described?.description ?? model.toolTip ?? ""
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

                FormCard.FormSwitchDelegate {
                    objectName: "showAllRepositories"
                    visible: backendItem.isDistribution
                    text: i18ndc("emporium", "@option:check", "Show all repositories")
                    description: i18ndc("emporium", "@info", "32-bit, source, debug, testing and backports repositories. Most people never need them.")
                    checked: backendItem.showAll
                    onToggled: backendItem.showAll = checked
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
