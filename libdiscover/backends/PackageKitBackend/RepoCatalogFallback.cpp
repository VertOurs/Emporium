/*
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include "RepoCatalogFallback.h"

#include <KCompressionDevice>
#include <KTar>

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSaveFile>

#include "libdiscover_backend_packagekit_debug.h"

using namespace Qt::StringLiterals;

namespace
{
constexpr QLatin1StringView s_xmlSuffix("-appstream.xml.gz");
constexpr QLatin1StringView s_iconsSuffix("-appstream-icons.tar.gz");

/// A name that can be used as a single path component
bool isPlainName(const QString &name)
{
    return !name.isEmpty() && name != "."_L1 && name != ".."_L1 && !name.contains(u'/') && !name.contains(QChar(u'\0'));
}

/// The value of <components origin="…"> of a catalog, which is also the name of the directory AppStream reads its icons from
QString originOf(const QString &xmlPath)
{
    KCompressionDevice device(xmlPath, KCompressionDevice::GZip);
    if (!device.open(QIODevice::ReadOnly)) {
        return {};
    }
    static const QRegularExpression rx(u"<components\\b[^>]*\\borigin=[\"']([^\"']+)[\"']"_s);
    const QString origin = rx.match(QString::fromUtf8(device.read(4096))).captured(1);
    return isPlainName(origin) ? origin : QString();
}

QString firstFileEndingWith(const QDir &dir, QLatin1StringView suffix)
{
    const QStringList files = dir.entryList({u'*' + suffix}, QDir::Files, QDir::Name);
    return files.isEmpty() ? QString() : dir.filePath(files.constFirst());
}

bool writeEntry(const KArchiveEntry *entry, const QString &path)
{
    // Links cannot be trusted to stay inside the directory
    if (!entry->isFile() || !entry->symLinkTarget().isEmpty()) {
        return false;
    }
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly)) {
        return false;
    }
    file.write(static_cast<const KArchiveFile *>(entry)->data());
    return file.commit();
}

/// Extracts the icons, stored as <size>/<file> or as <file>. Anything else is ignored.
bool extractIcons(const QString &archivePath, const QString &targetDir)
{
    KTar archive(archivePath);
    if (!archive.open(QIODevice::ReadOnly)) {
        qCWarning(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "RepoCatalogFallback: cannot read" << archivePath << archive.errorString();
        return false;
    }
    const KArchiveDirectory *root = archive.directory();
    const QStringList names = root->entries();
    for (const QString &name : names) {
        if (!isPlainName(name)) {
            continue;
        }
        const KArchiveEntry *entry = root->entry(name);
        if (!entry->isDirectory()) {
            writeEntry(entry, targetDir + u'/' + name);
            continue;
        }
        const QString sizeDir = targetDir + u'/' + name;
        if (!QDir().mkpath(sizeDir)) {
            return false;
        }
        // AppStream reads <origin>/<size>/<name of the icon>. Catalogs made by appstream-builder, like
        // the one of Mageia, name their icons "<size>/<file>": make <size>/<size>/<file> exist as well.
        static const QRegularExpression sizeRx(u"^[0-9]+x[0-9]+(@[0-9]+)?$"_s);
        if (sizeRx.match(name).hasMatch() && !QFileInfo(sizeDir + u'/' + name).isSymLink()) {
            QFile::link(u"."_s, sizeDir + u'/' + name);
        }
        const auto directory = static_cast<const KArchiveDirectory *>(entry);
        const QStringList iconNames = directory->entries();
        for (const QString &iconName : iconNames) {
            if (isPlainName(iconName)) {
                writeEntry(directory->entry(iconName), sizeDir + u'/' + iconName);
            }
        }
    }
    return true;
}

/// Extracts the icons of @p catalog unless this very archive was extracted before
void installIcons(const RepoCatalogFallback::RepoCatalog &catalog, const QString &iconsDir)
{
    const QString origin = originOf(catalog.xml);
    if (origin.isEmpty() || !isPlainName(catalog.repo)) {
        return;
    }
    const QString targetDir = iconsDir + u'/' + origin;
    if (!QDir().mkpath(targetDir)) {
        return;
    }
    // The name of the archive contains the checksum of its content
    const QByteArray stamp = QFileInfo(catalog.icons).fileName().toUtf8();
    QFile stampFile(targetDir + u"/."_s + catalog.repo + u".stamp"_s);
    if (stampFile.open(QIODevice::ReadOnly) && stampFile.readAll() == stamp) {
        return;
    }
    stampFile.close();
    if (extractIcons(catalog.icons, targetDir) && stampFile.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        stampFile.write(stamp);
    }
}
}

QString RepoCatalogFallback::packageKitCacheDir()
{
    return u"/var/cache/PackageKit"_s;
}

QStringList RepoCatalogFallback::systemCatalogDirs()
{
    QStringList dirs;
    // "swcatalog" since AppStream 0.16, "app-info" before
    for (const auto root : {"/usr/share"_L1, "/var/lib"_L1, "/var/cache"_L1}) {
        for (const auto subdir : {"/swcatalog/xml"_L1, "/swcatalog/yaml"_L1, "/app-info/xmls"_L1, "/app-info/yaml"_L1}) {
            dirs += root + subdir;
        }
    }
    return dirs;
}

bool RepoCatalogFallback::hasCatalog(const QStringList &catalogDirs)
{
    static const QStringList filters{u"*.xml"_s, u"*.xml.*"_s, u"*.yml"_s, u"*.yml.*"_s};
    return std::any_of(catalogDirs.cbegin(), catalogDirs.cend(), [](const QString &dir) {
        return !QDir(dir).entryList(filters, QDir::Files).isEmpty();
    });
}

QList<RepoCatalogFallback::RepoCatalog> RepoCatalogFallback::find(const QString &cacheDir, const QString &releaseVersion)
{
    // <cache>/<release>/metadata/<repo>/repodata/<checksum>-appstream.xml.gz
    QString releaseDir = cacheDir + u'/' + releaseVersion;
    if (releaseVersion.isEmpty() || !QFileInfo(releaseDir + u"/metadata"_s).isDir()) {
        const auto releases = QDir(cacheDir).entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Time);
        const auto it = std::find_if(releases.cbegin(), releases.cend(), [](const QFileInfo &release) {
            return QFileInfo(release.filePath() + u"/metadata"_s).isDir();
        });
        if (it == releases.cend()) {
            return {};
        }
        releaseDir = it->filePath();
    }

    QList<RepoCatalog> catalogs;
    const QDir metadataDir(releaseDir + u"/metadata"_s);
    const QStringList repos = metadataDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
    for (const QString &repo : repos) {
        const QDir repodata(metadataDir.filePath(repo) + u"/repodata"_s);
        const QString xml = firstFileEndingWith(repodata, s_xmlSuffix);
        if (!xml.isEmpty()) {
            catalogs += RepoCatalog{.repo = repo, .xml = xml, .icons = firstFileEndingWith(repodata, s_iconsSuffix)};
        }
    }
    return catalogs;
}

bool RepoCatalogFallback::install(const QList<RepoCatalog> &catalogs, const QString &targetDir)
{
    const QDir xmlDir(targetDir + u"/xml"_s);
    const QString iconsDir = targetDir + u"/icons"_s;
    if (!QDir().mkpath(xmlDir.path()) || !QDir().mkpath(iconsDir)) {
        qCWarning(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "RepoCatalogFallback: cannot create" << targetDir;
        return false;
    }

    QStringList wanted;
    for (const RepoCatalog &catalog : catalogs) {
        if (!isPlainName(catalog.repo) || !QFileInfo(catalog.xml).isReadable()) {
            continue;
        }
        const QString name = catalog.repo + u".xml.gz"_s;
        const QString link = xmlDir.filePath(name);
        if (QFileInfo(link).symLinkTarget() != catalog.xml) {
            QFile::remove(link);
            if (!QFile::link(catalog.xml, link)) {
                qCWarning(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "RepoCatalogFallback: cannot link" << link << "to" << catalog.xml;
                continue;
            }
        }
        wanted += name;
        if (!catalog.icons.isEmpty()) {
            installIcons(catalog, iconsDir);
        }
    }

    // QDir::System: also list the links whose target is gone
    const QStringList present = xmlDir.entryList(QDir::Files | QDir::System | QDir::Hidden);
    for (const QString &name : present) {
        if (!wanted.contains(name)) {
            QFile::remove(xmlDir.filePath(name));
        }
    }
    return !wanted.isEmpty();
}
