/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <KConfigGroup>
#include <KDesktopFile>
#include <QFileInfo>
#include <QStandardPaths>
#include <QString>
#include <QStringList>

/**
 * Emporium (lot 14, point 11): the comment of an installed desktop file in
 * the language of the session, when the file has one.
 *
 * Some applications have no description in French: Flathub has the summary
 * and the description of Firefox in English only, and the RPM of Mageia 10
 * has no AppStream metadata, so its page shows the text of Flathub. But
 * the desktop file the package installs is translated
 * (/usr/share/applications/firefox.desktop: "Comment[fr]=Navigue sur
 * Internet"). The page of an installed application whose description is
 * not in the language of the session shows that comment above it
 * (SoukApplicationPage.qml). Nothing is translated by Emporium: only a
 * text the project or the distribution wrote is shown.
 *
 * Who writes these files: packages (/usr/share/applications), Flatpak for
 * the applications it installs, and the user (~/.local/share/applications).
 * Bounded: at most maxIds names are tried, a name is a plain file name that
 * ends with ".desktop", a file of more than maxFileSize bytes is not read
 * and a comment of more than maxLength characters is not shown.
 * InstalledDesktopCommentTest gives it bad input.
 */
namespace InstalledDesktopComment
{
constexpr qint64 maxFileSize = 1048576; // 1 MiB
constexpr qsizetype maxLength = 300;
constexpr qsizetype maxIds = 8;

/// The comment of the desktop file @p path in @p language ("fr_FR", "fr"), or nothing when the file has none of its own for it
inline QString translatedIn(const QString &path, const QString &language)
{
    const QFileInfo info(path);
    if (!info.isFile() || info.size() > maxFileSize) {
        return {};
    }
    KDesktopFile file(path);
    file.setLocale(language);
    const KConfigGroup group = file.desktopGroup();
    QString translated = group.readEntry("Comment", QString()).simplified();
    const QString original = group.readEntryUntranslated("Comment", QString()).simplified();
    if (translated.isEmpty() || translated == original || translated.size() > maxLength) {
        return {};
    }
    return translated;
}

/// Whether @p id can be the name of a desktop file: a file name, not a path
inline bool isDesktopId(const QString &id)
{
    return id.size() > 8 && id.size() <= 255 && id.endsWith(QLatin1String(".desktop")) && !id.contains(QLatin1Char('/')) && !id.startsWith(QLatin1Char('.'));
}

/// The translated comment of the first of @p desktopIds that is installed and has one
inline QString forApplication(const QStringList &desktopIds, const QString &language)
{
    for (qsizetype index = 0; index < qMin(desktopIds.size(), maxIds); ++index) {
        const QString &id = desktopIds.at(index);
        if (!isDesktopId(id)) {
            continue;
        }
        const QString path = QStandardPaths::locate(QStandardPaths::ApplicationsLocation, id);
        if (path.isEmpty()) {
            continue;
        }
        const QString comment = translatedIn(path, language);
        if (!comment.isEmpty()) {
            return comment;
        }
    }
    return {};
}
}
