/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "PackageAliases.h"
#include "libdiscover_backend_packagekit_debug.h"
#include <KService>
#include <QIcon>

/**
 * The icon of an installed application whose AppStream metadata names none.
 *
 * Owner's acceptance test of 2026-12-15: KColorChooser, installed from
 * Mageia, showed the generic icon of a package. Its only metadata on the
 * machine is the metainfo file of the RPM
 * (/usr/share/metainfo/org.kde.kcolorchooser.appdata.xml), which has no
 * <icon> (read in mageia:10): icons are added to a catalog by its generator,
 * and Mageia's catalog does not list this application (lot 12). The desktop
 * file the RPM installs says "Icon=kcolorchooser".
 *
 * So, when the metadata gave nothing: the icon of the theme that the
 * installed desktop file names (PackageAliases::firstService() finds the
 * file, PackageAliases::desktopFileIconName() accepts the name).
 * AppPackageKitResource.cpp, a file of KDE, calls this in one line.
 *
 * Who writes a desktop file of /usr/share/applications: root, through a
 * package. Only its Icon key is read, as a name of at most 128 plain
 * characters that the icon theme must have; a path is not followed.
 */
namespace InstalledDesktopIcon
{
/// @p fromMetadata, or the icon of the installed desktop file when @p fromMetadata is the generic one
inline QIcon orFromDesktopFile(const QIcon &fromMetadata, const QStringList &launchables, const QString &packageName)
{
    if (fromMetadata.name() != QLatin1String("package-x-generic")) {
        return fromMetadata;
    }
    const KService::Ptr service = PackageAliases::firstService(launchables, packageName, &KService::serviceByStorageId);
    if (!service) {
        return fromMetadata;
    }
    const QString name = PackageAliases::desktopFileIconName(service->icon(), [](const QString &icon) {
        return QIcon::hasThemeIcon(icon);
    });
    if (name.isEmpty()) {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "InstalledDesktopIcon:" << service->storageId() << "names no icon of the theme: the generic icon stays";
        return fromMetadata;
    }
    qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "InstalledDesktopIcon: the metadata of" << packageName << "has no icon - using" << name << "of"
                                               << service->storageId();
    return QIcon::fromTheme(name);
}
}
