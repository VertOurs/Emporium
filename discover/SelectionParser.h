/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QByteArray>
#include <QJsonArray>
#include <QJsonDocument>
#include <QString>
#include <QStringList>
#include <QUrl>

/**
 * Reads a list of featured applications: the "selection" of Emporium.
 *
 * Two formats are accepted:
 *  - text, the format of the file shipped with Emporium: one application per
 *    line, an AppStream identifier ("org.kde.kate") or a URL
 *    ("appstream://org.kde.kate"); "#" starts a comment; blank lines are
 *    ignored;
 *  - a JSON array of URLs, the format of the lists of KDE Discover, for a
 *    vendor file that points to such a list.
 *
 * Who writes this data: the packager (file installed with the program), the
 * user (same file in ~/.local/share/emporium) or, when a vendor file names a
 * remote list, a web server. It only decides which applications the Explore
 * page shows first: every entry is then looked up in the catalogs, and one
 * that is not there is not shown. Bounds: at most @p maximumEntries entries
 * are returned, an entry longer than 200 characters or with a space in it is
 * skipped, and so is anything that is not an appstream: URL (or a dummy:
 * one, for the test backend).
 *
 * @returns appstream: URLs, in the order of the file, without duplicates
 */
inline QStringList parseSelection(const QByteArray &contents, int maximumEntries = 100)
{
    QStringList candidates;
    const QByteArray trimmed = contents.trimmed();
    if (trimmed.startsWith('[')) {
        const QJsonArray array = QJsonDocument::fromJson(trimmed).array();
        for (const QJsonValue &value : array) {
            candidates += value.toString();
        }
    } else {
        const QList<QByteArray> lines = contents.split('\n');
        for (const QByteArray &rawLine : lines) {
            QByteArray line = rawLine;
            const qsizetype comment = line.indexOf('#');
            if (comment >= 0) {
                line.truncate(comment);
            }
            candidates += QString::fromUtf8(line);
        }
    }

    QStringList selection;
    for (const QString &candidate : std::as_const(candidates)) {
        QString entry = candidate.trimmed();
        if (entry.isEmpty() || entry.size() > 200 || entry.contains(QLatin1Char(' ')) || entry.contains(QLatin1Char('\t'))) {
            continue;
        }
        if (!entry.contains(QLatin1String("://"))) {
            entry.prepend(QLatin1String("appstream://"));
        }
        const QUrl url(entry, QUrl::StrictMode);
        // "dummy" is the scheme of the test backend of Discover, used by tools/check.sh
        const bool knownScheme = url.scheme() == QLatin1String("appstream") || url.scheme() == QLatin1String("dummy");
        if (!url.isValid() || !knownScheme || url.host().isEmpty() || selection.contains(entry)) {
            continue;
        }
        selection += entry;
        if (selection.size() >= maximumEntries) {
            break;
        }
    }
    return selection;
}
