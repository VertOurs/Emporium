/*
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.kirigami as Kirigami

/*
 * Souk has no sidebar, but upstream pages and Navigation.qml still call a few
 * functions of DiscoverDrawer through window.globalDrawer. This drawer is never
 * shown: it only keeps that small API alive and forwards it to the header.
 */
Kirigami.OverlayDrawer {
    id: stub

    // The SoukHeader that owns the search field
    required property Item searchHeader

    // DiscoverDrawer API used by upstream QML
    readonly property var currentSubMenu: null

    function resetMenu(): void {
    }

    function suggestSearchText(text: string): void {
        stub.searchHeader.suggestSearchText(text);
    }

    function forceSearchFieldFocus(): void {
        stub.searchHeader.forceSearchFieldFocus();
    }

    enabled: false
    interactive: false
    handleVisible: false
    modal: true
    drawerOpen: false
}
