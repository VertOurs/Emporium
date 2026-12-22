/*
 *   SPDX-FileCopyrightText: 2022 Aleix Pol Gonzalez <aleixpol@kde.org>
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

import QtQuick
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

Kirigami.InlineMessage {
    id: root

    required property Discover.AbstractResource resource
    Discover.Activatable.active: resource.hasData && query.count.number === 0

    Layout.fillWidth: true
    // Emporium (lot 12): the sentence names what the button deletes, since the button is one verb
    text: i18ndc("emporium", "@info %1 is the name of an application", "%1 is no longer installed, but its settings and data are still on this computer.",
                 resource.name.replace(/</g, "&lt;")) // Emporium (lot 16): the label guesses its format; a name never holds a tag (discover/qml/SoukText.qml)
    height: visible ? implicitHeight : 0

    Discover.ResourcesProxyModel {
        id: query
        backendFilter: root.resource.backend
        resourcesUrl: "flatpak:" + root.resource.ref
        stateFilter: Discover.AbstractResource.Installed

        readonly property var p0: Connections {
            target: root.resource
            function onStateChanged() {
                query.invalidateFilter()
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            actions[0].enabled = true
        }
    }

    actions: [
        Kirigami.Action {
            icon.name: "delete"
            // Emporium (lot 12): one verb, as on the Remove button of an application (owner,
            // 2026-12-12). The sentence of the message says what is deleted. Discover: "Delete
            // settings and user data" ("Supprimer la configuration et les données utilisateur").
            text: i18ndc("emporium", "@action:button deletes the settings and the data that a removed Flatpak application left behind", "Delete")
            onTriggered: {
                enabled = false
                root.text = i18nd("libdiscover", "Clearing settings and user data…")
                root.resource.clearUserData()
            }
        }
    ]
}
