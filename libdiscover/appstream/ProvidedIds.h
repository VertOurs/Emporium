/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <AppStreamQt/component.h>
#include <AppStreamQt/provided.h>
#include <QStringList>

/**
 * Emporium (lot 14): the other identifiers an AppStream component stands
 * for, its <provides><id> list.
 *
 * Flathub uses that list for an application that changed its identifier,
 * or that a distribution knows under another one: "org.gnome.Aisleriot"
 * provides "sol.desktop", the identifier of the package of Mageia 10. It is
 * how two sources of one application are recognised
 * (ResourcesProxyModel::removeDuplicates()) and how the page of an
 * application finds its other sources (the "alt" part of
 * AbstractResource::url()).
 *
 * Discover 6.6.7 asks AppStream for the provided items of kind "12", with
 * the comment "Should be AppStream::Provided::KindId when released". 12 was
 * the value of that kind in AppStream 0.x. In AppStream 1.x the kind for
 * Python 2 modules is gone and "id" is 11 (the enumeration Kind of
 * /usr/include/AppStreamQt/provided.h, AppStreamQt 1.1.1 of Mageia 10): the
 * question was about a kind that does not exist, the answer was always
 * empty, and no two sources were ever merged through <provides>. Owner's
 * acceptance test of 2026-12-16: Aisleriot and Solarus Launcher were listed
 * twice, from Mageia and from Flathub.
 *
 * Who writes this data: the catalogs of the distribution and of the Flatpak
 * remotes (a user can add a remote). It only changes which entries are
 * shown as one. Bounded anyway: MaximumIds identifiers of at most
 * MaximumLength characters are kept; ProvidedIdsTest gives it bad input.
 */
namespace ProvidedIds
{
constexpr qsizetype MaximumIds = 32;
constexpr qsizetype MaximumLength = 255;

/// What is kept of a <provides><id> list
inline QStringList bounded(const QStringList &ids)
{
    QStringList kept;
    for (const QString &id : ids) {
        if (kept.size() >= MaximumIds) {
            break;
        }
        const QString trimmed = id.trimmed();
        if (!trimmed.isEmpty() && trimmed.size() <= MaximumLength && !kept.contains(trimmed)) {
            kept += trimmed;
        }
    }
    return kept;
}

/// The identifiers the component provides, by the name of the kind and not by its number
inline QStringList of(const AppStream::Component &component)
{
    return bounded(component.provided(AppStream::Provided::KindId).items());
}
}
