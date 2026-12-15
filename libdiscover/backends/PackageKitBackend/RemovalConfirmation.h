/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <KLocalizedString>
#include <QStringList>

/**
 * Text of the dialog shown before a removal that takes other applications
 * with it. Removing only libraries or packages nobody opens asks nothing: the
 * owner found that list frightening for beginners and useless for experts
 * (test on the real machine, 2026-12-08).
 *
 * The names come from PackageKit's answer to a simulated removal and from the
 * AppStream catalogs of the repositories, written by whoever publishes those
 * repositories: they are escaped, cut to a sane length, and at most
 * maxShownApplications of them are listed.
 *
 * Returns an empty string when no other application is removed: then the
 * removal goes on without asking.
 */
namespace RemovalConfirmation
{
constexpr int maxShownApplications = 10;
constexpr int maxNameLength = 80;

inline QString title()
{
    // One literal, between no comment: tools/check-po.py reads it that way
    return i18ndc("emporium", "@title:window", "Other Applications Will Be Removed");
}

inline QString text(const QString &removedApplication, QStringList otherApplications)
{
    for (QString &name : otherApplications) {
        name = name.trimmed();
    }
    otherApplications.removeAll(QString());
    otherApplications.removeDuplicates();
    otherApplications.removeAll(removedApplication.trimmed());
    if (otherApplications.isEmpty()) {
        return {};
    }
    otherApplications.sort(Qt::CaseInsensitive);

    auto item = [](const QString &name) {
        const QString shortName = name.size() > maxNameLength ? name.left(maxNameLength - 1) + QChar(0x2026) : name;
        return QStringLiteral("<li>%1</li>").arg(shortName.toHtmlEscaped());
    };
    QString list = QStringLiteral("<ul>");
    for (qsizetype i = 0; i < otherApplications.size() && i < maxShownApplications; ++i) {
        list += item(otherApplications.at(i));
    }
    if (otherApplications.size() > maxShownApplications) {
        const qsizetype more = otherApplications.size() - maxShownApplications;
        list += QStringLiteral("<li>%1</li>")
                    .arg(i18ndcp("emporium", "@item:inlist at the end of a cut list of applications", "and %1 other", "and %1 others", more));
    }
    list += QStringLiteral("</ul>");

    QString application = removedApplication.trimmed();
    if (application.size() > maxNameLength) {
        application = application.left(maxNameLength - 1) + QChar(0x2026);
    }

    // One literal, between no comment: tools/check-po.py reads it that way. clang-format would
    // cut it in two.
    // clang-format off
    return i18ndc("emporium",
                  "@info %1 is the application being removed, %2 a list of applications",
                  "Removing <b>%1</b> also removes these applications, because they cannot work without it or were installed only for it:%2Your documents and settings are kept, and you can install these applications again at any time. If you still use one of them, choose Cancel.",
                  application.toHtmlEscaped(),
                  list);
    // clang-format on
}
}
