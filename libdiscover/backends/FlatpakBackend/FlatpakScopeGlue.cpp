/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include "FlatpakBackend.h"
#include "FlatpakResource.h"
#include "FlatpakScope.h"
#include "libdiscover_backend_flatpak_debug.h"

#include <KConfigGroup>
#include <KSharedConfig>

// Emporium (lot 12): the installation a new remote goes to. See FlatpakScope.h.
FlatpakInstallation *FlatpakBackend::preferredInstallationFor(const QVector<FlatpakInstallation *> &installations)
{
    // Written by the program for its user: emporiumrc, [Emporium] flatpakForAllUsers (discoversettings.kcfg)
    const bool forAllUsers = KConfigGroup(KSharedConfig::openConfig(), QStringLiteral("Emporium")).readEntry("flatpakForAllUsers", false);
    QList<bool> isUser;
    for (auto installation : installations) {
        isUser.append(flatpak_installation_get_is_user(installation));
    }
    const int index = FlatpakScope::preferredIndex(isUser, forAllUsers);
    Q_ASSERT(index >= 0);
    static int logged = -1;
    if (logged != index) {
        logged = index;
        qCInfo(LIBDISCOVER_BACKEND_FLATPAK_LOG) << "FlatpakScope: new remotes go to" << FlatpakResource::installationPath(installations.at(index))
                                                << (forAllUsers ? "(for the whole computer)" : "(for this user only)");
    }
    return installations.at(index);
}
