/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "UrpmiMedia.h"
#include <QHash>
#include <QList>
#include <QString>
#include <QStringList>

/**
 * What a comparison of the repositories of urpmi and of dnf says (lot 21,
 * docs/internal/STATE.md; UrpmiMedia.h reads urpmi.cfg). It holds no object
 * of PackageKit, so that a unit test can run it (UrpmiAlignmentTest.cpp).
 *
 * The slot of getRepoList() did not look at how the transaction ended: a list
 * that did not come was read as "nothing is off", and the warning went away.
 */
namespace UrpmiAlignment
{
struct Comparison {
    /// Whether the comparison was made: if not, nothing changes on screen
    bool made = false;
    /// The repositories urpmi uses and dnf has turned off, by their dnf name
    QStringList missing;
    /// Their sections, tainted or nonfree, once each
    QStringList sections;
};

/**
 * @p wanted: the repositories urpmi uses; @p states: the ones PackageKit
 * listed, and whether each is on; @p success: whether that list came to its
 * end. Mageia always has repositories, on or off: an empty list is not an
 * answer either. The list comes from packagekitd, a daemon of root on the
 * system bus (at most 10000 entries are kept by the caller).
 */
inline Comparison compare(const QList<UrpmiMedia::Repository> &wanted, const QHash<QString, bool> &states, bool success)
{
    Comparison comparison;
    if (!success || states.isEmpty()) {
        return comparison;
    }
    comparison.made = true;
    for (const auto &repository : wanted) {
        // A repository dnf does not know is left alone: nothing to enable
        if (states.value(repository.dnfId, true)) {
            continue;
        }
        comparison.missing << repository.dnfId;
        if (!comparison.sections.contains(repository.section)) {
            comparison.sections << repository.section;
        }
    }
    return comparison;
}
}
