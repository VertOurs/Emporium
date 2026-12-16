/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

// Included at the end of PackageKitBackend.cpp (a file of KDE), which has
// the headers used here.

/**
 * Emporium (lot 14, point 6): the catalogs of the Flatpak remotes are
 * compared again as soon as another backend says its contents changed.
 *
 * Lot 13 gave Firefox, an RPM of Mageia without AppStream metadata, the
 * description the catalog of Flathub has for it (PackageAliases::adopt()),
 * and made PackageKitBackend::reloadCatalogIfChanged() load the AppStream
 * pool again when a catalog of a Flatpak remote appears (ForeignCatalogs.h).
 * But that comparison was only made after a refresh of the package lists:
 * right after Flathub was added on the Sources page, Firefox still had two
 * entries, until Emporium was started again.
 *
 * Every backend says when its contents changed
 * (AbstractResourcesBackend::contentsChanged()); the Flatpak backend does
 * when it has loaded the catalog of a remote, which is then on the disk.
 * The PackageKit backend now listens to the other backends and compares
 * its stamp at that moment: a few directories are listed, nothing is
 * loaded unless a catalog appeared or went away.
 */
void PackageKitBackend::watchOtherBackends()
{
    // The backends that are loaded later are announced; a backend is only connected once
    connect(ResourcesModel::global(), &ResourcesModel::backendsChanged, this, &PackageKitBackend::watchOtherBackends, Qt::UniqueConnection);
    const auto backends = ResourcesModel::global()->backends();
    for (AbstractResourcesBackend *backend : backends) {
        if (backend != this) {
            connect(backend, &AbstractResourcesBackend::contentsChanged, this, &PackageKitBackend::reloadCatalogIfChanged, Qt::UniqueConnection);
        }
    }
}
