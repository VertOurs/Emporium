/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover
import org.kde.discover.app as DiscoverApp

/*
 * The "Installed" page: InstalledPage.qml (Discover v6.5.6) with another
 * delegate. The list, its sorting, the search and the messages are the ones
 * of ApplicationsListPage.qml.
 */
ApplicationsListPage {
    id: page

    stateFilter: Discover.AbstractResource.Installed
    // The linter cannot resolve this alias of ApplicationsListPage.qml (same line in InstalledPage.qml)
    // qmllint disable incompatible-type
    allBackends: true
    // qmllint enable incompatible-type
    sortProperty: "installedPageSorting"
    sortRole: DiscoverApp.DiscoverSettings.installedPageSorting

    name: i18n("Installed")
    compact: true
    showRating: false
    showSize: true
    canNavigate: false

    listHeader: null
    listDelegate: SoukInstalledDelegate {}
}
