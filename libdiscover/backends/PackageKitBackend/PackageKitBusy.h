/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "PackageKitBusyPolicy.h"
#include "libdiscover_backend_packagekit_debug.h"
#include <PackageKit/Daemon>
#include <PackageKit/Transaction>
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QElapsedTimer>
#include <QHash>
#include <QPointer>
#include <QTimer>
#include <QVariantMap>
#include <functional>
#include <memory>
#include <resources/AbstractResourcesBackend.h>

/**
 * Emporium (first-launch refresh lot, docs/internal/STATE.md): the calls to
 * packagekitd wait while it cannot answer them.
 *
 * PackageKit 1.3.5 with the dnf5 backend, the version of Mageia 10, runs the
 * refresh of the package lists in its main loop (pk_backend_refresh_cache()
 * of backends/dnf5/pk-backend-dnf5.cpp calls dnf5_refresh_cache() itself,
 * where every other role has a thread; fixed upstream after 1.4.1 only). For
 * as long as the lists download, packagekitd answers no D-Bus call: every
 * call that waits more than 25 s fails, PackageKit-Qt reports "Did not
 * receive a reply" as an error of the transaction, and Discover showed it in
 * the window "Update Issue", and the Installed page said "Nothing found"
 * (owner's VM, 18 and 19 Dec. 2026). A forced refresh downloads about 31 MB.
 *
 * So the files of KDE that create a transaction ask first, one line each:
 *
 *     if (PackageKitBusy::later(this, "key", [this] { sameFunction(); })) return;
 *
 * later() answers false when packagekitd answered a moment ago (5 s) and
 * Emporium neither refreshes the lists nor changes a repository: the call is
 * made at once, as before. Otherwise the call waits, and is made again once
 * packagekitd answers:
 *   - during the refresh Emporium started (refreshing()), until it is over,
 *     and packagekitd has then answered a question;
 *   - else packagekitd is asked a question its main loop answers (the
 *     properties of the daemon, 5 s at most, again every second): this
 *     covers a refresh another program started (an Emporium closed a moment
 *     ago, the applet of Mageia, dnf), at the start of Emporium too.
 * A call with a key is there once for the same object, the newest one
 * (PackageKitBusyPolicy::WaitingCalls). Without an answer of packagekitd for 15
 * minutes, the calls are made all the same, as before; during the refresh
 * Emporium started, they wait for its end, or for the same 15 minutes
 * (giveUp(), lot 21). forget() drops the calls of an object that no longer
 * wants them (a task cancelled).
 *
 * Lot 21 (docs/internal/STATE.md): nothing ended the refresh of Emporium when
 * packagekitd fell silent, and every call waited for ever. SearchLimit.h tells
 * giveUp() that it no longer waits for a refresh or for a list of the
 * updates: the calls that waited are made at once. packagekitd may be as
 * silent for them; the page already says that the check could not be made, so
 * their "Did not receive a reply" is only logged, until packagekitd answers
 * again (quiet()). A task (an installation, a repository) still says it.
 *
 * Lot 20 (docs/internal/STATE.md): the end of an operation is not an answer.
 * After a refresh or a change of a repository, packagekitd 1.3.5 reads its
 * repositories again in its main loop, 100 ms later, and waits there for the
 * change that runs: minutes on a slow network. The end of the refresh counted
 * as an answer, good for 5 s: the calls made then failed 25 s later ("Did not
 * receive a reply"), and a window "Update Issue" opened (acceptance test in
 * the VM, 25 Dec. 2026). So after such an end packagekitd is asked, not
 * before 150 ms (settleMs); so it is during a change of a repository, before
 * every call; and once it says that the updates changed (UpdatesChanged, for
 * the operations of the other programs and for the installations). A search
 * of packages that got no answer all the same is made once more, without a
 * window (resolveError(), resolveAgain()); nothing that changes the system
 * is.
 *
 * afterFirstLoad() delays the refresh of the start until the installed
 * applications are known.
 *
 * Who writes what is read here: the answer of the question comes from
 * packagekitd, a daemon of root on the system bus; only its kind (an answer,
 * no answer in time, another error) decides, and the properties it holds
 * are given to PackageKit-Qt as it would have read them itself (see
 * answered()). The decisions are logged at info level.
 */
namespace PackageKitBusy
{
class Gate : public QObject
{
public:
    static Gate *self()
    {
        static QPointer<Gate> gate;
        if (!gate) {
            gate = new Gate(QCoreApplication::instance());
        }
        return gate;
    }

    bool later(QObject *context, const char *key, std::function<void()> call, int weight)
    {
        const bool refreshing = m_refresher != nullptr;
        if (!PackageKitBusyPolicy::mustWait({.refreshing = refreshing,
                                             .probing = m_probing,
                                             .releasing = m_releasing,
                                             .changing = m_changes > 0,
                                             .msSinceAnswer = m_answered.isValid() ? m_answered.elapsed() : -1})) {
            return false;
        }
        switch (m_waiting.add(context, key, std::move(call), weight)) {
        case PackageKitBusyPolicy::WaitingCalls::Full:
            qCWarning(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "packagekitd:" << m_waiting.size() << "calls wait already;" << key << "is made now";
            return false;
        case PackageKitBusyPolicy::WaitingCalls::Replaced:
        case PackageKitBusyPolicy::WaitingCalls::Kept:
            return true;
        case PackageKitBusyPolicy::WaitingCalls::Waits:
            break;
        }
        if (!m_waitingSince.isValid()) {
            m_waitingSince.start();
        }
        if (refreshing) {
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "packagekitd: the call" << (key ? key : "(no key)")
                                                       << "waits for the end of the refresh of the lists;" << m_waiting.size() << "call(s) wait";
        } else if (!m_probing) {
            ask();
        }
        return true;
    }

    /// The refresh of the lists Emporium started: every call waits until it is over
    void refreshing(PackageKit::Transaction *refresher)
    {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG)
            << "packagekitd: the refresh of the lists starts; packagekitd answers no call until it is over, the calls wait";
        m_refresher = refresher;
        // Once, at the first of the two signals; the calls are made after the slots of the
        // program that end the refresh (PackageKitBackend::refreshCache())
        const auto over = [this, refresher] {
            if (m_refresher != refresher) {
                return;
            }
            m_refresher = nullptr;
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "packagekitd: the refresh of the lists is over";
            operationEnded();
        };
        connect(refresher, &PackageKit::Transaction::finished, this, over);
        connect(refresher, &QObject::destroyed, this, over);
    }

    /// Emporium no longer waits for this refresh or list (SearchLimit.h): the calls that waited
    /// are made now, as after 15 minutes without an answer
    void giveUp(PackageKit::Transaction *operation)
    {
        if (m_refresher == operation) {
            m_refresher = nullptr;
        }
        m_answered.invalidate();
        m_quiet = true;
        // It may still end, and change the lists then
        connect(operation, &PackageKit::Transaction::finished, this, &Gate::operationEnded);
        release("packagekitd did not end in time what was asked:");
    }

    /// Whether this error of a call that only reads is one more of a silence the page already told
    bool quiet(const QString &message) const
    {
        return m_quiet && PackageKitBusyPolicy::isNoReply(message);
    }

    /// A change of a repository Emporium started: until it is over, every call asks first
    void changing(PackageKit::Transaction *change)
    {
        m_changes++;
        const auto over = [this, ended = std::make_shared<bool>(false)] {
            if (*ended) {
                return;
            }
            *ended = true;
            m_changes--;
            operationEnded();
        };
        connect(change, &PackageKit::Transaction::finished, this, over);
        connect(change, &QObject::destroyed, this, over);
    }

    /// A call got no answer: the next one asks first
    void noAnswer()
    {
        m_answered.invalidate();
    }

    void forget(QObject *context)
    {
        if (const auto dropped = m_waiting.forget(context); dropped > 0) {
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "packagekitd:" << dropped << "call(s) that waited are no longer wanted";
        }
    }

private:
    explicit Gate(QObject *parent)
        : QObject(parent)
    {
        m_clock.start();
        // packagekitd says so to every program, whoever changed something: it reads its
        // repositories again at that moment. The signal carries nothing.
        connect(PackageKit::Daemon::global(), &PackageKit::Daemon::updatesChanged, this, &Gate::noAnswer);
    }

    // An operation that changes the lists is over: what packagekitd answered before no longer
    // counts, nor does what it answers in the next moments
    void operationEnded()
    {
        m_operationEnded = m_clock.elapsed();
        m_answered.invalidate();
        if (m_waiting.size() > 0 && !m_probing) {
            ask();
        }
    }

    // Asks packagekitd, at once or once the last operation is far enough
    void ask()
    {
        m_probing = true;
        QTimer::singleShot(PackageKitBusyPolicy::msBeforeAsking(m_clock.elapsed(), m_operationEnded), this, &Gate::probe);
    }

    // A question the main loop of packagekitd answers: the properties of the daemon. Ping
    // (org.freedesktop.DBus.Peer) is answered by the D-Bus thread of GDBus even while the
    // main loop is busy (seen on the bench), so it does not tell.
    void probe()
    {
        const qint64 asked = m_clock.elapsed();
        QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.PackageKit"),
                                                              QStringLiteral("/org/freedesktop/PackageKit"),
                                                              QStringLiteral("org.freedesktop.DBus.Properties"),
                                                              QStringLiteral("GetAll"));
        message << QStringLiteral("org.freedesktop.PackageKit");
        auto watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(message, 5000), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, asked](QDBusPendingCallWatcher *watcher) {
            watcher->deleteLater();
            const QDBusPendingReply<QVariantMap> reply = *watcher;
            const auto type = reply.isError() ? reply.error().type() : QDBusError::NoError;
            if (type == QDBusError::NoReply || type == QDBusError::Timeout || type == QDBusError::TimedOut) {
                if (!m_silentSince.isValid() || m_silentSince.elapsed() > 30000) {
                    qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "packagekitd does not answer within 5 s: it is busy, likely downloading the package lists;"
                                                               << m_waiting.size() << "call(s) wait, asked again every second";
                    m_silentSince.start();
                }
                QTimer::singleShot(1000, this, [this] {
                    if (m_waiting.size() == 0) {
                        // Nobody waits any more: the next call asks
                        m_probing = false;
                        return;
                    }
                    if (m_waitingSince.isValid() && m_waitingSince.elapsed() > PackageKitBusyPolicy::longestWaitMs) {
                        m_probing = false;
                        m_waitingSince.invalidate();
                        m_answered.start();
                        qCWarning(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "packagekitd: no answer for 15 minutes, the calls are made now";
                        release("packagekitd did not answer:");
                        return;
                    }
                    probe();
                });
                return;
            }
            if (PackageKitBusyPolicy::msBeforeAsking(asked, m_operationEnded) > 0) {
                // An operation ended meanwhile: that answer may be from before it
                ask();
                return;
            }
            m_probing = false;
            if (reply.isError()) {
                qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "packagekitd answered with an error:" << reply.error().name() << "; the calls are made";
            } else {
                answered(reply.value());
            }
            m_answered.start();
            m_quiet = false;
            release("packagekitd answers:");
        });
    }

    // PackageKit-Qt reads the properties of the daemon once, when this program first
    // talks to it (DaemonPrivate::getAllProperties(), 1.1.4), and keeps nothing if that
    // call got no answer: a program started while packagekitd was busy would believe
    // that it can do nothing (Daemon::roles() is 0: no switch of a repository). The
    // answer is then given to the slot PackageKit-Qt gives its own answer to.
    void answered(const QVariantMap &properties)
    {
        if (PackageKit::Daemon::roles() != 0 || !properties.contains(QStringLiteral("Roles"))) {
            return;
        }
        const bool given = QMetaObject::invokeMethod(PackageKit::Daemon::global(), "updateProperties", Q_ARG(QVariantMap, properties));
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "packagekitd: PackageKit-Qt had no property of the daemon (its first call got no answer);"
                                                   << (given ? "given now" : "could not be given (PackageKit-Qt changed)");
    }

    void release(const char *why)
    {
        const auto calls = m_waiting.takeAll();
        if (m_waitingSince.isValid()) {
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG)
                << why << "the" << calls.size() << "call(s) that waited are made now, after" << m_waitingSince.elapsed() / 1000 << "s";
        }
        m_waitingSince.invalidate();
        m_silentSince.invalidate();
        m_releasing = true;
        for (const auto &call : calls) {
            if (call.context) {
                call.function();
            }
        }
        m_releasing = false;
    }

    PackageKitBusyPolicy::WaitingCalls m_waiting;
    // Only compared, never used: the transaction may be gone when "destroyed" comes
    const PackageKit::Transaction *m_refresher = nullptr;
    bool m_probing = false;
    bool m_releasing = false;
    // Since a search that was given up, until packagekitd answers
    bool m_quiet = false;
    // The changes of a repository that run
    int m_changes = 0;
    QElapsedTimer m_clock;
    // When the last operation that changes the lists ended, on m_clock; -1: none did
    qint64 m_operationEnded = -1;
    QElapsedTimer m_answered;
    QElapsedTimer m_waitingSince;
    QElapsedTimer m_silentSince;
};

/// Whether the call must wait for packagekitd; if so, call() is made once it answers. A call
/// that waits is not replaced by one with the same key and less weight.
inline bool later(QObject *context, const char *key, std::function<void()> call, int weight = 0)
{
    return Gate::self()->later(context, key, std::move(call), weight);
}

inline bool quiet(const QString &message)
{
    return Gate::self()->quiet(message);
}

inline void giveUp(PackageKit::Transaction *operation)
{
    Gate::self()->giveUp(operation);
}

inline void refreshing(PackageKit::Transaction *refresher)
{
    Gate::self()->refreshing(refresher);
}

inline void forget(QObject *context)
{
    Gate::self()->forget(context);
}

/**
 * The two ends of PKResolveTransaction (a file of KDE, one line each): a
 * search of packages without an answer is made again, once, when packagekitd
 * answers (lot 20). The text of the error comes from libdbus in this process
 * (PackageKitBusyPolicy::isNoReply()); an error packagekitd reports itself is
 * shown, as before.
 *
 * resolveError() is told an error of one of its two transactions and returns
 * whether it is kept quiet; resolveAgain() is told that both have ended and
 * returns whether they were started again.
 */
inline QHash<const QObject *, PackageKitBusyPolicy::ReadAgain> &resolves()
{
    static QHash<const QObject *, PackageKitBusyPolicy::ReadAgain> s_resolves;
    return s_resolves;
}

inline bool resolveError(QObject *resolve, const QString &message)
{
    if (!resolves().contains(resolve)) {
        QObject::connect(resolve, &QObject::destroyed, Gate::self(), [resolve] {
            resolves().remove(resolve);
        });
    }
    const bool quiet = resolves()[resolve].quiet(message);
    if (quiet) {
        Gate::self()->noAnswer();
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "packagekitd did not answer a search of packages in time: made again once it answers";
    }
    return quiet;
}

template<typename Resolve>
inline bool resolveAgain(Resolve *resolve)
{
    const auto it = resolves().find(resolve);
    if (it == resolves().end() || !it->take()) {
        return false;
    }
    // "started" makes the backend begin another list of names, once for each of them
    QObject::disconnect(resolve, &Resolve::started, nullptr, nullptr);
    resolve->start();
    return true;
}

/**
 * The refresh at the start of the program, once the installed applications
 * are known: the search of the Installed page (loadAllPackages(), then a
 * Resolve of every package of the catalog) runs first, then the refresh.
 * During that refresh packagekitd answers nothing for minutes on a slow
 * network (31 MB): the Installed page, the buttons of the pages and the
 * selection of Explore show what they are at once, instead of waiting for
 * the end. Three minutes at most: then the refresh starts all the same.
 */
template<typename Backend>
inline void afterFirstLoad(Backend *backend, const std::function<void()> &refresh)
{
    qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "packagekitd: the installed applications are read first, then the lists are refreshed";
    auto done = std::make_shared<bool>(false);
    auto start = [done, refresh](const char *why) {
        if (*done) {
            return;
        }
        *done = true;
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "packagekitd:" << why << "- the refresh of the lists starts";
        refresh();
    };
    AbstractResourcesBackend::Filters filter;
    filter.state = AbstractResource::Installed;
    ResultsStream *stream = backend->search(filter);
    QObject::connect(stream, &QObject::destroyed, backend, [start] {
        start("the installed applications are known");
    });
    QTimer::singleShot(3 * 60 * 1000, backend, [start] {
        start("the installed applications were not known after 3 minutes");
    });
}

/**
 * A switch of a repository (PKSourcesModel::setData() of
 * PackageKitSourcesBackend.cpp): the call of KDE, once packagekitd answers.
 * Its errors go where they went (Backend: PackageKitSourcesBackend).
 *
 * Group switch lot (docs/internal/STATE.md): the backend reports what became
 * of the change, AbstractSourcesBackend::sourceChangeReported(id, state), so
 * that the switch of a group of repositories (SoukSourcesPage.qml) waits for
 * the real end of each change, however long it lasts, instead of a fixed
 * delay: "working" when it is asked (it may first wait here for packagekitd),
 * then "done" or "failed" at the end of its transaction (an error, the
 * password refused, the window closed, packagekitd gone: PackageKit-Qt ends
 * every transaction with "finished", changeEnd() of PackageKitBusyPolicy.h).
 * Turning a repository on makes PackageKit 1.3.5 download its lists in the
 * transaction (dnf5_setup_base() of the role RepoEnable): minutes on a slow
 * network.
 */
template<typename Backend>
inline void repoEnable(Backend *backend, const QString &id, bool enable)
{
    static_assert(int(PackageKit::Transaction::ExitSuccess) == PackageKitBusyPolicy::exitSuccess);
    Q_EMIT backend->sourceChangeReported(id, QStringLiteral("working"));
    if (later(backend, nullptr, [backend, id, enable] {
            repoEnable(backend, id, enable);
        })) {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "repository" << id << "turned" << (enable ? "on" : "off") << "once packagekitd answers";
        return;
    }
    qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "repository" << id << "turned" << (enable ? "on" : "off") << "now: its transaction starts";
    auto transaction = PackageKit::Daemon::global()->repoEnable(id, enable);
    Gate::self()->changing(transaction);
    QObject::connect(transaction, &PackageKit::Transaction::errorCode, backend, &Backend::transactionError);
    QObject::connect(transaction, &PackageKit::Transaction::finished, backend, [backend, id](PackageKit::Transaction::Exit exit) {
        const QString state = PackageKitBusyPolicy::changeEnd(int(exit));
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "repository" << id << "- the transaction of its change ended:" << exit << "->" << state;
        Q_EMIT backend->sourceChangeReported(id, state);
    });
}
}
