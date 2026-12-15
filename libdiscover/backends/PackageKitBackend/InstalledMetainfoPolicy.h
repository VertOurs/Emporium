/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QHash>
#include <QString>
#include <QStringList>

/**
 * Applications installed from a package of the distribution that the
 * AppStream catalog of the repositories does not list.
 *
 * Owner's acceptance test of 2026-12-12 on Mageia 10: kcolorchooser, installed
 * as an RPM, only showed as a Flatpak, in the search and on its page.
 *
 * What was found in mageia:10 on 2026-12-14 (kcolorchooser-25.12.1-1.mga10):
 *   - the RPM installs /usr/share/metainfo/org.kde.kcolorchooser.appdata.xml,
 *     whose identifier is "org.kde.kcolorchooser.desktop": the very
 *     identifier Flathub uses. Merging by identifier has nothing to fix;
 *   - the catalog of Mageia (the 6 files of /var/cache/swcatalog/xml) does
 *     not contain the word kcolorchooser at all. Once the RPM is installed,
 *     AppStream knows the application from its metainfo file alone, and such
 *     a component names no package ("appstreamcli get" prints no "Package:"
 *     line for it);
 *   - Discover's PackageKit backend drops every component without a package
 *     name (resultsByComponents() and four other places): the installed RPM
 *     was not an application for it, and the Flatpak stayed alone.
 *
 * So the missing package name is looked up: the desktop file that the
 * metainfo names as its launchable belongs to exactly one installed package,
 * which PackageKit finds (SearchFiles, filter "installed"; 40 ms on dnf5).
 * InstalledMetainfo.h does the asking; this file decides what to ask and what
 * to believe, without PackageKit or AppStream (InstalledMetainfoTest).
 *
 * Who writes what is read here: identifiers and launchables come from the
 * metainfo files under /usr/share/metainfo (installed by packages, that is
 * by root); package names come back from packagekitd (root, the rpm
 * database). Both are checked character by character and bounded.
 */
namespace InstalledMetainfoPolicy
{
/// At most this many applications are looked up after the catalog is loaded
constexpr int maxApplications = 64;
constexpr int maxIdLength = 255;
constexpr int maxPackageNameLength = 128;

inline bool plainCharacters(QStringView text)
{
    for (const QChar c : text) {
        const bool allowed =
            (c >= u'a' && c <= u'z') || (c >= u'A' && c <= u'Z') || (c >= u'0' && c <= u'9') || c == u'+' || c == u'-' || c == u'.' || c == u'_';
        if (!allowed) {
            return false;
        }
    }
    return true;
}

/// A desktop file name such as "org.kde.kcolorchooser.desktop": no directory, nothing hidden
inline bool isDesktopId(QStringView id)
{
    return id.size() > 8 && id.size() <= maxIdLength && id.endsWith(QLatin1String(".desktop")) && !id.startsWith(u'.') && plainCharacters(id);
}

inline bool isPackageName(QStringView name)
{
    return !name.isEmpty() && name.size() <= maxPackageNameLength && !name.startsWith(u'-') && !name.startsWith(u'.') && plainCharacters(name);
}

/**
 * The file to ask PackageKit about for one component, or nothing.
 *
 * Only a component that names no package and is not a bundle (a Flatpak of
 * the system pool is one) is a candidate; its first usable desktop launchable
 * gives the file.
 */
inline QString fileToLookUp(const QStringList &packageNames, bool isBundle, const QStringList &desktopLaunchables)
{
    if (!packageNames.isEmpty() || isBundle) {
        return {};
    }
    for (const QString &id : desktopLaunchables) {
        if (isDesktopId(id)) {
            return QLatin1String("/usr/share/applications/") + id;
        }
    }
    return {};
}

/**
 * What PackageKit answered for one file: the package to use, or nothing. A
 * file of /usr/share/applications belongs to one installed package; several
 * different answers, or a name that is not a package name, are not believed.
 */
inline QString packageFromAnswer(const QStringList &packageNames)
{
    QString found;
    for (const QString &name : packageNames) {
        if (!isPackageName(name)) {
            return {};
        }
        if (found.isEmpty()) {
            found = name;
        } else if (found != name) {
            return {};
        }
    }
    return found;
}

/// Identifiers are compared without looking at the letter case, as AppStream does
inline QString key(const QString &componentId)
{
    return componentId.left(maxIdLength).toLower();
}
}
