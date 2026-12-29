/*
 *   SPDX-FileCopyrightText: 2012-2025 Aleix Pol Gonzalez, Nate Graham, ivan tkachenko, Carl Schwan and the other authors of SourcesPage.qml (git log of KDE Discover)
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-or-later
 */

// Some of its lines come from discover/qml/SourcesPage.qml of KDE Discover,
// tag v6.6.7: the sheet that asks before a source is changed
// (sourceProceedDialog), the messages and the actions of the backends.
// SourcesPage.qml has no licence header upstream: the licence above is the
// project licence that org.kde.discover.appdata.xml declares (GPL-2.0+), as
// for SoukWindow.qml.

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
 *   - Flathub as one switch (on: the remote is added, off: it is removed;
 *     owner, 2026-12-12), then the other Flatpak remotes, each with a "View
 *     Applications" button;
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
 * without touching the backends. Each change waits for its real end, which
 * PackageKit says (sourceChangeReported), however long it lasts; when one
 * ends without going to its end, the group stops there, its line says how
 * far it went, and a click goes on with the rest (group switch lot,
 * docs/internal/STATE.md).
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
            readonly property Discover.AbstractSourcesBackend sourcesBackend: model.sourcesBackend ?? null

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

    // Lot 16 (V1 audit, V1-UI-04): the repositories of the distribution come from PackageKit,
    // later than the rest (packagekitd may be busy for minutes at a first start): until its
    // first repository is listed, the page says "loading" under the card of Flatpak instead of
    // ending there. Not for ever: a system without any repository would turn without end.
    property list<string> lateBackends: ["packagekit-backend"]
    property bool repositoriesPatience: true
    Timer {
        // The longest wait of Emporium for packagekitd (PackageKitBusyPolicy.h)
        interval: 15 * 60 * 1000
        running: true
        onTriggered: page.repositoriesPatience = false
    }
    readonly property bool repositoriesLoading: {
        revision;
        if (generalTab || !repositoriesPatience) {
            return false;
        }
        // Discover.SourcesModel only knows a backend once it lists a source: the backends that
        // are loaded are asked from the program (DiscoverObject::backendNames())
        const loaded = app.backendNames();
        for (const name of lateBackends) {
            if (loaded.indexOf(name) < 0) {
                continue;
            }
            let listed = 0;
            for (let row = 0; row < registry.count; row++) {
                if (registry.objectAt(row)?.sourcesBackend?.resourcesBackend?.name === name) {
                    listed++;
                }
            }
            if (listed === 0) {
                return true;
            }
        }
        return false;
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

    // The groups that stopped before the end (group switch lot): { groupId: { wanted, total } },
    // until the next click on that group. Their line says so, and a click goes on with the rest.
    property var chainStops: ({})

    // The repositories of a group in the wanted state, read from the system
    function groupCount(groupId: string, wanted: bool): int {
        return sourcesMatching(SoukSourceLabels.group(groupId).match).filter(source => source.on === wanted).length;
    }

    // How a group stopped before the end, or null: only while the group is not yet what that
    // click asked for
    function chainStop(groupId: string): var {
        const stop = chainStops[groupId] ?? null;
        return stop && groupState(groupId) !== (stop.wanted ? "on" : "off") ? stop : null;
    }

    // What a click on the switch of a group asks: the other state ("mixed" and "off" lead to
    // "on"); after a stop before the end, what that click asked, for the rest
    function clickWants(groupId: string): bool {
        const stop = chainStop(groupId);
        const state = groupState(groupId);
        return stop && state === "mixed" ? stop.wanted : state !== "on";
    }

    // The line under the name of a group that stopped before the end, "" otherwise
    function stopText(groupId: string): string {
        const stop = chainStop(groupId);
        if (!stop || chainGroup === groupId) {
            return "";
        }
        const count = groupCount(groupId, stop.wanted);
        return stop.wanted
            ? i18ndcp("emporium", "@info %1 and %2 are numbers: a group of repositories was being turned on", "Stopped before the end: %1 of %2 repositories is on. A click goes on with the rest.", "Stopped before the end: %1 of %2 repositories are on. A click goes on with the rest.", count, stop.total)
            : i18ndcp("emporium", "@info %1 and %2 are numbers: a group of repositories was being turned off", "Stopped before the end: %1 of %2 repositories is off. A click goes on with the rest.", "Stopped before the end: %1 of %2 repositories are off. A click goes on with the rest.", count, stop.total);
    }

    function applyGroup(groupId: string, wanted: bool): void {
        if (chainGroup !== "") {
            // one group at a time; the switch that was clicked follows the model again
            return;
        }
        const members = sourcesMatching(SoukSourceLabels.group(groupId).match);
        const todo = members.filter(source => source.on !== wanted).map(source => source.sourceId);
        if (todo.length === 0) {
            return;
        }
        // After a stop before the end, the count goes on from where it is ("2 of 4")
        const stop = chainStop(groupId);
        const goesOn = stop !== null && stop.wanted === wanted;
        const stops = Object.assign({}, chainStops);
        delete stops[groupId];
        chainStops = stops;
        console.info("SoukSourcesPage: group", groupId, wanted ? "on:" : "off:", todo.length, "source(s) to change, one after the other:", todo.join(", "),
                     goesOn ? "(goes on after a stop before the end)" : "");
        chainWanted = wanted;
        chainQueue = todo;
        chainTotal = goesOn ? Math.max(members.length, todo.length) : todo.length;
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

    // The source asked to change, and what its backend said of that change since:
    // "" (nothing: a backend that does not say, the dummy backend of the tests),
    // "working" (asked, or waiting for the system: the end will be said), "done" (it
    // went to its end; the model shows it a moment later). PackageKit says it
    // (PackageKitBusy::repoEnable(), group switch lot).
    property string chainWaitingFor: ""
    property string chainReport: ""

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
            chainReport = "";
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
        chainReport = "";
        chainTimeout.restart();
        const source = sourceById(queue[0]);
        Discover.SourcesModel.setData(Discover.SourcesModel.index(source.index, 0), chainWanted ? Qt.Checked : Qt.Unchecked, Qt.CheckStateRole);
    }

    // What the backend of a source says of its change (AbstractSourcesBackend::sourceChangeReported)
    function changeReported(sourceId: string, state: string): void {
        if (chainGroup === "" || sourceId !== chainWaitingFor) {
            return;
        }
        if (state === "failed") {
            console.info("SoukSourcesPage: group", chainGroup, "- the change of", sourceId, "ended without going to its end");
            endChain(false);
        } else if (state === "done" || state === "working") {
            if (state !== chainReport) {
                console.info("SoukSourcesPage: group", chainGroup, "-", sourceId, state === "done" ? "changed; the model shows it next" : "is being changed: the group waits for the end of that change, however long");
            }
            chainReport = state;
            // the time without news counts from the end of the change
            chainTimeout.restart();
        }
    }

    function endChain(complete: bool): void {
        if (chainGroup === "") {
            return;
        }
        const wanted = chainWanted;
        const group = chainGroup;
        const total = chainTotal;
        console.info("SoukSourcesPage: group", group, complete ? "done" : "stopped before the end,", chainDone, "of", total, "changed");
        chainTimeout.stop();
        // the line is no longer busy first: it never shows the count of a queue being emptied
        chainGroup = "";
        chainWaitingFor = "";
        chainReport = "";
        chainQueue = [];
        chainTotal = 0;
        if (!complete) {
            const stops = Object.assign({}, chainStops);
            stops[group] = { wanted, total: Math.max(total, sourcesMatching(SoukSourceLabels.group(group).match).length) };
            chainStops = stops;
        }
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

    // The safety net of a group: the time without news of the change asked. It never stops a
    // change that the backend says is working: PackageKit says when each one ends, however long
    // it lasts (turning a repository on downloads its lists: minutes on a slow network; the
    // fixed two minutes of before stopped the group in the middle, group switch lot). It is
    // only for a change nothing is said about: a backend that does not say (a refused change
    // then sends a message, which stops the group), or the model that does not show a change
    // that went to its end. Ten minutes; the time of a refresh of the lists does not count
    // (packagekitd answers nothing meanwhile, PackageKitBusy.h). A property for the tests.
    property int chainQuietMs: 10 * 60000

    Timer {
        id: chainTimeout
        interval: page.chainQuietMs
        onTriggered: {
            if (page.chainReport === "working") {
                chainTimeout.restart();
                return;
            }
            if (Discover.ResourcesModel.fetchingUpdatesProgress < 100) {
                console.info("SoukSourcesPage: group", page.chainGroup, "waits for the end of the refresh of the lists");
                chainTimeout.restart();
                return;
            }
            if (page.chainReport === "done") {
                // it went to its end: counted, the model will show it
                console.info("SoukSourcesPage: group", page.chainGroup, "- the model does not show the change of", page.chainWaitingFor, "yet; it went to its end: the group goes on");
                page.chainQueue = page.chainQueue.slice(1);
                page.chainWaitingFor = "";
                page.chainReport = "";
                page.continueChain();
                return;
            }
            console.info("SoukSourcesPage: group", page.chainGroup, "- nothing was said of the change of", page.chainWaitingFor, "for", page.chainQuietMs / 1000, "s");
            page.endChain(false);
        }
    }

    // --- Flathub: one switch (owner, 2026-12-12) --------------------------------

    // "On" means the remote named flathub is there and enabled; turning it on
    // adds it (or enables it when it is there but off), turning it off removes
    // it. There is no "Add Flathub" button any more. Adding takes time (a
    // password, then the list of the applications of Flathub is downloaded):
    // the line is busy until the remote shows in the model, a message of the
    // backend says it failed, or three minutes have passed.
    //
    // The name of the backend is a property so that the keyboard tests can
    // point the line at the dummy backend.
    property string flathubBackendName: "flatpak-backend"
    readonly property Discover.AbstractSourcesBackend flathubBackend:
        sourcesBackends.find(backend => backend.resourcesBackend?.name === flathubBackendName) ?? null
    readonly property var flathubSource: {
        revision;
        for (let row = 0; row < registry.count; row++) {
            const source = registry.objectAt(row);
            if (source && source.sourceId === "flathub" && source.sourcesBackend === flathubBackend) {
                return source;
            }
        }
        return null;
    }
    readonly property bool flathubOn: flathubSource !== null && flathubSource.on
    property bool flathubAdding: false

    onFlathubSourceChanged: {
        if (flathubAdding && flathubSource !== null) {
            endFlathubAdding("Flathub is in the list of the remotes");
        }
    }

    function setFlathub(wanted: bool, scopeChosen = false): void {
        if (flathubAdding || flathubBackend === null) {
            return;
        }
        if (!wanted) {
            if (flathubSource !== null) {
                console.info("SoukSourcesPage: Flathub off: removing the remote");
                // false: refused (the backend says why), or the backend first asks about the
                // applications that were installed from it (sourceProceedDialog below)
                flathubBackend.removeSource("flathub");
            }
            return;
        }
        if (flathubSource !== null) {
            console.info("SoukSourcesPage: Flathub on: the remote is there, enabling it");
            Discover.SourcesModel.setData(Discover.SourcesModel.index(flathubSource.index, 0), Qt.Checked, Qt.CheckStateRole);
            return;
        }
        // Where the remote goes is asked first (lot 12, point 12), unless the caller already knows
        if (!scopeChosen) {
            flathubScopeDialog.open();
            return;
        }
        console.info("SoukSourcesPage: Flathub on: adding the remote,",
                     DiscoverApp.DiscoverSettings.flatpakForAllUsers ? "for the whole computer" : "for this user only");
        flathubAdding = true;
        flathubTimeout.restart();
        // The backend of Flatpak has an action for it, which knows the address of Flathub
        const action = Array.from(flathubBackend.actions).find(candidate => candidate.objectName === "flathub");
        if (action) {
            action.trigger();
        } else if (!flathubBackend.addSource("flathub")) {
            endFlathubAdding("the backend refused");
        }
    }

    function endFlathubAdding(why: string): void {
        if (flathubAdding) {
            console.info("SoukSourcesPage: adding Flathub is over:", why);
            flathubTimeout.stop();
            flathubAdding = false;
        }
    }

    // "For me only" or "for the whole computer" (owner, 2026-12-12). An application of Flatpak is
    // installed where its remote is (FlatpakScope.h), so the question is asked once, when Flathub
    // is added: the answer is the setting the Flatpak backend reads when it adds a remote.
    // For the scripts of tools/tests/
    readonly property alias flathubScopeDialog: flathubScopeDialog

    Kirigami.PromptDialog {
        id: flathubScopeDialog

        objectName: "flathubScopeDialog"
        parent: page.QQC2.Overlay.overlay
        implicitWidth: Kirigami.Units.gridUnit * 26
        title: i18ndc("emporium", "@title:window", "Where to Install Flatpak Applications")
        standardButtons: Kirigami.Dialog.Ok | Kirigami.Dialog.Cancel

        // Lot 13 (owner, 2026-12-15): always the recommended choice, not the last answer. The
        // question is only asked when Flathub is added, and the last answer was shown under a
        // text that recommends the other one.
        onOpened: {
            forMeOnly.checked = true;
            forAllUsers.checked = false;
            forMeOnly.forceActiveFocus(Qt.PopupFocusReason);
        }
        onAccepted: {
            DiscoverApp.DiscoverSettings.flatpakForAllUsers = forAllUsers.checked;
            page.setFlathub(true, true);
        }

        ColumnLayout {
            spacing: Kirigami.Units.largeSpacing

            Keys.onReturnPressed: flathubScopeDialog.accept()
            Keys.onEnterPressed: flathubScopeDialog.accept()

            QQC2.ButtonGroup {
                id: scopeGroup
            }

            QQC2.RadioButton {
                id: forMeOnly

                objectName: "flatpakForMeOnly"
                Layout.fillWidth: true
                QQC2.ButtonGroup.group: scopeGroup
                text: i18ndc("emporium", "@option:radio where Flatpak applications are installed", "For me only (recommended)")
                // The arrows go from one choice to the other (the sentences between them are
                // in the way of the navigation the two buttons would have side by side)
                Keys.onDownPressed: {
                    forAllUsers.checked = true;
                    forAllUsers.forceActiveFocus(Qt.TabFocusReason);
                }
            }
            QQC2.Label {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 1.5
                wrapMode: Text.Wrap
                opacity: SoukStyle.secondaryTextOpacity
                text: i18ndc("emporium", "@info", "No password is asked. The other users of this computer do not get these applications.")
            }

            QQC2.RadioButton {
                id: forAllUsers

                objectName: "flatpakForAllUsers"
                Layout.fillWidth: true
                QQC2.ButtonGroup.group: scopeGroup
                text: i18ndc("emporium", "@option:radio where Flatpak applications are installed", "For the whole computer")
                Keys.onUpPressed: {
                    forMeOnly.checked = true;
                    forMeOnly.forceActiveFocus(Qt.TabFocusReason);
                }
            }
            QQC2.Label {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 1.5
                wrapMode: Text.Wrap
                opacity: SoukStyle.secondaryTextOpacity
                text: i18ndc("emporium", "@info", "Every user gets these applications. The administrator password is asked for each installation.")
            }

            QQC2.Label {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                wrapMode: Text.Wrap
                text: i18ndc("emporium", "@info", "This is chosen once, when Flathub is added. To change it later, turn Flathub off and on again.")
            }
        }
    }

    Timer {
        id: flathubTimeout
        interval: 180000
        onTriggered: page.endFlathubAdding("no answer after three minutes")
    }

    // A failure to add a source is told by the backend of the applications, as a message
    Connections {
        target: Discover.ResourcesModel
        enabled: page.flathubAdding
        function onPassiveMessage(message) {
            page.endFlathubAdding("the backend said: " + message);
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
            // Lot 22: the description as the other texts that come second (SoukStyle.qml)
            descriptionItem.color: Kirigami.Theme.textColor
            descriptionItem.opacity: SoukStyle.secondaryTextOpacity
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

    // Whether this page is one of the pages of the window (the current one, or under it)
    function inWindow(): bool {
        const stack = applicationWindow().pageStack;
        for (let index = 0; index < stack.depth; index++) {
            if (stack.get(index) === page) {
                return true;
            }
        }
        return false;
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
                // A backend that does not say when a change ends reports a refused change this
                // way: stop a group there. PackageKit says it (sourceChangeReported): its group
                // stops at the end of the change, not at a message, which may be about another
                // call while the change still runs (group switch lot).
                if (page.chainGroup !== "" && page.chainReport === "") {
                    page.endChain(false);
                }
            }
            function onSourceChangeReported(sourceId: string, state: string): void {
                page.changeReported(sourceId, state);
            }
            function onProceedRequest(title, description) {
                // Lot 22: one question, asked by the page that is in the window. "Preferences"
                // is this same file, and a page of the menu stays alive once it was opened:
                // each of them opened a sheet for the same question, one over the other, and
                // the backend got an answer per sheet (found by the keyboard path "The other
                // sheets take the keyboard…").
                if (!page.inWindow()) {
                    console.info("SoukSourcesPage: a backend asks a question; this page is not in the window and leaves it to the one that is");
                    return;
                }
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
            // The backend whose card starts with the switch of Flathub
            readonly property bool hasFlathub: backend === page.flathubBackend

            Layout.fillWidth: true
            spacing: 0
            visible: !page.generalTab && (isFlatpak || hasFlathub || !page.hasGroups(backend))

            // Its other sources are listed under the switch, unless the main page shows this
            // backend as groups (never the case of the Flatpak backend; the dummy backend of the
            // tests and of the screenshots, when the line of Flathub is pointed at it)
            readonly property bool listsSources: isFlatpak || !page.hasGroups(backend)

            FormCard.FormHeader {
                title: backendItem.hasFlathub ? "Flatpak" : backendItem.resourcesBackend.displayName
            }

            FormCard.FormCard {
                SoukSwitchRow {
                    objectName: "flathub"
                    visible: backendItem.hasFlathub
                    // The logo of Flatpak that the Flatpak backend of Discover installs
                    icon.name: "flatpak-discover"
                    monochromeIcon: true
                    text: "Flathub"
                    description: page.flathubAdding
                        ? i18ndc("emporium", "@info shown while Flathub is being added", "Adding Flathub: the list of its applications is being downloaded…")
                        : SoukSourceLabels.describe("flathub").description
                    on: page.flathubOn
                    busy: page.flathubAdding
                    onToggled: page.setFlathub(!on)
                    // Lot 13 (owner, 2026-12-15): no "View Applications" button here, judged useless
                }

                Repeater {
                    model: Discover.SourcesModel

                    delegate: SoukSourceDelegate {
                        backend: backendItem.backend
                        // Flathub is the switch above
                        hiddenIds: backendItem.hasFlathub ? ["flathub"] : []
                        shown: backendItem.listsSources
                    }
                }

                // Lot 14 (owner, 2026-12-16): says that a repository is being added until its line
                // comes, which is when its catalog is downloaded
                SoukAddingSourceRow {
                    id: addingRow

                    objectName: "addingSource"
                    backend: backendItem.backend
                }

                // Lot 13 (owner, 2026-12-15): another Flatpak repository, from its address or from a
                // .flatpakrepo file, without going through the advanced settings (the dialog of lot 12)
                FormCard.FormButtonDelegate {
                    // Lot 22: the description as the other texts that come second (SoukStyle.qml)
                    descriptionItem.color: Kirigami.Theme.textColor
                    descriptionItem.opacity: SoukStyle.secondaryTextOpacity
                    objectName: "addFlatpakRepo"
                    visible: backendItem.hasFlathub && backendItem.backend.supportsAdding
                    icon.name: "list-add"
                    text: i18n("Add Source…")
                    description: i18ndc("emporium", "@info", "Another Flatpak repository, from its address or from a .flatpakrepo file.")
                    onClicked: addFlatpakRepoDialogComponent.createObject(applicationWindow(), {
                        displayName: backendItem.resourcesBackend.displayName,
                    }).open()

                    Component {
                        id: addFlatpakRepoDialogComponent
                        SoukAddFlatpakRepoDialog {
                            source: backendItem.backend
                            onAdding: address => addingRow.start(address)
                            onClosed: destroy()
                        }
                    }
                }

                // Other actions of the backend ("Add Flathub" is the switch above)
                Repeater {
                    model: backendItem.backend.actions

                    delegate: FormCard.FormButtonDelegate {
                        required property Discover.DiscoverAction modelData

                        visible: modelData.visible && backendItem.listsSources && !(backendItem.hasFlathub && modelData.objectName === "flathub")
                        enabled: modelData.enabled
                        icon.name: modelData.iconName
                        text: modelData.text
                        onClicked: modelData.trigger()
                    }
                }
            }
        }
    }

    // Lot 16: the sign of loading, where the cards of the repositories will come
    RowLayout {
        objectName: "repositoriesLoading"

        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Kirigami.Units.gridUnit
        visible: page.repositoriesLoading
        spacing: Kirigami.Units.largeSpacing

        Accessible.role: Accessible.StaticText
        Accessible.name: repositoriesLoadingLabel.text

        QQC2.BusyIndicator {
            implicitWidth: Kirigami.Units.iconSizes.medium
            implicitHeight: Kirigami.Units.iconSizes.medium
            running: page.repositoriesLoading
        }
        QQC2.Label {
            id: repositoriesLoadingLabel
            text: i18nc("State being fetched", "Loading…")
            textFormat: Text.PlainText
            opacity: SoukStyle.secondaryTextOpacity
            Accessible.ignored: true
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
                        // "" unless its last click stopped before the end (group switch lot)
                        readonly property string stopText: page.stopText(modelData)

                        Layout.fillWidth: true
                        spacing: 0

                        // kind "always": an information; a button only when a part of it is off
                        FormCard.FormTextDelegate {
                            // Lot 22: the description as the other texts that come second (SoukStyle.qml)
                            descriptionItem.color: Kirigami.Theme.textColor
                            descriptionItem.opacity: SoukStyle.secondaryTextOpacity
                            objectName: "groupInfo-" + groupItem.modelData
                            visible: groupItem.group.kind === "always"
                            icon.name: groupItem.groupState === "on" ? "emblem-checked" : "dialog-warning"
                            text: groupItem.group.name
                            description: groupItem.working ? groupItem.workingText
                                : groupItem.stopText.length > 0 ? groupItem.stopText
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

                        // kind "switch": one switch for all the sources of the group. It moves once,
                        // when the whole group has changed, and shows at once that work has started,
                        // with the count next to it (SoukSwitchRow.qml; owner, 2026-12-12).
                        SoukSwitchRow {
                            id: groupSwitch

                            objectName: "group-" + groupItem.modelData
                            visible: groupItem.group.kind === "switch"
                            text: groupItem.group.name
                            description: groupItem.stopText.length > 0 ? groupItem.group.description + "\n" + groupItem.stopText
                                : groupItem.groupState === "mixed" && !groupItem.working
                                ? i18ndc("emporium", "@info %1 is the description of a group of repositories", "%1\nOnly a part of it is on: a click turns all of it on.", groupItem.group.description)
                                : groupItem.group.description
                            on: groupItem.groupState === "on"
                            busy: groupItem.working
                            busyText: page.chainTotal > 1
                                ? i18ndc("emporium", "@info:status next to a switch: which repository of a group is being changed, e.g. 2 of 4", "%1 of %2",
                                         Math.min(page.chainDone + 1, page.chainTotal), page.chainTotal)
                                : ""
                            // "mixed" and "off" lead to "on"; "on" leads to "off"; after a stop before the
                            // end, a click goes on with the rest (group switch lot)
                            onToggled: page.applyGroup(groupItem.modelData, page.clickWants(groupItem.modelData))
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
            // Lot 22: the description as the other texts that come second (SoukStyle.qml)
            descriptionItem.color: Kirigami.Theme.textColor
            descriptionItem.opacity: SoukStyle.secondaryTextOpacity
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
