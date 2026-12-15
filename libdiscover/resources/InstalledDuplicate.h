/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

// Included at the end of ResourcesProxyModel.cpp (a file of KDE), which has
// installedKey() and the headers used here.

/**
 * Emporium (lot 12): the installed source first, also when the list learns
 * late that it is installed.
 *
 * A list keeps one entry per application (removeDuplicates()), chosen by
 * PreferredDuplicate.h when the sources arrive. A search of the PackageKit
 * backend sends its applications before PackageKit has said which are
 * installed (PKResultsStream::sendResources(), waitForResolved false): at
 * that moment the RPM of kcolorchooser is "not installed", the Flathub entry
 * wins, and the RPM is left out of the list. When its state arrives, nothing
 * looked at the list again (seen on Mageia 10 with the real backends,
 * 2026-12-14: one entry, "from Flathub", although the RPM was installed).
 *
 * refreshResource() calls this for a resource that changed and is not in
 * the list: if it is installed, passes the filters of the list and is the
 * same application as an entry that is not installed, it takes that place.
 */
void ResourcesProxyModel::showInstalledDuplicate(AbstractResource *resource)
{
    if (m_filters.allBackends || !resource->isInstalled() || resource->appstreamId().isEmpty() || !m_filters.shouldFilter(resource)) {
        return;
    }
    const QString key = installedKey(resource->appstreamId());
    for (qsizetype row = 0, count = m_displayedResources.size(); row < count; ++row) {
        AbstractResource *shown = m_displayedResources.at(row).resource;
        if (shown == resource || shown->appstreamId().isEmpty() || installedKey(shown->appstreamId()) != key) {
            continue;
        }
        if (PreferredDuplicate::replaces(resource, shown, ResourcesModel::global()->currentApplicationBackend())) {
            qCInfo(LIBDISCOVER_LOG) << "ResourcesProxyModel:" << resource->name() << "is installed from" << resource->displayOrigin()
                                    << "- shown instead of the entry from" << shown->displayOrigin();
            m_displayedResources[row].resource = resource;
            // The rows of a Qt model are counted with an int
            const QModelIndex position = index(static_cast<int>(row), 0);
            Q_EMIT dataChanged(position, position);
        }
        return;
    }
}
