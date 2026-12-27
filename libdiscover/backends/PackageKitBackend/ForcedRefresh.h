/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <KConfigGroup>
#include <KSharedConfig>
#include <QDateTime>

/**
 * Emporium (lot 21, docs/internal/STATE.md): when this program last forced a
 * refresh of the package lists, so that the start does it once an hour at
 * most and F5 every five minutes at most (PackageKitBackend.cpp).
 *
 * The date is written when the refresh starts: Emporium closed in the middle
 * of a download does not begin all of it again at the next start (31 MB). But
 * a refresh that failed has downloaded nothing: until lot 21 its date stayed,
 * and F5 right after it (the network was back), or a new start within the
 * hour, downloaded nothing. So the date from before comes back when the
 * refresh fails or is given up (SearchLimit.h).
 *
 * The date is in the state file of the program, in the directory of the user,
 * who can write anything there: a date that is not one, or in the future,
 * counts as "never". Checked by ForcedRefreshTest.cpp and by the scenario
 * refresh-offline of tools/check-real.sh.
 */
namespace ForcedRefresh
{
constexpr char dateKey[] = "LastForcedRefresh";

struct State {
    /// The refresh that runs is forced
    bool running = false;
    /// When it started
    QDateTime startedAt;
    /// The date from before it, invalid when there was none
    QDateTime before;
};

inline State &state()
{
    static State s;
    return s;
}

inline KConfigGroup stateFile()
{
    return KConfigGroup(KSharedConfig::openStateConfig(), QStringLiteral("PackageKit"));
}

inline QDateTime date(const KConfigGroup &file)
{
    return file.readEntry(dateKey, QDateTime());
}

inline void write(KConfigGroup &file, const QDateTime &when)
{
    if (when.isValid()) {
        file.writeEntry(dateKey, when);
    } else {
        file.deleteEntry(dateKey);
    }
    file.sync();
}

/// Whether the last forced refresh is older than @p seconds
inline bool olderThan(qint64 seconds, const KConfigGroup &file = stateFile())
{
    const QDateTime last = date(file);
    const QDateTime now = QDateTime::currentDateTimeUtc();
    // A date in the future (clock changed) counts as old
    return !last.isValid() || last > now || last.secsTo(now) > seconds;
}

/// A refresh starts
inline void starts(bool forced, KConfigGroup file = stateFile())
{
    state() = {};
    if (forced) {
        state() = {.running = true, .startedAt = QDateTime::currentDateTimeUtc(), .before = date(file)};
        write(file, state().startedAt);
    }
}

/**
 * The refresh that started last failed, or is given up: the date from before
 * comes back. @returns when it started, for lateSuccess(); invalid when it was
 * not forced.
 */
inline QDateTime failed(KConfigGroup file = stateFile())
{
    if (!state().running) {
        return {};
    }
    const QDateTime startedAt = state().startedAt;
    write(file, state().before);
    state() = {};
    return startedAt;
}

/// A refresh that was given up has ended well after all: its date counts, unless a newer one runs or has run
inline void lateSuccess(const QDateTime &startedAt, KConfigGroup file = stateFile())
{
    if (!startedAt.isValid()) {
        return;
    }
    if (state().running) {
        state().before = startedAt;
    } else if (const QDateTime last = date(file); !last.isValid() || last < startedAt) {
        write(file, startedAt);
    }
}
}
