/*
 *   SPDX-FileCopyrightText: 2024 Aleix Pol Gonzalez <aleixpol@kde.org>
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

import QtQuick
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

Kirigami.InlineMessage {
    required property Discover.AbstractResource resource
    Discover.Activatable.active: true

    Layout.fillWidth: true
    // Emporium (lot 16): the label of an inline message guesses its format; a name never holds a tag (discover/qml/SoukText.qml)
    text: "Message on top " + resource.name.replace(/</g, "&lt;")
}
