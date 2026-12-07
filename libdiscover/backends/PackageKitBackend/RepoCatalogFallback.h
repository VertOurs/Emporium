/*
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QList>
#include <QString>
#include <QStringList>

/**
 * Use the AppStream catalogs PackageKit downloads when the system has none.
 *
 * The PackageKit backend only knows the applications of the AppStream
 * catalog of the distribution. Some distributions publish that catalog in
 * the metadata of their repositories and rely on the package manager to
 * install it where AppStream looks for it. On Mageia 10 this last step never
 * happens (its libdnf5 is built without AppStream support): PackageKit
 * downloads the catalog into its own cache and it stays there, so no
 * application is known, and Explore and Installed are empty.
 *
 * When, and only when, the system has no catalog at all, these functions
 * expose the files of PackageKit's cache in a private directory with the
 * layout AppStream expects, to be given to
 * AppStream::Pool::addExtraDataLocation().
 */
namespace RepoCatalogFallback
{
struct RepoCatalog {
    /// Name of the directory of the repository in PackageKit's cache
    QString repo;
    /// Its AppStream catalog (…-appstream.xml.gz)
    QString xml;
    /// Its archive of icons (…-appstream-icons.tar.gz), may be empty
    QString icons;

    bool operator==(const RepoCatalog &other) const = default;
};

/// Where PackageKit keeps the metadata of the repositories
QString packageKitCacheDir();

/// The directories in which AppStream looks for the catalog of the system
QStringList systemCatalogDirs();

/// Whether one of @p catalogDirs contains at least one catalog file
bool hasCatalog(const QStringList &catalogDirs);

/**
 * The catalogs found in @p cacheDir, sorted by repository.
 *
 * PackageKit has one directory per release of the distribution: the one of
 * @p releaseVersion is used if it exists, the most recent one otherwise.
 */
QList<RepoCatalog> find(const QString &cacheDir, const QString &releaseVersion);

/**
 * Makes @p targetDir an AppStream catalog directory for @p catalogs:
 * xml/<repo>.xml.gz are links to the catalogs, icons/<origin>/ receives the
 * content of the archives of icons. What is already up to date is left alone,
 * the links of repositories that are gone are removed.
 *
 * @returns whether @p targetDir now contains at least one catalog
 */
bool install(const QList<RepoCatalog> &catalogs, const QString &targetDir);
}
