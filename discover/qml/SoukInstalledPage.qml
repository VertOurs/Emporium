/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.discover as Discover
import org.kde.discover.app as DiscoverApp

/*
 * The "Installed" page: InstalledPage.qml (Discover v6.5.6) with another
 * delegate. The list, its sorting, the search and the messages are the ones
 * of ApplicationsListPage.qml.
 *
 * The list is in sections by type (owner's request, 2026-12-08: wallpapers,
 * add-ons and system packages were mixed with the applications): the
 * sections and their names are those of the Updates page
 * (UpdateModel::SectionRole). The chosen sorting applies within each one.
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

    // Names of the sections, from AbstractResource::Type (role "type" of
    // ResourcesProxyModel, a number): the strings of UpdateModel.cpp
    function sectionName(type: string): string {
        switch (Number(type)) {
        case Discover.AbstractResource.Application:
            return i18ndc("libdiscover", "@item:inlistbox", "Applications");
        case Discover.AbstractResource.Addon:
            return i18ndc("libdiscover", "@item:inlistbox", "Addons");
        case Discover.AbstractResource.ApplicationSupport:
            return i18ndc("libdiscover", "@item:inlistbox", "Application Support");
        default:
            return i18ndc("libdiscover", "@item:inlistbox", "System Software");
        }
    }

    Component {
        id: sectionHeader

        Kirigami.ListSectionHeader {
            id: sectionItem

            required property string section

            objectName: "installedSection"
            width: ListView.view ? ListView.view.width : implicitWidth
            text: page.sectionName(sectionItem.section)
        }
    }

    Component.onCompleted: {
        page.model.grouped = true;
        const view = page.flickable as ListView;
        view.section.property = "type";
        view.section.criteria = ViewSection.FullString;
        view.section.delegate = sectionHeader;
    }
}
