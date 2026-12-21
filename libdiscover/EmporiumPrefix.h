/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "EmporiumPrefixDirs.h"

#include <KLocalizedString>
#include <QCoreApplication>
#include <QFileInfo>
#include <QStandardPaths>

/**
 * Emporium (lot 15): the program finds its own parts where it is installed.
 *
 * The RPM package installs Emporium in a prefix of its own,
 * /usr/lib64/emporium, next to the package "discover" of Mageia, whose
 * files have the same names under /usr. No standard path leads to that
 * prefix. A launcher could set QT_PLUGIN_PATH and XDG_DATA_DIRS, but every
 * application started from Emporium would inherit them (KIO passes the
 * environment of the program to what it starts) and, for one, Discover
 * would then load the plugins and the data of Emporium.
 *
 * So the program is told at build time where it is installed
 * (EmporiumPrefixDirs.h, the install directories of CMake) and looks there
 * first, without any environment variable:
 * - the libraries: the RUNPATH of the program (discover/CMakeLists.txt),
 * - the plugins of the backends and the translation catalogues:
 *   useOwnDirectories(),
 * - the data files (the categories, the selection, the applications known
 *   under two names): locateData().
 *
 * The directories are compiled in, not read from outside: nobody but who
 * builds the program chooses them.
 */
namespace EmporiumPrefix
{
/// Called once by main(), after the application object exists and before the first translated text
inline void useOwnDirectories()
{
    // First in the list: QPluginLoader takes "discover/<name>" from here before the directory of Qt
    QCoreApplication::addLibraryPath(QStringLiteral(EMPORIUM_PLUGIN_DIR));
    // KLocalizedString looks here before the data directories; the three domains of the program
    for (const char *domain : {"emporium", "plasma-discover", "libdiscover"}) {
        KLocalizedString::addDomainLocaleDir(domain, QStringLiteral(EMPORIUM_LOCALE_DIR));
    }
}

/**
 * The file @p name ("libdiscover/categories/…") as
 * QStandardPaths::locate(GenericDataLocation) finds it, with the data
 * directory of this build, @p ownDir, searched right after the directory
 * of the user and before the ones of the system. Empty when there is none.
 */
inline QString locateData(const QString &name, const QString &ownDir = QStringLiteral(EMPORIUM_DATA_DIR))
{
    if (name.isEmpty()) {
        return {};
    }
    QString ofUser = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QLatin1Char('/') + name;
    if (QFileInfo::exists(ofUser)) {
        return ofUser;
    }
    QString own = ownDir + QLatin1Char('/') + name;
    if (QFileInfo::exists(own)) {
        return own;
    }
    return QStandardPaths::locate(QStandardPaths::GenericDataLocation, name);
}
}
