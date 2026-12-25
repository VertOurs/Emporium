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
 * failed() is kept as a property of the backend object, nobody else writes
 * it: the page asks from another library than this plugin. The text of an
 * error comes from packagekitd, a daemon of root on the system bus; it is
 * only logged here, cut to 300 characters. The decisions are logged at info
 * level.
 */
namespace RefreshOutcome
{
constexpr char failedProperty[] = "emporiumUpdatesCheckFailed";

struct State {
    /// The user asked for the check that runs or starts next
    bool asked = false;
    /// The refresh that runs reported an error
    bool refreshError = false;
    /// A list of the updates runs
    bool listing = false;
    /// What to do once the list of updates that runs has ended
    std::function<void()> afterListed;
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

/// The user asks for a check (F5, "Check for Updates"): its errors are shown
inline void asked()
{
    state().asked = true;
}

/// A refresh starts
inline void refreshStarted()
{
    state().refreshError = false;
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
 * The refresh ended. Returns whether the updates are to be listed again:
 * not after a refresh that failed (the lists are then expired and the list
 * would come back empty: the one that was known stays).
 */
inline bool refreshEnded(QObject *backend)
{
    State &st = state();
    if (st.refreshError) {
        qInfo() << "RefreshOutcome: the refresh failed - the list of updates known before stays, and the Updates page says that the check could not be made";
        st.asked = false;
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

/**
 * Whether a refresh must wait for the list of the updates that runs; if so,
 * @p refresh is called once that list has ended. It takes the place of a
 * refresh that waits already: one is enough, and the last one asked for
 * downloads at least as much (PackageKitBackend::forcedRefreshOlderThan()).
 */
inline bool waitsForList(std::function<void()> refresh)
{
    State &st = state();
    if (!st.listing) {
        return false;
    }
    qInfo() << "RefreshOutcome: the updates are being listed, the refresh waits for the end of the list";
    st.afterListed = std::move(refresh);
    return true;
}

/// The list of updates ended: what waited for it runs, and the check is over
inline void listed()
{
    State &st = state();
    st.listing = false;
    if (st.afterListed) {
        const auto next = std::move(st.afterListed);
        st.afterListed = nullptr;
        // What comes next is the refresh of the start: not asked for
        next();
        return;
    }
    st.asked = false;
}

/**
 * At the start: @p list (the list of the updates as the lists on the disk
 * have it), and once it has ended @p then (the refresh).
 */
inline void listThen(const std::function<void()> &list, std::function<void()> then)
{
    state().afterListed = std::move(then);
    qInfo() << "RefreshOutcome: at the start, the updates the lists on the disk know first, then the refresh";
    list();
}
}
