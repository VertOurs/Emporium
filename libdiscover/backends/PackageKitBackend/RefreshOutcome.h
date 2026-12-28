/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QDebug>
#include <QObject>
#include <QString>
#include <QVariant>
#include <functional>
#include <utility>

/**
 * Emporium (lot 16, V1 audit, V1-UI-05; the owner's decision): what happens
 * when a check for updates cannot be made, for instance without network.
 *
 * Emporium forces a refresh of the package lists at its start (at most once
 * an hour). Started without network, that refresh failed, the window "Update
 * Issue" opened although nobody had asked for anything, the list of the
 * updates was read again from lists that the failed refresh had left
 * expired, and the Updates page said "Up to date" where 25 updates were
 * known a moment before.
 *
 * PackageKitBackend.cpp (a file of KDE) calls this file, one line each time:
 *   - checkForUpdates(), what F5 and "Check for Updates" call: asked();
 *   - an error of the refresh or of the list of updates: shows() says
 *     whether the window "Update Issue" gets it: only when the user asked
 *     for that check. Either way the check is remembered as failed;
 *   - the end of a refresh: refreshEnded() says whether the updates are
 *     listed again: not after a refresh that failed, so that the list that
 *     was known stays;
 *   - at the start, listThen(): first the list of the updates as the lists
 *     on the disk have it, then the refresh, so that there is a known list;
 *   - the end of a list of updates: listed();
 *   - since Discover 6.6.7 (lot 19), PackageKitBackend::m_refresher is also
 *     the list of the updates while it runs, and refreshCache() does nothing
 *     when m_refresher is set: a refresh asked for during a list (repositories
 *     that were just enabled, the hourly check) would be lost without a word.
 *     listStarted() and waitsForList() make it wait for the end of the list.
 * The Updates page reads failed() through DiscoverObject::updatesCheckFailed()
 * and says "Could not check for updates" instead of "Up to date".
 *
 * Lot 20 (docs/internal/STATE.md): until the first list of the updates came,
 * the page said "Up to date" as soon as nothing was being fetched at that very
 * moment: while the installed applications are read, or while the calls wait
 * for packagekitd (PackageKitBusy.h), 36 s in a measure. searching() says that a
 * list is still to come: from the start of the program (searchStarts()), and
 * from the start of a refresh, to the end of the list that follows it, or to
 * the refresh that failed. It always ends: every wait of this backend has a
 * limit, a call without answer ends as a list that failed, and a refresh or a
 * list that packagekitd accepted and never ends is given up after 15 minutes
 * (lot 21: SearchLimit.h; until then nothing ended those two). A refresh
 * asked for while a list is known changes nothing before it starts, as in
 * lot 19. The page reads it through DiscoverObject::updatesSearching().
 *
 * failed() and searching() are kept as properties of the backend object, nobody
 * else writes them: the page asks from another library than this plugin. The text of an
 * error comes from packagekitd, a daemon of root on the system bus; it is
 * only logged here, cut to 300 characters. The decisions are logged at info
 * level.
 */
namespace RefreshOutcome
{
constexpr char failedProperty[] = "emporiumUpdatesCheckFailed";
constexpr char searchingProperty[] = "emporiumUpdatesSearching";

struct State {
    /// The user asked for the check that runs or starts next
    bool asked = false;
    /// The refresh that runs reported an error
    bool refreshError = false;
    /// A list of the updates runs
    bool listing = false;
    /// What to do once the list of updates that runs has ended
    std::function<void()> afterListed;
    /// Whether that refresh is forced
    bool afterListedForced = false;
};

inline State &state()
{
    static State s;
    return s;
}

inline bool failed(const QObject *backend)
{
    return backend->property(failedProperty).toBool();
}

/// Whether a list of the updates is still to come
inline bool searching(const QObject *backend)
{
    return backend->property(searchingProperty).toBool();
}

/// The program starts: no list of the updates is known yet
inline void searchStarts(QObject *backend)
{
    backend->setProperty(searchingProperty, true);
}

/// No list of the updates is to come: the page says what it knows
inline void searchOver(QObject *backend)
{
    if (searching(backend)) {
        qInfo() << "RefreshOutcome: the search for updates is over," << (failed(backend) ? "the check could not be made" : "the list is known");
    }
    backend->setProperty(searchingProperty, false);
}

/// The user asks for a check (F5, "Check for Updates"): its errors are shown
inline void asked()
{
    state().asked = true;
}

/// A refresh starts: a list of the updates follows it
inline void refreshStarted(QObject *backend)
{
    state().refreshError = false;
    backend->setProperty(searchingProperty, true);
}

/**
 * An error of the refresh (@p refresh true) or of the list of updates.
 * Returns whether the window "Update Issue" must show it.
 */
inline bool shows(QObject *backend, bool refresh, const QString &message)
{
    State &st = state();
    if (refresh) {
        st.refreshError = true;
    }
    backend->setProperty(failedProperty, true);
    qInfo().noquote() << "RefreshOutcome:" << (refresh ? "the refresh of the lists" : "the list of the updates") << "failed -"
                      << (st.asked ? "asked for by the user: the error is shown" : "nobody asked for this check: no error window") << "-" << message.left(300);
    return st.asked;
}

/**
 * The refresh ended, @p success as PackageKit says. Returns whether the updates
 * are to be listed again: not after a refresh that failed (the lists are then
 * expired and the list would come back empty: the one that was known stays).
 */
inline bool refreshEnded(QObject *backend, bool success)
{
    State &st = state();
    if (st.refreshError || !success) {
        // Also without an error message (packagekitd gone before the end)
        backend->setProperty(failedProperty, true);
        qInfo() << "RefreshOutcome: the refresh failed - the list of updates known before stays, and the Updates page says that the check could not be made";
        st.asked = false;
        searchOver(backend);
        return false;
    }
    backend->setProperty(failedProperty, false);
    return true;
}

/// A list of the updates starts
inline void listStarted()
{
    state().listing = true;
}

/// What runs once the list has ended. One refresh is enough, the last one asked for, but a
/// forced one (it downloads everything) is never replaced by one that is not (lot 21)
inline void runAfterList(std::function<void()> refresh, bool forced)
{
    State &st = state();
    if (st.afterListed && st.afterListedForced && !forced) {
        return;
    }
    st.afterListed = std::move(refresh);
    st.afterListedForced = forced;
}

/// Takes what waits for the end of the list, nothing if nothing does
inline std::function<void()> takeAfterList()
{
    const auto next = std::exchange(state().afterListed, nullptr);
    state().afterListedForced = false;
    return next;
}

/**
 * Whether a refresh must wait for the list of the updates that runs; if so,
 * @p refresh is called once that list has ended (runAfterList()).
 */
inline bool waitsForList(std::function<void()> refresh, bool forced)
{
    if (!state().listing) {
        return false;
    }
    qInfo() << "RefreshOutcome: the updates are being listed, the refresh waits for the end of the list";
    runAfterList(std::move(refresh), forced);
    return true;
}

/**
 * The list of updates ended, @p success as PackageKit says: what waited for it
 * runs, and the check is over. A refresh that waited is not over: the page
 * keeps saying that it searches until the list that follows it.
 */
inline void listed(QObject *backend, bool success)
{
    State &st = state();
    if (st.listing && !success) {
        // Also without an error message (packagekitd gone before the end)
        backend->setProperty(failedProperty, true);
    }
    st.listing = false;
    if (const auto next = takeAfterList()) {
        // What comes next is the refresh of the start: not asked for
        next();
        return;
    }
    st.asked = false;
    searchOver(backend);
}

/**
 * The list of updates that runs is given up (SearchLimit.h). The page no longer
 * says that it searches, even when a refresh waited for that list: that one
 * says so again when it starts, and it first waits for packagekitd.
 */
inline void listGivenUp(QObject *backend)
{
    state().listing = false;
    // What went wrong was told, once
    state().asked = false;
    const auto next = takeAfterList();
    searchOver(backend);
    if (next) {
        next();
    }
}

/// A refresh or a list that was given up has ended well after all: the check was made
inline void lateSuccess(QObject *backend)
{
    qInfo() << "RefreshOutcome: what was given up has ended well after all - the updates are listed";
    backend->setProperty(failedProperty, false);
}

/**
 * At the start: @p list (the list of the updates as the lists on the disk
 * have it), and once it has ended @p then (the refresh, @p forced or not).
 */
inline void listThen(const std::function<void()> &list, std::function<void()> then, bool forced)
{
    runAfterList(std::move(then), forced);
    qInfo() << "RefreshOutcome: at the start, the updates the lists on the disk know first, then the refresh";
    list();
}
}
