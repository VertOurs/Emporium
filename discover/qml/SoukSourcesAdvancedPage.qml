/*
 *   SPDX-FileCopyrightText: 2012-2025 Aleix Pol Gonzalez, Nate Graham, ivan tkachenko, Carl Schwan and the other authors of SourcesPage.qml (git log of KDE Discover)
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-or-later
 */

// A few of its lines come from discover/qml/SourcesPage.qml of KDE Discover,
// tag v6.6.7 (the card of a backend and its actions). SourcesPage.qml has no
// licence header upstream: the licence above is the project licence that
// org.kde.discover.appdata.xml declares (GPL-2.0+), as for SoukWindow.qml.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

/*
 * "Advanced Settings" of the Sources page: every source of every backend,
 * one switch each, as SourcesPage.qml of Discover listed them, with the
 * buttons that order, add and remove sources. It replaces the "Show all
 * repositories" switch of the first Sources page of Emporium.
 *
 * Each line has a name and a sentence in plain words when
 * SoukSourceLabels.qml knows the source, and its technical name in small
 * letters. Here a repository can be on without its updates: this page is
 * for whoever knows what that means.
 *
 * The page is pushed on top of SoukSourcesPage.qml, which stays alive under
 * it and keeps showing what the backends say or ask while a source changes.
 */
FormCard.FormCardPage {
    id: page

    // The header search field filters the sources, as in SourcesPage.qml
    property string search
    // The backend whose "Add Source…" asks for an address or a .flatpakrepo file
    property string flatpakBackendName: "flatpak-backend"
    readonly property string name: title

    title: i18ndc("emporium", "@title:window", "Sources: Advanced Settings")

    Component.onCompleted: Qt.callLater(Discover.SourcesModel.showingNow)

    // The backends that have sources, Flatpak first, as on the Sources page
    readonly property list<Discover.AbstractSourcesBackend> sourcesBackends: {
        const backends = Array.from(Discover.SourcesModel.sources);
        const rank = backend => backend.resourcesBackend?.name === "flatpak-backend" ? 0 : 1;
        return backends.sort((left, right) => rank(left) - rank(right));
    }

    FormCard.FormCard {
        Layout.topMargin: Kirigami.Units.gridUnit

        FormCard.FormTextDelegate {
            // Lot 22: the description as the other texts that come second (SoukStyle.qml)
            descriptionItem.color: Kirigami.Theme.textColor
            descriptionItem.opacity: SoukStyle.secondaryTextOpacity
            text: i18ndc("emporium", "@info", "For people who know what a repository is")
            description: i18ndc("emporium", "@info", "The Sources page turns the usual repositories on and off together with their updates. Here each one has its own switch.")
            descriptionItem.wrapMode: Text.Wrap
        }
    }

    Repeater {
        model: page.sourcesBackends

        delegate: ColumnLayout {
            id: backendItem

            required property Discover.AbstractSourcesBackend modelData
            readonly property Discover.AbstractSourcesBackend backend: modelData
            readonly property Discover.AbstractResourcesBackend resourcesBackend: backend.resourcesBackend

            Layout.fillWidth: true
            spacing: 0

            Component {
                id: addSourceDialogComponent
                AddSourceDialog {
                    source: backendItem.backend
                    onClosed: destroy()
                }
            }
            // Flatpak: an address or a .flatpakrepo file (lot 12)
            Component {
                id: addFlatpakRepoDialogComponent
                SoukAddFlatpakRepoDialog {
                    source: backendItem.backend
                    onAdding: address => addingRow.start(address)
                    onClosed: destroy()
                }
            }
            // The name of the backend is a property of the page so that the keyboard tests can
            // open the Flatpak dialog on the dummy backend
            readonly property bool addsFlatpakRepos: backendItem.resourcesBackend.name === page.flatpakBackendName

            FormCard.FormHeader {
                title: backendItem.resourcesBackend.displayName
            }

            FormCard.FormCard {
                Repeater {
                    model: Discover.SourcesModel

                    delegate: SoukSourceDelegate {
                        backend: backendItem.backend
                        advanced: true
                        filter: page.search
                    }
                }

                // Lot 14: says that a Flatpak repository is being added until its line comes
                SoukAddingSourceRow {
                    id: addingRow

                    objectName: "addingSource-" + backendItem.resourcesBackend.name
                    backend: backendItem.backend
                }

                FormCard.FormButtonDelegate {
                    // Lot 22: the description as the other texts that come second (SoukStyle.qml)
                    descriptionItem.color: Kirigami.Theme.textColor
                    descriptionItem.opacity: SoukStyle.secondaryTextOpacity
                    visible: backendItem.backend.supportsAdding
                    icon.name: "list-add"
                    objectName: "addSource-" + backendItem.resourcesBackend.name
                    text: i18n("Add Source…")
                    description: backendItem.addsFlatpakRepos
                        ? i18ndc("emporium", "@info", "Another Flatpak repository, from its address or from a .flatpakrepo file.")
                        : ""
                    onClicked: (backendItem.addsFlatpakRepos ? addFlatpakRepoDialogComponent : addSourceDialogComponent).createObject(applicationWindow(), {
                        displayName: backendItem.resourcesBackend.displayName,
                    }).open()
                }
            }
        }
    }
}
