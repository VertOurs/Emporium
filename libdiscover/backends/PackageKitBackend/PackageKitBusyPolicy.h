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
/// How many calls may wait at once; more are made at once, as before
constexpr qsizetype mostWaiting = 500;

/**
 * Whether a call must wait. refreshing: the refresh of the lists Emporium
 * started is running (packagekitd 1.3.5 answers nothing until it is over);
 * probing: packagekitd was asked whether it answers, and has not said yet;
 * msSinceAnswer: since packagekitd last answered that question, -1 if never.
 */
inline bool mustWait(bool refreshing, bool probing, qint64 msSinceAnswer)
{
    return refreshing || probing || msSinceAnswer < 0 || msSinceAnswer > freshAnswerMs;
}

/**
 * The calls that wait for packagekitd, in the order they came. A call belongs
 * to an object (its context): it is dropped when that object is gone or
 * forgotten. A call with a key replaces nothing and is not added twice: a
 * second call with the same context and key while the first one waits is
 * the same call (a list that asks again before the first answer).
 */
class WaitingCalls
{
public:
    struct Call {
        QPointer<QObject> context;
        QByteArray key;
        std::function<void()> function;
    };

    enum Added : std::uint8_t {
        /// The call waits
        Waits,
        /// The same call already waits: this one is that one
        AlreadyWaiting,
        /// Too many calls wait: the caller makes this one now, as before
        Full,
    };

    Added add(QObject *context, const char *key, std::function<void()> function)
    {
        const QByteArray name(key ? key : "");
        if (!name.isEmpty() && contains(context, key)) {
            return AlreadyWaiting;
        }
        if (m_calls.size() >= mostWaiting) {
            return Full;
        }
        m_calls.append({context, name, std::move(function)});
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
