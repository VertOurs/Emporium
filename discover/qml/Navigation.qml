/*
 *  SPDX-FileCopyrightText: 2012 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *  SPDX-FileCopyrightText: 2023 ivan tkachenko <me@ratijas.tk>
 *  SPDX-FileCopyrightText: 2026 VertOurs (changes for Emporium, see CHANGELOG.md)
 *
 *  SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma Singleton

import QtQml
import org.kde.discover as Discover
import org.kde.discover.app as DiscoverApp

QtObject {
    // Initialized from C++
    property SoukWindow window

    function clearStack() {
        window.currentTopLevel = "";
        window.pageStack.clear();
    }

    function openApplicationListSource(origin: string) {
        openApplicationList({
            originFilter: origin,
            title: origin,
            allBackends: true,
        });
    }

    function openApplicationMime(mime: string) {
        clearStack();

        const mimeTypeComment = app.mimeTypeComment(mime);
        openApplicationList({
            mimeTypeFilter: mime,
            title: i18n("Resources for '%1'", mimeTypeComment),
        });
    }

    function openCategory(category: string, search = "") {
        clearStack()
        // Emporium (2026): the category page with the sub-category chips
        const page = window.pageStack.push(Qt.resolvedUrl("SoukCategoryPage.qml"), { category, search });
        if (search === "") {
            page.clearSearch();
        }
    }

    function openApplicationList(props) {
        // Emporium (2026): no stars in the lists while reviews are off
        if (props.showRating === undefined) {
            props.showRating = DiscoverApp.DiscoverSettings.showReviews;
        }
        const page = window.pageStack.push(Qt.resolvedUrl("ApplicationsListPage.qml"), props);
        if (props.search === "") {
            page.clearSearch();
        }
    }

    function openApplication(application: Discover.AbstractResource) {
        console.assert(application)
        window.pageStack.push(Qt.resolvedUrl("SoukApplicationPage.qml"), { application })
    }

    function openExtends(extending: string, appname: string) {
        window.pageStack.push(Qt.resolvedUrl("ApplicationsListPage.qml"), {
            extending,
            title: i18n("Addons for %1", appname),
        });
    }

    function openHome() {
        if (window.globalDrawer.currentSubMenu) {
            window.globalDrawer.resetMenu();
        }
        clearStack();
        const pageUrl = Qt.resolvedUrl(window.topBrowsingComp);
        const page = window.pageStack.push(pageUrl);
        page.clearSearch()
    }
}
