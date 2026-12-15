/*
 *   SPDX-FileCopyrightText: 2026 VertOurs (Raphaël Perrin)
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QDebug>
#include <QHash>
#include <QObject>
#include <QSet>
#include <QStringList>
#include <type_traits>

#include <resources/AbstractResource.h>
#include <resources/AbstractResourcesBackend.h>

#include "InstalledMetainfoPolicy.h"

/**
 * Emporium: applications that the distribution packages without AppStream metadata.
 *
 * The PackageKit backend only knows as applications the packages of the AppStream catalog. The
 * Firefox of Mageia 10 is not in it: the RPM installs firefox.desktop and no metainfo file
 * ("urpmq --provides firefox" lists application(firefox.desktop) and no metainfo(), where pinta
 * has metainfo(pinta.appdata.xml)). The page of Firefox therefore only knew Flathub, even with
 * the RPM installed (owner's report, 2026-12-10).
 *
 * libdiscover/data/emporium-same-applications.txt can name such a package:
 *
 *     org.mozilla.firefox = package:firefox
 *
 * When the page of org.mozilla.firefox asks every backend for that application
 * (AppStreamUtils::appstreamIds() adds "package:firefox" to the identifiers asked for), the
 * PackageKit backend resolves the package "firefox" and answers with it, installed or not.
 *
 * Who writes that data: the packager (file installed with the program) or the user (a copy in
 * ~/.local/share). It only makes PackageKit resolve package names, which needs no
 * authorisation. Names are compared in lower case, as the whole table is. Bounded: at most maxNames names of at most maxNameLength characters, made of
 * the characters RPM and Debian allow in a package name.
 *
 * Lot 13 (owner's acceptance test of 2026-12-15): that gave two pages, "Firefox" from Flathub
 * with a message saying it was installed from Mageia, and "firefox", the bare package (unknown
 * author, no description); the search did not say that Firefox was installed. The owner's rule:
 * one page per application, as for KColorChooser. Now, when another catalog describes the
 * application (the AppStream pool of the PackageKit backend also reads the catalogs of the Flatpak
 * remotes) and the distribution gives no package for it, adopt() gives that description to the
 * package of the table: PackageKit then has a real application "Firefox", installed or not, from
 * Mageia, which is merged with the one of Flathub like any other.
 */
namespace PackageAliases
{
constexpr int maxNames = 16;
constexpr int maxNameLength = 128;
/// At most this many applications get their package from the table
constexpr int maxAdopted = 64;

inline QStringList packageNames(const QStringList &identifiers);
inline bool isPackageName(QStringView name);

/**
 * For each component that has no package, in an AppStream pool where no component of the same
 * identifier has one, and that the table links to exactly one package: writes "identifier (lower
 * case) -> package" into @p table, the table InstalledMetainfo::packageNames() reads. Returns how
 * many were written.
 *
 * @p components  anything with id() and packageNames(), as AppStream::Component
 * @p sameIds     the identifiers the table gives for one identifier
 *                (ResourcesProxyModel::sameApplicationIds)
 *
 * A component the distribution does package is left alone: its own catalog describes it. So is
 * an identifier that is already in the table (an installed metainfo file, lot 12).
 */
template<typename Components, typename SameIds>
int adopt(const Components &components, QHash<QString, QString> &table, SameIds sameIds)
{
    QSet<QString> packaged;
    for (const auto &component : components) {
        if (!component.packageNames().isEmpty()) {
            packaged.insert(InstalledMetainfoPolicy::key(component.id()));
        }
    }
    int adopted = 0;
    for (const auto &component : components) {
        const QString key = InstalledMetainfoPolicy::key(component.id());
        if (key.isEmpty() || packaged.contains(key) || table.contains(key)) {
            continue;
        }
        const QStringList names = packageNames(sameIds(component.id()));
        if (names.isEmpty()) {
            continue;
        }
        if (names.size() > 1) {
            qInfo() << "PackageAliases:" << key << "is linked to several packages" << names << "- which one is the application is not known, none is used";
            packaged.insert(key); // said once
            continue;
        }
        if (adopted >= maxAdopted) {
            qInfo() << "PackageAliases: more than" << maxAdopted << "applications get their package from the table, the rest is ignored";
            break;
        }
        qInfo() << "PackageAliases:" << key << "has no package in the catalog of the distribution - the table gives it the package" << names.constFirst();
        table.insert(key, names.constFirst());
        ++adopted;
    }
    return adopted;
}

/**
 * The desktop files that can start an application, in the order to try them: the ones its
 * metadata names, then the one named like its package. The description adopt() borrows from
 * another catalog names the desktop file of that catalog ("org.mozilla.firefox.desktop" on
 * Flathub) while the RPM installs "firefox.desktop" (rpm -ql firefox in mageia:10, 2026-12-15).
 * Only plain desktop file names are kept, each once.
 */
inline QStringList desktopIds(const QStringList &launchables, const QString &packageName)
{
    QStringList ids;
    for (const QString &id : launchables) {
        if (ids.size() < maxNames && InstalledMetainfoPolicy::isDesktopId(id) && !ids.contains(id)) {
            ids += id;
        }
    }
    const QString byPackage = packageName + QLatin1String(".desktop");
    if (InstalledMetainfoPolicy::isPackageName(packageName) && InstalledMetainfoPolicy::isDesktopId(byPackage) && !ids.contains(byPackage)) {
        ids += byPackage;
    }
    return ids;
}

/**
 * The Icon key of a desktop file, when it is the name of an icon that the theme has
 * (@p themeHas, QIcon::hasThemeIcon in the program); otherwise nothing. A desktop file may also
 * give a path: not followed here.
 */
template<typename ThemeHas>
QString desktopFileIconName(const QString &icon, ThemeHas themeHas)
{
    if (!isPackageName(icon) || !themeHas(icon)) {
        return {};
    }
    return icon;
}

/// The first of desktopIds() that @p lookup knows (KService::serviceByStorageId), or its null value
template<typename Lookup>
auto firstService(const QStringList &launchables, const QString &packageName, Lookup lookup)
{
    decltype(lookup(QString())) found{};
    const QStringList ids = desktopIds(launchables, packageName);
    for (const QString &id : ids) {
        found = lookup(id);
        if (found) {
            break;
        }
    }
    return found;
}

inline bool isPackageName(QStringView name)
{
    if (name.isEmpty() || name.size() > maxNameLength) {
        return false;
    }
    for (const QChar c : name) {
        const bool allowed =
            (c >= u'a' && c <= u'z') || (c >= u'A' && c <= u'Z') || (c >= u'0' && c <= u'9') || c == u'+' || c == u'-' || c == u'.' || c == u'_';
        if (!allowed) {
            return false;
        }
    }
    return true;
}

/**
 * The icon of a package that has no AppStream metadata (lot 12).
 *
 * Such a package showed "applications-other" everywhere: in the selection of the Explore page the
 * cards of Firefox, Thunderbird, GIMP and Krita had no icon of their own (owner, 2026-12-12). The
 * only icon the system can have for it is the one its desktop file names, and the RPMs of these
 * applications name it after the package: firefox.desktop says Icon=firefox, and the package
 * installs /usr/share/icons/hicolor/48x48/apps/firefox.png (rpm -ql firefox in mageia:10,
 * 2026-12-14). So: the icon named like the package when the icon theme has one (@p themeHas,
 * QIcon::hasThemeIcon in the program), else the generic icon of Discover. The name comes from
 * PackageKit (the rpm database or the repositories) and is only used when it is a package name.
 */
template<typename ThemeHas>
QString iconName(const QString &packageName, ThemeHas themeHas)
{
    if (isPackageName(packageName) && themeHas(packageName)) {
        return packageName;
    }
    return QStringLiteral("applications-other");
}

/// The package names among identifiers: "package:firefox" gives "firefox". The table adds a
/// ".desktop" spelling of every identifier: those are not package names.
inline QStringList packageNames(const QStringList &identifiers)
{
    QStringList names;
    for (const QString &identifier : identifiers) {
        if (!identifier.startsWith(QLatin1String("package:")) || identifier.endsWith(QLatin1String(".desktop"))) {
            continue;
        }
        const QString name = identifier.mid(8);
        if (!isPackageName(name)) {
            qInfo() << "PackageAliases: not a package name, ignored:" << identifier.left(maxNameLength);
            continue;
        }
        if (names.size() >= maxNames) {
            qInfo() << "PackageAliases: more than" << maxNames << "packages for one application, the rest is ignored";
            break;
        }
        if (!names.contains(name)) {
            names += name;
        }
    }
    return names;
}

/**
 * If @p identifiers name packages, resolves them, then sends @p found plus their resources to
 * @p stream and returns true. Returns false, and does nothing, when no package is named.
 *
 * A template because the stream class is private to PackageKitBackend.cpp.
 */
template<typename Backend, typename Stream>
bool sendWithPackages(Backend *backend, Stream *stream, const QStringList &identifiers, const QSet<StreamResult> &found)
{
    const QStringList names = packageNames(identifiers);
    if (names.isEmpty()) {
        return false;
    }
    qInfo() << "PackageAliases: the application is also known as the package(s)" << names << "- resolving";
    auto transaction = backend->resolvePackages(names);
    // The backend includes the resolved packages on the same signal, with a connection made before this one
    using Transaction = std::remove_pointer_t<decltype(transaction)>;
    auto send = [backend, stream, names, found] {
        QSet<StreamResult> all = found;
        const auto resources = backend->template resourcesByPackageNames<QList<AbstractResource *>>(names);
        for (AbstractResource *resource : resources) {
            all.insert(StreamResult(resource, 0));
        }
        qInfo() << "PackageAliases:" << resources.size() << "resource(s) found for" << names;
        stream->sendResources(QList<StreamResult>(all.constBegin(), all.constEnd()));
    };
    QObject::connect(transaction, &Transaction::allFinished, stream, std::move(send));
    return true;
}
}
