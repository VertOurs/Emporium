/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QByteArray>
#include <QList>
#include <QObject>
#include <QPointer>
#include <QString>
#include <algorithm>
#include <cstdint>
#include <functional>

/**
 * The part of PackageKitBusy.h that does not talk to PackageKit, so that a
 * unit test can run it (PackageKitBusyTest.cpp): when a call to packagekitd
 * waits, and the calls that wait.
 */
namespace PackageKitBusyPolicy
{
/**
 * Whether an error PackageKit-Qt reported is a D-Bus call that got no answer
 * in time: the text libdbus writes for org.freedesktop.DBus.Error.NoReply
 * ("Did not receive a reply. Possible causes include: …", dbus-protocol.h and
 * dbus-pending-call.c; seen in the log of the owner's VM, 18 and 19 Dec.
 * 2026). PackageKit-Qt 1.1.4 gives the text only, under ErrorInternalError
 * (transaction.cpp), so the text is what is compared. It comes from libdbus
 * in this process, not from packagekitd, and is not translated.
 */
inline bool isNoReply(const QString &message)
{
    return message.startsWith(QLatin1String("Did not receive a reply"));
}

/// PackageKit::Transaction::ExitSuccess (PackageKit-Qt 1.1.4, transaction.h); checked
/// against the header where PackageKit is known (PackageKitBusy.h)
constexpr int exitSuccess = 1;

/**
 * What a change of a repository became, for AbstractSourcesBackend::
 * sourceChangeReported() (group switch lot, docs/internal/STATE.md), from
 * the exit of its transaction. The exit comes from packagekitd (a daemon of
 * root on the system bus) through PackageKit-Qt, which also gives one when
 * the call fails or packagekitd stops (ExitFailed, ExitKilled, ExitUnknown;
 * transactionprivate.cpp of 1.1.4): only a success is "done", anything else,
 * a value this program does not know included, is "failed".
 */
inline QString changeEnd(int exit)
{
    return exit == exitSuccess ? QStringLiteral("done") : QStringLiteral("failed");
}

/// How long an answer of packagekitd counts: a call made later asks again first
constexpr qint64 freshAnswerMs = 5000;
/// How long calls wait at most for an answer of packagekitd: past it, they are made all the same
constexpr qint64 longestWaitMs = qint64(15) * 60 * 1000;
/**
 * How long a refresh of the lists, or the list of the updates, may last before
 * Emporium stops waiting for it (lot 21, SearchLimit.h): longestWaitMs. For a
 * test bench only, EMPORIUM_SEARCH_LIMIT_S holds another limit in whole
 * seconds, from shortestLimitS to the usual one. @p variable is its text,
 * written by the user who starts the program; anything else than such a
 * number changes nothing.
 */
constexpr int shortestLimitS = 5;
inline qint64 searchLimitMs(const QString &variable)
{
    bool number = false;
    const qint64 seconds = variable.size() <= 4 ? variable.toLongLong(&number) : 0;
    return number && seconds >= shortestLimitS && seconds * 1000 <= longestWaitMs ? seconds * 1000 : longestWaitMs;
}

/// How many calls may wait at once; more are made at once, as before
constexpr qsizetype mostWaiting = 500;

/**
 * How long after the end of an operation that changes the lists packagekitd is
 * asked whether it answers (lot 20). PackageKit 1.3.5 tells its backend that
 * the updates changed 100 ms after such an end (src/pk-transaction.c:
 * pk_transaction_finish_invalidate_caches(), PK_TRANSACTION_UPDATES_CHANGED_TIMEOUT),
 * and the dnf5 backend then reads every repository again in the main loop of
 * the daemon (pk_backend_context_invalidate_cb()): an answer from before that
 * moment says nothing about the calls that follow it.
 */
constexpr qint64 settleMs = 150;

/// What a call finds when it is about to be made
struct Moment {
    /// The refresh of the lists Emporium started runs: packagekitd 1.3.5 answers nothing until it is over
    bool refreshing = false;
    /// packagekitd was asked whether it answers, or is about to be, and has not said yet
    bool probing = false;
    /// It has just answered, and the calls that waited are being made
    bool releasing = false;
    /// A change of a repository runs: when it ends, or when the lists changed just before it
    /// started, packagekitd may be silent for as long as it reads the repositories again
    bool changing = false;
    /// Since packagekitd last answered, -1 if never or if that answer no longer counts
    qint64 msSinceAnswer = -1;
};

/**
 * Whether a call must wait. During a change of a repository an answer is only
 * good for the calls that waited for it: the next ones ask again.
 */
inline bool mustWait(const Moment &moment)
{
    if (moment.refreshing) {
        return true;
    }
    if (moment.releasing) {
        return false;
    }
    return moment.probing || moment.changing || moment.msSinceAnswer < 0 || moment.msSinceAnswer > freshAnswerMs;
}

/**
 * How long to wait before packagekitd is asked, and whether an answer counts
 * (0: it does): the question must have been put settleMs at least after the
 * last operation that changes the lists. Both times come from one clock of
 * this process; @p operationEnded is -1 when there was none.
 */
inline qint64 msBeforeAsking(qint64 asked, qint64 operationEnded)
{
    return operationEnded < 0 ? 0 : std::max<qint64>(0, operationEnded + settleMs - asked);
}

/**
 * A search of packages (Resolve) that got no answer in time is made again,
 * once (lot 20): it only reads. Anything that changes the system never is: it
 * may have been done all the same.
 */
class ReadAgain
{
public:
    /// An error of the call. Returns whether it is kept quiet, because the call is made again
    bool quiet(const QString &message)
    {
        if (m_made || !isNoReply(message)) {
            return false;
        }
        m_wanted = true;
        return true;
    }

    /// The call ended. Returns whether it is to be made again now: at most once
    bool take()
    {
        if (!m_wanted) {
            return false;
        }
        m_wanted = false;
        m_made = true;
        return true;
    }

private:
    bool m_wanted = false;
    bool m_made = false;
};

/**
 * The calls that wait for packagekitd, in the order they came. A call belongs
 * to an object (its context): it is dropped when that object is gone or
 * forgotten.
 *
 * A call with a key is there once for its object. The newest one takes the
 * place of the one that waits, in the same rank (lot 21; until then the
 * newest was dropped without a word): it knows what the older one did not,
 * its arguments included. That is right only for calls where the last request
 * is the whole request; one that must not be lost has no key (the details of
 * some packages, the switch or the removal of a repository). Who has a key:
 *   - without arguments, so that both calls are the same: "resolve",
 *     "getUpdates", "getRepoList", "urpmiAlignment", "changelog",
 *     "offlineResults";
 *   - "refresh" (forced or not): a weight. A forced refresh downloads
 *     everything, one that is not may download nothing: the heavier call is
 *     never replaced by a lighter one;
 *   - "trigger" and "setupTransaction" (the flags: simulate or for real):
 *     one object, one step at a time, and the last one asked is the one to make;
 *   - "enableRepositories" (what is left to enable): each call is made by the
 *     end of the one before, with one repository less;
 *   - "removalBlockers": one question for each removal;
 *   - "installedMetainfo": a single chain of questions, whose list is
 *     replaced when a newer one comes (InstalledMetainfo.h).
 */
class WaitingCalls
{
public:
    struct Call {
        QPointer<QObject> context;
        QByteArray key;
        std::function<void()> function;
        /// How much the call asks for: it is not replaced by one that asks for less
        int weight = 0;
    };

    enum Added : std::uint8_t {
        /// The call waits
        Waits,
        /// A call with this key already waited: this one took its place
        Replaced,
        /// The one that waited asks for more: it stays, this one is dropped
        Kept,
        /// Too many calls wait: the caller makes this one now, as before
        Full,
    };

    Added add(QObject *context, const char *key, std::function<void()> function, int weight = 0)
    {
        const QByteArray name(key ? key : "");
        if (!name.isEmpty()) {
            const auto waiting = std::find_if(m_calls.begin(), m_calls.end(), [context, &name](const Call &call) {
                return call.context == context && call.key == name;
            });
            if (waiting != m_calls.end()) {
                if (weight < waiting->weight) {
                    return Kept;
                }
                waiting->function = std::move(function);
                waiting->weight = weight;
                return Replaced;
            }
        }
        if (m_calls.size() >= mostWaiting) {
            return Full;
        }
        m_calls.append({context, name, std::move(function), weight});
        return Waits;
    }

    /// Whether a call with this context and key waits
    bool contains(QObject *context, const char *key) const
    {
        const QByteArray name(key ? key : "");
        for (const Call &call : std::as_const(m_calls)) {
            if (call.context == context && call.key == name) {
                return true;
            }
        }
        return false;
    }

    /// The calls of this object no longer wait: they are dropped
    qsizetype forget(QObject *context)
    {
        return m_calls.removeIf([context](const Call &call) {
            return call.context == context;
        });
    }

    /// The calls whose object is still there, in order; none waits any more
    QList<Call> takeAll()
    {
        QList<Call> calls;
        for (Call &call : m_calls) {
            if (call.context) {
                calls.append(std::move(call));
            }
        }
        m_calls.clear();
        return calls;
    }

    qsizetype size() const
    {
        return m_calls.size();
    }

private:
    QList<Call> m_calls;
};
}
