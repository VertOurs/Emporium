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
 * Settings of Emporium, in two sections that are two entries of the menu
 * (owner's request, 2026-12-08: "Settings" only configured the sources):
 * "Preferences" (section "general": the preferred source of applications,
 * reviews, updates; SoukPreferencesPage.qml) and "Sources" (section
 * "repositories").
 *
 * "Sources" in plain words (owner's request, 2026-12-10: "vendor-directory",
 * "lvfs-testing", Nonfree and Tainted apart, a repository on without its
 * updates: nobody understands). The main page only has lines an ordinary
 * user understands:
 *   - the Flatpak remotes, each with a "View Applications" button;
 *   - the groups of SoukSourceLabels.qml: the distribution as an
 *     information, one switch for the non-free software and the codecs, two
 *     for the 32-bit software, one for the firmware;
 *   - "Advanced Settings…", which opens SoukSourcesAdvancedPage.qml: every
 *     source, one switch each, with the buttons to order, add and remove.
 * A backend none of whose sources is in a group (another distribution) is
 * listed whole, as before.
 *
 * A group switch changes its repositories one after the other: sent at
 * once, each change makes polkit ask on its own (docs/POLKIT.md). Lot 9 does
 * the same in C++ for "Enable for Emporium"; here it is done from the model,
 * without touching the backends.
 *
 * It replaces SourcesPage.qml and uses the same models and the same calls:
 * Discover.SourcesModel, Discover.ResourcesModel.currentApplicationBackend
 * (what "Make Default" set in Discover), AddSourceDialog. What it keeps and
 * drops from SourcesPage.qml is listed in CHANGELOG.md.
 */
FormCard.FormCardPage {
    id: page

    readonly property string name: title
    readonly property bool isHome: true

    // "general" (Preferences) or "repositories" (Sources)
    property string section: "repositories"
    readonly property bool generalTab: section === "general"

    title: page.generalTab ? i18ndc("emporium", "@title:window", "Preferences") : i18ndc("emporium", "@title:window", "Sources")

    Component.onCompleted: Qt.callLater(Discover.SourcesModel.showingNow)

    // --- The sources, as objects the groups can look at ----------------------

    // One object per row of Discover.SourcesModel
    Instantiator {
        id: registry

        model: Discover.SourcesModel
        delegate: QtObject {
            required property int index
            required property var model

            readonly property string sourceId: model.sourceId ?? ""
            readonly property bool on: model.checkState !== Qt.Unchecked
            readonly property Discover.AbstractSourcesBackend sourcesBackend: model.sourcesBackend

            onOnChanged: page.sourcesTouched()
            onSourceIdChanged: page.sourcesTouched()
        }
        onObjectAdded: page.sourcesTouched()
        onObjectRemoved: page.sourcesTouched()
    }

    // Goes up at every change of the sources: what reads it is evaluated again
    property int revision: 0

    function sourcesTouched(): void {
        revision++;
        refreshSections();
        if (chainGroup !== "") {
            Qt.callLater(continueChain);
        }
    }

    function sourcesMatching(pattern: string): var {
        revision;
        const expression = new RegExp(pattern);
        const found = [];
        for (let row = 0; row < registry.count; row++) {
            const source = registry.objectAt(row);
            if (source && expression.test(source.sourceId)) {
                found.push(source);
            }
        }
        return found;
    }

    // "absent" (none of its sources exists here), "on", "off" or "mixed"
    function groupState(groupId: string): string {
        const members = sourcesMatching(SoukSourceLabels.group(groupId).match);
        if (members.length === 0) {
            return "absent";
        }
        const on = members.filter(source => source.on).length;
        return on === members.length ? "on" : on === 0 ? "off" : "mixed";
    }

    // Whether the main page shows some of the sources of a backend as groups
    function hasGroups(backend: Discover.AbstractSourcesBackend): bool {
        revision;
        for (let row = 0; row < registry.count; row++) {
            const source = registry.objectAt(row);
            if (source && source.sourcesBackend === backend && SoukSourceLabels.groupOf(source.sourceId) !== null) {
                return true;
            }
        }
        return false;
    }

    // Sources that are on and that the main page does not show: those of the
    // advanced settings. The count is told next to their button.
    readonly property int otherSourcesOn: {
        revision;
        let count = 0;
        for (let row = 0; row < registry.count; row++) {
            const source = registry.objectAt(row);
            if (source && source.on && source.sourceId.length > 0 && SoukSourceLabels.groupOf(source.sourceId) === null
                    && SoukSourceLabels.quietSources.indexOf(source.sourceId) < 0
                    && source.sourcesBackend?.resourcesBackend?.name !== "flatpak-backend" && hasGroups(source.sourcesBackend)) {
                count++;
            }
        }
        return count;
    }

    // The cards of the groups: [{ id, title, groupIds }], only the groups that
    // exist here. Only replaced when its shape changes: replacing it at
    // every change of a source would take the keyboard focus away.
    property var shownSections: []

    function refreshSections(): void {
        const sections = [];
        for (const group of SoukSourceLabels.groups) {
            const members = sourcesMatching(group.match);
            if (members.length === 0) {
                continue;
            }
            let section = sections.find(candidate => candidate.id === group.section);
            if (!section) {
                const title = SoukSourceLabels.sectionTitles[group.section] ?? members[0].sourcesBackend?.resourcesBackend?.displayName ?? "";
                section = { id: group.section, title, groupIds: [] };
                sections.push(section);
            }
            section.groupIds.push(group.id);
        }
        if (JSON.stringify(sections) !== JSON.stringify(shownSections)) {
            shownSections = sections;
        }
    }

    // --- One group, several repositories: one after the other -----------------

    // The group being changed ("" when none), and how far it is
    property string chainGroup: ""
    property bool chainWanted: false
    property var chainQueue: []
    property int chainTotal: 0
    readonly property int chainDone: chainTotal - chainQueue.length

    function applyGroup(groupId: string, wanted: bool): void {
        if (chainGroup !== "") {
            // one group at a time; the switch that was clicked follows the model again
            return;
        }
        const todo = sourcesMatching(SoukSourceLabels.group(groupId).match).filter(source => source.on !== wanted).map(source => source.sourceId);
        if (todo.length === 0) {
            return;
        }
        console.info("SoukSourcesPage: group", groupId, wanted ? "on:" : "off:", todo.length, "source(s) to change, one after the other:", todo.join(", "));
        chainWanted = wanted;
        chainQueue = todo;
        chainTotal = todo.length;
        chainGroup = groupId;
        continueChain();
    }

    function sourceById(sourceId: string): var {
        for (let row = 0; row < registry.count; row++) {
            const source = registry.objectAt(row);
            if (source && source.sourceId === sourceId) {
                return source;
            }
        }
        return null;
    }

    property string chainWaitingFor: ""

    function continueChain(): void {
        if (chainGroup === "") {
            return;
        }
        // Drop what already has the wanted state, including the one just changed
        let queue = chainQueue;
        while (queue.length > 0) {
            const source = sourceById(queue[0]);
            if (source && source.on !== chainWanted) {
                break;
            }
            queue = queue.slice(1);
            chainWaitingFor = "";
        }
        chainQueue = queue;
        if (queue.length === 0) {
            endChain(true);
            return;
        }
        if (chainWaitingFor === queue[0]) {
            // already asked; the answer comes as a change of the model
            return;
        }
        chainWaitingFor = queue[0];
        chainTimeout.restart();
        const source = sourceById(queue[0]);
        Discover.SourcesModel.setData(Discover.SourcesModel.index(source.index, 0), chainWanted ? Qt.Checked : Qt.Unchecked, Qt.CheckStateRole);
    }

    function endChain(complete: bool): void {
        const wanted = chainWanted;
        console.info("SoukSourcesPage: group", chainGroup, complete ? "done" : "stopped before the end,", chainDone, "of", chainTotal, "changed");
        chainTimeout.stop();
        chainWaitingFor = "";
        chainQueue = [];
        chainTotal = 0;
        chainGroup = "";
        if (complete && wanted) {
            // The lists of the new repositories: same action as F5
            refreshWanted();
            if (refreshesLists) {
                Discover.ResourcesModel.updateAction.trigger();
            }
        }
    }

    // Emitted after repositories were turned on. The keyboard tests count it and turn
    // refreshesLists off: a refresh of the dummy backend lasts 15 s and answers with a dialog.
    signal refreshWanted()
    property bool refreshesLists: true

    // A change that is refused (wrong password, dialog closed) leaves the
    // model as it was: nothing tells the page, except the message some
    // backends send. Two minutes leave the time to type a password.
    Timer {
        id: chainTimeout
        interval: 120000
        onTriggered: page.endChain(false)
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

    function openAdvancedSettings(): void {
        applicationWindow().pageStack.push(Qt.resolvedUrl("SoukSourcesAdvancedPage.qml"));
    }

    // --- Sources -------------------------------------------------------------

    // What the backends say or ask while a source changes (SourcesPage.qml)
    Instantiator {
        model: page.sourcesBackends

        delegate: Connections {
            required property Discover.AbstractSourcesBackend modelData

            target: modelData
            function onPassiveMessage(message) {
                applicationWindow().showPassiveNotification(message)
                // PackageKit reports a refused change this way: stop a group there
                if (page.chainGroup !== "") {
                    page.endChain(false);
                }
            }
            function onProceedRequest(title, description) {
                const dialog = sourceProceedDialog.createObject(applicationWindow(), {
                    sourcesBackend: modelData,
                    title,
                    description,
                })
                dialog.open()
            }
        }
    }

    // Flatpak remotes, and the backends the table has no group for: one switch per source
    Repeater {
        model: page.sourcesBackends

        delegate: ColumnLayout {
            id: backendItem

            required property Discover.AbstractSourcesBackend modelData
            readonly property Discover.AbstractSourcesBackend backend: modelData
            readonly property Discover.AbstractResourcesBackend resourcesBackend: backend.resourcesBackend
            readonly property bool isFlatpak: resourcesBackend.name === "flatpak-backend"

            Layout.fillWidth: true
            spacing: 0
            visible: !page.generalTab && (isFlatpak || !page.hasGroups(backend))

            FormCard.FormHeader {
                title: backendItem.resourcesBackend.displayName
            }

            FormCard.FormCard {
                Repeater {
                    model: Discover.SourcesModel

                    delegate: SoukSourceDelegate {
                        backend: backendItem.backend
                    }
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

    // The groups of SoukSourceLabels.qml, one card per section
    Repeater {
        model: page.generalTab ? [] : page.shownSections

        delegate: ColumnLayout {
            id: sectionItem

            required property var modelData

            Layout.fillWidth: true
            spacing: 0

            FormCard.FormHeader {
                title: sectionItem.modelData.title
            }

            FormCard.FormCard {
                Repeater {
                    model: sectionItem.modelData.groupIds

                    delegate: ColumnLayout {
                        id: groupItem

                        required property string modelData
                        readonly property var group: SoukSourceLabels.group(modelData)
                        readonly property string groupState: page.groupState(modelData)
                        readonly property bool working: page.chainGroup === modelData
                        readonly property string workingText: i18ndc("emporium", "@info %1 and %2 are numbers", "Changing the repositories (%1 of %2)…",
                                                                    Math.min(page.chainDone + 1, page.chainTotal), page.chainTotal)

                        Layout.fillWidth: true
                        spacing: 0

                        // kind "always": an information; a button only when a part of it is off
                        FormCard.FormTextDelegate {
                            objectName: "groupInfo-" + groupItem.modelData
                            visible: groupItem.group.kind === "always"
                            icon.name: groupItem.groupState === "on" ? "emblem-checked" : "dialog-warning"
                            text: groupItem.group.name
                            description: groupItem.working ? groupItem.workingText
                                : groupItem.groupState === "on" ? groupItem.group.description
                                : i18ndc("emporium", "@info", "A part of it is off: software and updates may be missing.")
                            descriptionItem.wrapMode: Text.Wrap
                        }
                        FormCard.FormButtonDelegate {
                            objectName: "groupRepair-" + groupItem.modelData
                            visible: groupItem.group.kind === "always" && groupItem.groupState !== "on" && !groupItem.working
                            icon.name: "emblem-checked"
                            text: i18ndc("emporium", "@action:button turns on the repositories of a group that are off", "Turn It Back On")
                            onClicked: page.applyGroup(groupItem.modelData, true)
                        }

                        // kind "switch": one switch for all the sources of the group
                        FormCard.FormSwitchDelegate {
                            id: groupSwitch

                            objectName: "group-" + groupItem.modelData
                            visible: groupItem.group.kind === "switch"
                            text: groupItem.group.name
                            description: groupItem.working ? groupItem.workingText
                                : groupItem.groupState === "mixed"
                                    ? i18ndc("emporium", "@info %1 is the description of a group of repositories", "%1\nOnly a part of it is on: a click turns all of it on.", groupItem.group.description)
                                    : groupItem.group.description
                            // No binding on "checked", see SoukSourceDelegate.qml
                            readonly property bool on: groupItem.groupState === "on"
                            onOnChanged: checked = on
                            Component.onCompleted: checked = on
                            onToggled: {
                                // "mixed" and "off" lead to "on"; "on" leads to "off"
                                page.applyGroup(groupItem.modelData, !on);
                                // Back to what the model says: the switch moves when the repositories have changed
                                checked = on;
                            }
                        }
                    }
                }
            }
        }
    }

    // Everything else: testing, backports, debug, sources, firmware for testers…
    FormCard.FormCard {
        visible: !page.generalTab
        Layout.topMargin: Kirigami.Units.gridUnit

        FormCard.FormButtonDelegate {
            objectName: "advancedSettings"
            icon.name: "configure"
            text: i18ndc("emporium", "@action:button opens the list of every source", "Advanced Settings…")
            description: page.otherSourcesOn > 0
                ? i18ndcp("emporium", "@info", "Every source, one by one. %1 other source is on.", "Every source, one by one. %1 other sources are on.", page.otherSourcesOn)
                : i18ndc("emporium", "@info", "Every source, one by one: testing, backports, debugging, source code. Most people never need them.")
            onClicked: page.openAdvancedSettings()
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
