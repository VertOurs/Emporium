/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "AbstractResource.h"

/**
 * Emporium (lot 12): which of two sources of the same application a list
 * shows (ResourcesProxyModel::removeDuplicates() keeps one entry per
 * application).
 *
 * Discover shows the one of the preferred source (Flatpak by default in
 * Emporium). Owner's rule of 2026-12-10, repeated on 2026-12-12: the source
 * that is installed is told and offered first. So an installed source takes
 * the place of one that is not, whatever the preferred source; between two
 * sources that are both installed, or both not, the preferred source wins
 * as before.
 */
namespace PreferredDuplicate
{
/// The decision alone (DuplicateKeyTest)
inline bool replaces(bool candidateInstalled, bool shownInstalled, bool candidateIsPreferredSource, bool sameSource)
{
    if (candidateInstalled != shownInstalled) {
        return candidateInstalled;
    }
    return candidateIsPreferredSource && !sameSource;
}

/// Whether @p candidate takes the place of @p shown in a list
inline bool replaces(AbstractResource *candidate, AbstractResource *shown, const AbstractResourcesBackend *preferred)
{
    return replaces(candidate->isInstalled(), shown->isInstalled(), candidate->backend() == preferred, candidate->backend() == shown->backend());
}
}
