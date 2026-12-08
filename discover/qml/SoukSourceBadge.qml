/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * A small label that says which kind of package an application is: "Flatpak"
 * or "RPM" (the packages of the distribution, through PackageKit), or the
 * name of its backend for anything else (add-ons, firmware).
 */
QQC2.Control {
    id: root

    required property Discover.AbstractResource application

    readonly property string backendName: application?.backend?.name ?? ""
    readonly property string text: {
        switch (backendName) {
        case "flatpak-backend":
            // Names of package formats: not translated
            return "Flatpak";
        case "packagekit-backend":
            return "RPM";
        default:
            return application?.backend?.displayName ?? "";
        }
    }
    // Colours of the colour scheme: one per kind, so that a list can be scanned
    readonly property color tint: backendName === "flatpak-backend" ? Kirigami.Theme.highlightColor
        : (backendName === "packagekit-backend" ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor)

    visible: text.length > 0
    topPadding: Math.round(Kirigami.Units.smallSpacing / 2)
    bottomPadding: Math.round(Kirigami.Units.smallSpacing / 2)
    leftPadding: Kirigami.Units.largeSpacing
    rightPadding: Kirigami.Units.largeSpacing

    Accessible.role: Accessible.StaticText
    Accessible.name: i18ndc("emporium", "@info accessible name of the badge of an application, %1 is a package format such as 'Flatpak' or 'RPM'", "Source: %1", text)

    background: Rectangle {
        radius: height / 2
        color: Kirigami.ColorUtils.tintWithAlpha(Kirigami.Theme.backgroundColor, root.tint, 0.2)
    }

    contentItem: QQC2.Label {
        text: root.text
        font: Kirigami.Theme.smallFont
        color: Kirigami.ColorUtils.tintWithAlpha(root.tint, Kirigami.Theme.textColor, 0.5)
    }
}
