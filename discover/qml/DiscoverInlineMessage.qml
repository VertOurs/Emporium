/*
 *   SPDX-FileCopyrightText: 2022 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin (changes for Emporium, see CHANGELOG.md)
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.discover as Discover

Loader {
    id: root

    property Discover.InlineMessage inlineMessage

    active: inlineMessage !== null

    sourceComponent: Kirigami.InlineMessage {
        id: message

        text: root.inlineMessage.message
        type: root.inlineMessage.type
        icon.name: root.inlineMessage.iconName
        position: Kirigami.InlineMessage.Position.Header

        Component {
            id: component
            ConvertDiscoverAction {}
        }
        actions: root.inlineMessage.actions.map(action => component.createObject(this, { action }))
        visible: true

        // Emporium: a message about work in progress (icon "view-refresh",
        // e.g. "Enabling the repositories for Emporium…") turns its icon, so
        // that one sees it is still working (owner's request, 2026-12-08).
        // Kirigami does not expose its icon item: it is looked up among the
        // children of the content (templates/InlineMessage.qml, KF 6.22); if
        // it is not found, the icon simply stays still.
        readonly property bool working: root.inlineMessage.iconName === "view-refresh" && Kirigami.Units.longDuration > 0
        readonly property Item iconItem: Array.from(message.contentItem?.children ?? []).find(child => child instanceof Kirigami.Icon) ?? null

        RotationAnimator {
            target: message.iconItem
            from: 0
            to: 360
            duration: Kirigami.Units.humanMoment
            loops: Animation.Infinite
            running: message.working && message.iconItem !== null && message.visible
            onRunningChanged: if (!running && message.iconItem) message.iconItem.rotation = 0
        }
    }
}
