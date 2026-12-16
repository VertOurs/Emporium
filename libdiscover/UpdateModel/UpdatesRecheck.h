/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

// Included at the end of UpdateModel.cpp (a file of KDE), which has the
// headers used here.

#include "UpdatesRecheckPolicy.h"

/**
 * Emporium (lot 14, point 5): the Updates page lists the updates a backend
 * knows, also when the page was opened while that backend was busy.
 *
 * Found at the end of lot 13, then by a scenario (rpm-update): opened while
 * the PackageKit backend was adding applications (Explore loading its
 * selection, the answers of a search), the page said "Up to date" although
 * the tab said "Updates (1)", until "Refresh" (F5) was pressed.
 *
 * Why: PackageKitBackend::upgradeablePackages() (from Discover) answers
 * nothing while the backend has applications to add. The list of the page
 * is read when the page opens and each time ResourcesModel announces that
 * the number of updates changed. ResourcesModel keeps that number and only
 * announces a change of it: it was 1 before the page opened and 1 once the
 * backend had finished, so nothing made the page read its list again.
 *
 * The backends do say when their updates may have changed
 * (AbstractResourcesBackend::updatesCountChanged(), which PackageKit emits
 * each time it has finished adding applications). UpdateModel now listens
 * to each backend, and reads its list again when a backend says it has
 * updates and no row of the list is one of its own
 * (UpdatesRecheckPolicy::missesBackend()). Only then: reading the list
 * again resets what the user ticked, and a list that has the rows of the
 * backend has nothing to gain.
 */
void UpdateModel::watchBackends()
{
    // The backends that are loaded later are announced; a backend is only connected once
    connect(ResourcesModel::global(), &ResourcesModel::backendsChanged, this, &UpdateModel::watchBackends, Qt::UniqueConnection);
    const auto backends = ResourcesModel::global()->backends();
    for (AbstractResourcesBackend *backend : backends) {
        connect(backend, &AbstractResourcesBackend::updatesCountChanged, this, &UpdateModel::recheckBackends, Qt::UniqueConnection);
    }
}

void UpdateModel::recheckBackends()
{
    if (!m_updates) {
        return;
    }
    const auto backends = ResourcesModel::global()->backends();
    for (AbstractResourcesBackend *backend : backends) {
        const auto rows = std::count_if(m_resources.cbegin(), m_resources.cend(), [backend](AbstractResource *resource) {
            return resource->backend() == backend;
        });
        const int known = backend->updatesCount();
        if (UpdatesRecheckPolicy::missesBackend(known, static_cast<int>(rows), m_updates->isProgressing())) {
            qCInfo(LIBDISCOVER_LOG) << "UpdateModel:" << backend->name() << "knows" << known
                                    << "update(s) and the list has none of its own - reading the updates again";
            activityChanged();
            return;
        }
    }
}
