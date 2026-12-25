/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "AbstractResource.h"
#include "AbstractResourcesBackend.h"
#include <QSet>
#include <QStringList>
#include <algorithm>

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

/**
 * Emporium (lot 14): whether a list asks the preferred source about the
 * application of one of its rows (PreferredSourceLookup.h).
 *
 * A search only lists the sources whose own text has the words typed: the
 * French word "jeu" is in the summary Mageia translated for 0 A.D., not in
 * the one of Flathub, so the list only had the entry of Mageia although
 * Flathub has the application too (owner's acceptance test of 2026-12-16).
 * A row is worth a question when it is not from the preferred source, not
 * installed (an installed source is shown first, lot 12) and has an
 * AppStream identifier; never in a list that shows every source.
 */
inline bool asksPreferredSource(bool everySourceListed, bool hasPreferredSource, bool rowIsFromPreferredSource, bool rowInstalled, bool rowHasIdentifier)
{
    return !everySourceListed && hasPreferredSource && !rowIsFromPreferredSource && !rowInstalled && rowHasIdentifier;
}

/**
 * Emporium (lot 14): whether two entries are the same application, from
 * their keys (ResourcesProxyModel::duplicateKey()) and the keys of the
 * identifiers each one provides (ProvidedIds.h). An answer of the preferred
 * source is only taken when this says yes.
 */
inline bool sameApplication(const QString &key, const QStringList &providedKeys, const QString &otherKey, const QStringList &otherProvidedKeys)
{
    if (key.isEmpty() || otherKey.isEmpty()) {
        return false;
    }
    return key == otherKey || providedKeys.contains(otherKey) || otherProvidedKeys.contains(key);
}

/**
 * Emporium (lot 14): the rows of one list the preferred source was asked
 * about. A row is asked about once, and a list asks at most MaximumQuestions
 * times until its question changes (reset()).
 */
class Questions
{
public:
    static constexpr qsizetype MaximumQuestions = 256;

    /// Whether this row may be asked about now; it is then counted
    bool take(const void *row)
    {
        if (m_asked.contains(row) || full()) {
            return false;
        }
        m_asked.insert(row);
        return true;
    }
    bool full() const
    {
        return m_asked.size() >= MaximumQuestions;
    }
    /// True the first time it is called once the list is full: the moment to say so in the log
    bool saysFull()
    {
        if (!full() || m_saidFull) {
            return false;
        }
        m_saidFull = true;
        return true;
    }
    void reset()
    {
        m_asked.clear();
        m_saidFull = false;
    }

private:
    // Only compared, never read through
    QSet<const void *> m_asked;
    bool m_saidFull = false;
};

/**
 * Emporium (lot 19): the answers of all the sources to one question, those
 * of the preferred source first, the others after, each group in the order it
 * came.
 *
 * A link (appstream://…) opens the first answer that fits. Up to Discover
 * 6.5 Flatpak answered such a question before PackageKit; since 6.6 it looks
 * in its catalogs in a thread (ConcurrentPool::componentsByNames()) and
 * answers after it: the page of KMines opened on the package of Mageia
 * although Flathub, the preferred source, has it (scenario
 * source-button-logo of tools/check-real.sh). The order no longer depends on
 * who answers first.
 */
template<typename Results, typename IsPreferred>
Results firstWhere(Results results, IsPreferred isPreferred)
{
    std::stable_partition(results.begin(), results.end(), isPreferred);
    return results;
}

inline QVector<StreamResult> preferredFirst(const QVector<StreamResult> &results, const AbstractResourcesBackend *preferred)
{
    return firstWhere(results, [preferred](const StreamResult &result) {
        return result.resource->backend() == preferred;
    });
}

/// Whether @p candidate takes the place of @p shown in a list
inline bool replaces(AbstractResource *candidate, AbstractResource *shown, const AbstractResourcesBackend *preferred)
{
    return replaces(candidate->isInstalled(), shown->isInstalled(), candidate->backend() == preferred, candidate->backend() == shown->backend());
}
}
