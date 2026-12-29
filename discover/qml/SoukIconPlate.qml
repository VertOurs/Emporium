/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.kirigami as Kirigami

/*
 * A light plate behind the icon of a font, in a dark colour scheme (lot 22,
 * part C1; V1 audit, UI-15).
 *
 * The icon of a font in the catalogue of the distribution is a sample of its
 * letters, black on a transparent background (the 26 fonts of the catalogue
 * of Mageia 10, 163 pictures of 164, counted on 28 Dec. 2026): on a dark
 * surface nothing could be seen. Put inside the icon, as its child, the
 * plate is drawn under it (z: -1) and a little larger, so that the letters
 * do not touch its edge:
 *
 *     Kirigami.Icon {
 *         source: application.icon
 *         SoukIconPlate { application: root.application }
 *     }
 *
 * It only shows for a font ("Fonts" is what the backends call the category,
 * AppPackageKitResource::hasCategory()) and only when the surface behind is
 * dark: in a light scheme nothing changes. Its colour is the colour of the
 * text, which is light where the background is dark, whatever the scheme.
 */
Rectangle {
    // The application the icon belongs to; null for an instant when a list changes
    required property var application

    readonly property bool font: application?.hasCategory("Fonts") ?? false
    readonly property bool dark: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    objectName: "iconPlate"
    anchors.fill: parent
    anchors.margins: parent ? -Math.round(parent.width / 12) : 0
    z: -1
    visible: font && dark
    radius: Kirigami.Units.cornerRadius
    color: Kirigami.Theme.textColor
}
