/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QLoggingCategory>
#include <QMutex>
#include <QSet>
#include <QString>

#include <climits>
#include <utility>

/**
 * Emporium (lot 15): a beta remote never goes before the stable remote of
 * the same catalogue.
 *
 * Discover orders two Flatpak sources of one application by their rows in
 * the list of the sources (FlatpakBackend::flatpakResourceLessThan()), and
 * a remote that list does not know yet gets the first row
 * (FlatpakSourcesBackend::addRemote()). So with Flathub Beta added after
 * Flathub, the page of an application both have (GIMP) opened on Flathub
 * Beta, and "Install" would have taken the beta (owner's acceptance test of
 * 2026-12-17, bench of the same day). Owner's decision of 2026-12-18:
 * Flathub first; the beta stays in the menu of the sources, chosen by hand
 * only.
 *
 * The rule: a remote named "<name>-beta" is the beta remote of the remote
 * named "<name>", when there is one ("flathub-beta" and "flathub", the
 * names their .flatpakrepo files give). It is then never placed before it:
 * listed before, it takes the place right after it; listed after, it stays
 * where it is. Every other remote keeps its row, so the order the user
 * gives in the advanced settings still holds between two catalogues. An
 * application installed from the beta is still shown from it: the caller
 * puts what is installed first, before it asks this file.
 *
 * The names of the remotes come from the configuration of Flatpak, which
 * the user (their own installation) and the administrator (the system's)
 * write: a name is only compared, a name longer than MaximumName is no
 * beta remote, and each decision is logged once, at info level.
 */
namespace FlatpakBetaOrder
{
/// What FlatpakSourcesBackend::originIndex() answers for a remote it does not list
constexpr int NoRow = INT_MAX;
/// Flatpak itself has no limit; nobody names a remote with more characters
constexpr qsizetype MaximumName = 255;

/// "flathub" for "flathub-beta"; empty when @p remote is not named as a beta remote
inline QString stableOf(const QString &remote)
{
    const QLatin1StringView suffix("-beta");
    if (remote.size() <= suffix.size() || remote.size() > MaximumName || !remote.endsWith(suffix)) {
        return {};
    }
    return remote.chopped(suffix.size());
}

/**
 * The place of @p remote among the sources, to compare with "<": its row
 * (@p rowOf, NoRow when it is not listed), or for a beta remote listed
 * before its stable remote, right after the place of that one.
 */
template<typename RowOf>
inline std::pair<int, int> place(const QString &remote, RowOf rowOf)
{
    const std::pair<int, int> own{rowOf(remote), 0};
    const QString stable = stableOf(remote);
    if (stable.isEmpty() || rowOf(stable) == NoRow) {
        // Not a beta remote, or no remote of that name here
        return own;
    }
    // The stable remote may itself be the beta of another one ("x-beta-beta"): each call
    // takes 5 characters off a name of at most MaximumName
    const std::pair<int, int> ofStable = place(stable, rowOf);
    if (ofStable < own) {
        // Already ahead
        return own;
    }
    static QMutex mutex;
    static QSet<QString> said;
    if (QMutexLocker lock(&mutex); said.size() < 8 && !said.contains(remote)) {
        said.insert(remote);
        static const QLoggingCategory category("org.kde.plasma.libdiscover.backend.flatpak", QtInfoMsg);
        qCInfo(category).noquote().nospace() << "FlatpakBetaOrder: \"" << remote << "\" (row " << own.first << ") is the beta remote of \"" << stable
                                             << "\" (row " << rowOf(stable) << "): its applications are shown after those of \"" << stable << "\"";
    }
    return {ofStable.first, ofStable.second + 1};
}

/// Whether an entry of the remote @p left goes before one of the remote @p right
template<typename RowOf>
inline bool lessThan(const QString &left, const QString &right, RowOf rowOf)
{
    return place(left, rowOf) < place(right, rowOf);
}
}
