/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "OfflineResultsPolicy.h"
#include "PackageKitBusy.h"
#include "libdiscover_backend_packagekit_debug.h"
#include "pk-offline-private.h"
#include <PackageKit/Daemon>
#include <PackageKit/Offline>
#include <QDBusConnection>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QFile>
#include <QPointer>

/**
 * Emporium (lot 20, docs/internal/STATE.md): the report of the last offline
 * update is tidied up without making the window wait.
 *
 * PackageKitUpdater::prepare(), which runs each time the Updates page is
 * created and each time something changes in the updates, asked packagekitd
 * for that report and waited for the answer in the main thread, only to clear
 * the report of an update that failed. packagekitd 1.3.5 answers nothing while
 * it downloads the package lists, and Offline::getResults() of PackageKit-Qt
 * 1.1.4 has a time-out of 24*60*1000*1000 ms: the window was frozen until the
 * end of the download (the owner, 25 Dec. 2026; 22 to 37 s measured).
 *
 * tidy() takes the place of that code, one line in prepare(). Nothing in
 * prepare() depends on the answer, and prepare() is not run again when it
 * comes: it would tick again the updates the user has just unticked. The
 * question waits for packagekitd as every other one (PackageKitBusy.h), then is
 * asked without waiting; one at a time is enough, since prepare() runs often.
 * The effect Discover wanted is kept: a report that is absent or says "failed"
 * is cleared, the one of a success is not; without an answer nothing is.
 *
 * Who writes what is read here: the report is a file of packagekitd
 * (/var/lib/PackageKit/offline-update-competed), written by root during the
 * offline update and sent by packagekitd on the system bus. Only whether it is
 * there and its first value, a boolean, are read; an answer of another form
 * is an error of QtDBus. The decision is logged at info level when a report is
 * cleared or packagekitd did not answer.
 */
namespace OfflineResults
{
#if QPK_CHECK_VERSION(1, 1, 4)
/// How long packagekitd has to answer: the time-out of D-Bus, not the 16 days of getResults()
constexpr int answerMs = 25000;

inline void tidy(QObject *context)
{
    static QPointer<QDBusPendingCallWatcher> s_asked;
    if (s_asked || PackageKitBusy::later(context, "offlineResults", [context] {
            tidy(context);
        })) {
        return;
    }
    // The call of Offline::getResults(), which does not let the caller choose the time-out
    QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.PackageKit"),
                                                          QStringLiteral("/org/freedesktop/PackageKit"),
                                                          QStringLiteral("org.freedesktop.PackageKit.Offline"),
                                                          QStringLiteral("GetResults"));
    message.setInteractiveAuthorizationAllowed(true);
    s_asked = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(message, answerMs), context);
    QObject::connect(s_asked, &QDBusPendingCallWatcher::finished, context, [](QDBusPendingCallWatcher *watcher) {
        watcher->deleteLater();
        s_asked = nullptr;
        // Checks the types of the answer too: another form is an error
        const PackageKit::Offline::Results results(*watcher);
        const QString error = watcher->isError() ? watcher->error().name() : QString();
        if (error.isEmpty() && results.isError()) {
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "OfflineResults: the report of the last offline update has an unknown form: left as it is";
            return;
        }
        switch (OfflineResultsPolicy::read(error, error.isEmpty() && results.success())) {
        case OfflineResultsPolicy::Keep:
            return;
        case OfflineResultsPolicy::Unknown:
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG)
                << "OfflineResults: packagekitd did not say whether there is a report of an offline update:" << error << "- nothing is cleared";
            return;
        case OfflineResultsPolicy::Clear:
            if (error.isEmpty()) {
                qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "OfflineResults: the last offline update failed: its report is cleared";
            } else {
                qCDebug(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "OfflineResults: no report of an offline update:" << error;
            }
            PackageKit::Daemon::global()->offline()->clearResults();
        }
    });
}
#else
/// Before PackageKit-Qt 1.1.4: the file itself, as Discover does
inline void tidy(QObject *context)
{
    Q_UNUSED(context)
    if (QFile::exists(QStringLiteral(PK_OFFLINE_RESULTS_FILENAME))) {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "OfflineResults: the report of the last offline update is cleared";
        PackageKit::Daemon::global()->offline()->clearResults();
    }
}
#endif
}
