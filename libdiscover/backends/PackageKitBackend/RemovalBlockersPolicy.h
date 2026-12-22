/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <KLocalizedString>
#include <QList>
#include <QLocale>
#include <QSet>
#include <QStringList>
#include <algorithm>

/**
 * Emporium (lot 16, V1 audit, V1-CPP-12): what is said when an application
 * cannot be removed because other installed software requires it. The part
 * that needs no PackageKit; RemovalBlockers.h asks the question.
 *
 * Who writes what is read here: the names are those of packages and of
 * applications, written by whoever publishes the repositories and their
 * AppStream catalogs, and given by packagekitd, a daemon of root on the
 * system bus. They are trimmed, cut to maxNameLength characters, and at
 * most maxShown of them are named; the answers beyond maxAnswers are not
 * read. The message is plain text: the window shows it as it is written.
 */
namespace RemovalBlockersPolicy
{
constexpr int maxShown = 3;
constexpr int maxNameLength = 60;
/// A library can be required by thousands of packages: enough to say "and N others"
constexpr int maxAnswers = 2000;

/// One package of the answer of PackageKit to "which packages require this one"
struct Answer {
    QString packageName;
    /// Whether a package of that name is installed
    bool installed = false;
    /// The name of its application, when it is one; else empty
    QString applicationName;
};

inline QString shortName(const QString &name)
{
    const QString trimmed = name.simplified();
    return trimmed.size() > maxNameLength ? trimmed.left(maxNameLength - 1) + QChar(0x2026) : trimmed;
}

/**
 * The names to show of the installed software that requires what is being
 * removed: no package that is being removed with it (@p going, package
 * names), no name twice, sorted without regard to case.
 *
 * The parts of the same software come last (a package named after one of
 * @p ownNames: "konsole-doc" for "konsole"): they do require it, but the
 * user wants to read first which other software does (with Konsole,
 * konsole-doc and Yakuake installed: "Yakuake and konsole-doc").
 */
inline QStringList blockers(const QList<Answer> &answers, const QSet<QString> &going, const QSet<QString> &ownNames = {})
{
    QStringList others;
    QStringList parts;
    QSet<QString> seen;
    for (const Answer &answer : answers) {
        const QString package = answer.packageName.simplified();
        if (!answer.installed || package.isEmpty() || going.contains(package) || seen.contains(package)) {
            continue;
        }
        seen.insert(package);
        const QString shown = shortName(answer.applicationName.simplified().isEmpty() ? package : answer.applicationName);
        if (others.contains(shown) || parts.contains(shown)) {
            continue;
        }
        const bool part = std::any_of(ownNames.cbegin(), ownNames.cend(), [&package](const QString &own) {
            return !own.isEmpty() && package.startsWith(own + QLatin1Char('-'));
        });
        (part ? parts : others).append(shown);
    }
    others.sort(Qt::CaseInsensitive);
    parts.sort(Qt::CaseInsensitive);
    return others + parts;
}

/// "a", "a and b", "a, b and c", "a, b, c and 4 others"
inline QString list(const QStringList &blockers)
{
    if (blockers.size() <= maxShown) {
        return QLocale().createSeparatedList(blockers);
    }
    const int more = int(blockers.size()) - maxShown;
    // The same text as the end of the list of RemovalConfirmation.h
    return blockers.mid(0, maxShown).join(QStringLiteral(", ")) + QLatin1Char(' ')
        + i18ndcp("emporium", "@item:inlist at the end of a cut list of applications", "and %1 other", "and %1 others", more);
}

/// The title of the message: a text of Discover (rule 11), "Cannot remove 'Konsole'"
inline QString title(const QString &application)
{
    return i18nd("libdiscover", "Cannot remove '%1'", shortName(application));
}

/// The message, in plain text; empty when nothing requires the application
inline QString message(const QString &application, const QStringList &blockers)
{
    if (blockers.isEmpty()) {
        return {};
    }
    const QString name = shortName(application);
    // One literal each, between no comment: tools/check-po.py reads them that way. clang-format
    // would cut them in two.
    // clang-format off
    if (blockers.size() == 1) {
        return i18ndc("emporium", "@info %1 is what the user wanted to remove, %2 the name of an installed package or application that requires it", "%1 cannot be removed: %2 needs it. Nothing was removed.", name, blockers.constFirst());
    }
    return i18ndc("emporium", "@info %1 is what the user wanted to remove, %2 a list of installed packages or applications that require it", "%1 cannot be removed: %2 need it. Nothing was removed.", name, list(blockers));
    // clang-format on
}
}
