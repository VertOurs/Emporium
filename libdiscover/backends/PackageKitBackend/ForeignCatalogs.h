/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QDir>
#include <QFileInfo>
#include <QString>
#include <QStringList>
#include <algorithm>

/**
 * The AppStream catalogs of the Flatpak remotes, as far as the PackageKit
 * backend is concerned.
 *
 * The AppStream pool of the PackageKit backend also reads them (seen in a
 * mageia:10 container on 2026-12-15, AppStream 1.1.1: with Flathub added for
 * the user, the pool has 5144 components, org.mozilla.firefox of Flathub
 * among them). PackageAliases::adopt() needs them: it is how the Firefox of
 * Mageia, an RPM without AppStream metadata, gets a description.
 *
 * The pool is loaded when the program starts. A remote added later (the
 * switch of Flathub on the Sources page), or whose catalog is downloaded for
 * the first time a few seconds after the start, is not seen until the pool
 * is loaded again. stamp() names the catalogs that exist;
 * PackageKitBackend.cpp adds it to the stamp of the system catalog, which it
 * compares after each refresh of the package lists: when a catalog has
 * appeared or gone away, the pool is loaded again.
 *
 * Who can write these directories: the user (~/.local/share/flatpak) and
 * root (/var/lib/flatpak), through Flatpak. Nothing is parsed here: only the
 * existence of files is read, for at most maxRemotes remotes per directory
 * and maxArchitectures architectures per remote. Not the sizes or the dates:
 * a catalog that is only updated does not make every list search again.
 */
namespace ForeignCatalogs
{
constexpr int maxRemotes = 16;
constexpr int maxArchitectures = 4;

/**
 * The directory of the Flatpak installation of the user, as Flatpak finds it
 * (flatpak_get_user_base_dir_location() in common/flatpak-dir.c of Flatpak
 * 1.16.6: the variable FLATPAK_USER_DIR when it is set, otherwise "flatpak"
 * under GLib's g_get_user_data_dir(), that is under XDG_DATA_HOME, or
 * ~/.local/share when that variable is not set: the XDG base directory
 * specification).
 *
 * Lot 14: not QStandardPaths. With "emporium --test" Qt is in its test mode
 * and answers ~/.qttest/share, where Flatpak writes nothing: on the bench no
 * catalog was ever found, and a catalog that appeared while the program ran
 * changed nothing. The three values come from the environment of the user
 * who starts the program; a relative one is not used.
 */
inline QString userInstallation(const QString &flatpakUserDir, const QString &xdgDataHome, const QString &home)
{
    if (QDir::isAbsolutePath(flatpakUserDir)) {
        return QDir::cleanPath(flatpakUserDir);
    }
    const QString data = QDir::isAbsolutePath(xdgDataHome) ? xdgDataHome : home + QLatin1String("/.local/share");
    return QDir::cleanPath(data + QLatin1String("/flatpak"));
}

/// Where Flatpak keeps the catalogs of its remotes: <root>/<remote>/<architecture>/active/
inline QStringList roots()
{
    return {
        userInstallation(qEnvironmentVariable("FLATPAK_USER_DIR"), qEnvironmentVariable("XDG_DATA_HOME"), QDir::homePath()) + QLatin1String("/appstream"),
        QStringLiteral("/var/lib/flatpak/appstream"),
    };
}

/// One line per catalog found under @p roots, in a stable order
inline QString stamp(const QStringList &roots)
{
    QString ret;
    for (const QString &root : roots) {
        const QFileInfoList remotes = QDir(root).entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
        for (qsizetype i = 0; i < std::min<qsizetype>(remotes.size(), maxRemotes); ++i) {
            const QFileInfoList architectures = QDir(remotes.at(i).filePath()).entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
            for (qsizetype j = 0; j < std::min<qsizetype>(architectures.size(), maxArchitectures); ++j) {
                for (const char *name : {"appstream.xml.gz", "appstream.xml"}) {
                    const QFileInfo catalog(architectures.at(j).filePath() + QLatin1String("/active/") + QLatin1String(name));
                    if (catalog.isFile()) {
                        ret += catalog.filePath() + u'\n';
                        break;
                    }
                }
            }
        }
    }
    return ret;
}

inline QString stamp()
{
    return stamp(roots());
}
}
