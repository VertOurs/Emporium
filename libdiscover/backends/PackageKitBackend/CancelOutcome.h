/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "CancelPolicy.h"
#include "PackageKitBackend.h"
#include "PackageKitResource.h"
#include "libdiscover_backend_packagekit_debug.h"
#include <PackageKit/Daemon>
#include <PackageKit/Transaction>
#include <QPointer>
#include <Transaction/Transaction.h>
#include <memory>

/**
 * The part of CancelPolicy.h that talks to PackageKit. PKTransaction.cpp and
 * PackageKitUpdater.cpp (files of KDE) call it, one line each time:
 *   - cancellable() wherever they read "allowCancel" alone;
 *   - settle() where PKTransaction.cpp set the status "cancelled".
 */
namespace CancelOutcome
{
/**
 * Whether the Cancel button may be used on this transaction of PackageKit.
 *
 * To be asked a first time right after the transaction is created, before
 * the program goes back to its event loop: see "simulated" below.
 */
inline bool cancellable(PackageKit::Transaction *transaction)
{
    // For a test bench only: EMPORIUM_TRUST_ALLOW_CANCEL=1 follows AllowCancel
    // alone, as Discover does. On the dnf5 backend Cancel then stays usable
    // while rpm works, which is how settle() below can be exercised
    // (docs/TESTING.md). Read from the environment of the user who starts the
    // program; any other value changes nothing.
    static const bool trustAllowCancel = qEnvironmentVariable("EMPORIUM_TRUST_ALLOW_CANCEL") == QLatin1String("1");
    if (trustAllowCancel) {
        return transaction->allowCancel();
    }
    // What this function saw earlier is kept on the transaction itself, in
    // properties nobody else reads or writes
    static const char passwordSeenProperty[] = "_emporium_passwordSeen";
    static const char loggedProperty[] = "_emporium_cancelLogged";
    static const char simulatedProperty[] = "_emporium_simulated";

    const auto status = transaction->status();
    const bool waiting = status == PackageKit::Transaction::StatusUnknown || status == PackageKit::Transaction::StatusWait;
    const bool waitingForPassword = status == PackageKit::Transaction::StatusWaitingForAuth;
    if (waitingForPassword) {
        transaction->setProperty(passwordSeenProperty, true);
    }
    const auto stage = CancelPolicy::stage(waiting, waitingForPassword, transaction->property(passwordSeenProperty).toBool());
    // The flags are the ones the program gave only until the daemon answers:
    // PackageKit-Qt (transactionprivate.cpp, 1.1.4) asks all the properties
    // before it sends the call, and that answer says "no flag" (seen on the
    // bench: for 1.5 s on a daemon that had just started). Hence read once,
    // at the first question.
    if (!transaction->property(simulatedProperty).isValid()) {
        transaction->setProperty(simulatedProperty, bool(transaction->transactionFlags() & PackageKit::Transaction::TransactionFlagSimulate));
    }
    const bool simulated = transaction->property(simulatedProperty).toBool();
    const bool ret = CancelPolicy::cancellable(transaction->allowCancel(), simulated, stage, PackageKit::Daemon::backendName());

    // The decision, once per change (this is asked at every change of status)
    const int logged = (int(stage) << 1) | int(ret);
    if (!simulated && transaction->property(loggedProperty) != QVariant(logged)) {
        transaction->setProperty(loggedProperty, logged);
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "CancelOutcome:" << transaction->tid().path() << CancelPolicy::stageName(stage) << "- Cancel is"
                                                   << (ret ? "on" : "off");
    }
    return ret;
}

/**
 * Ends a transaction that was cancelled: with "cancelled", or with "done"
 * when PackageKit said "cancelled" although the packages were installed or
 * removed (see CancelPolicy.h for why that happens).
 *
 * The answer comes from PackageKit's Resolve on the names of the packages
 * of @p apps, that is from the rpm database through packagekitd (root); the
 * names sent are filtered and bounded by CancelPolicy::packageNames(), and
 * what comes back only counts when it is one of the names sent.
 *
 * @p simulated  the cancelled transaction was the simulation: nothing changed
 * @p exit       how PackageKit ended it
 */
inline void settle(Transaction *transaction, const QVector<AbstractResource *> &apps, bool simulated, PackageKit::Transaction::Exit exit)
{
    const auto role = transaction->role();
    QStringList names;
    for (auto app : apps) {
        names += app->packageName();
    }
    names = CancelPolicy::packageNames(names);

    if (simulated || exit != PackageKit::Transaction::ExitCancelled || names.isEmpty()
        || (role != Transaction::InstallRole && role != Transaction::RemoveRole)) {
        transaction->setStatus(Transaction::CancelledStatus);
        return;
    }

    const auto wanted = role == Transaction::RemoveRole ? CancelPolicy::Wanted::Removed : CancelPolicy::Wanted::Installed;
    auto installedNow = std::make_shared<QStringList>();
    auto resolve = PackageKit::Daemon::resolve(names, PackageKit::Transaction::FilterInstalled);
    QObject::connect(resolve,
                     &PackageKit::Transaction::package,
                     transaction,
                     [installedNow, names](PackageKit::Transaction::Info info, const QString &packageId) {
                         const QString name = PackageKit::Daemon::packageName(packageId);
                         if (info == PackageKit::Transaction::InfoInstalled && names.contains(name) && !installedNow->contains(name)) {
                             installedNow->append(name);
                         }
                     });
    QPointer<Transaction> guard(transaction);
    QVector<QPointer<AbstractResource>> resources;
    for (auto app : apps) {
        resources += QPointer<AbstractResource>(app);
    }
    QObject::connect(resolve,
                     &PackageKit::Transaction::finished,
                     transaction,
                     [guard, resources, names, installedNow, wanted](PackageKit::Transaction::Exit resolveExit) {
                         if (!guard) {
                             return;
                         }
                         // An answer that failed proves nothing: the transaction stays "cancelled"
                         const bool happened =
                             resolveExit == PackageKit::Transaction::ExitSuccess && CancelPolicy::happenedAnyway(wanted, names, *installedNow);
                         qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG)
                             << "CancelOutcome: PackageKit said cancelled for" << names << "- installed now:" << *installedNow
                             << (wanted == CancelPolicy::Wanted::Removed ? "(a removal)" : "(an installation)") << "-"
                             << (happened ? "it was done anyway: not reported as cancelled" : "reported as cancelled");
                         // What the pages show must follow the rpm database, whatever was said
                         PackageKitBackend *backend = nullptr;
                         for (const auto &app : resources) {
                             if (auto resource = qobject_cast<PackageKitResource *>(app.data())) {
                                 resource->clearPackageIds();
                                 Q_EMIT resource->stateChanged();
                                 backend = qobject_cast<PackageKitBackend *>(resource->backend());
                             }
                         }
                         if (backend) {
                             backend->resolvePackages(names);
                         }
                         guard->setStatus(happened ? Transaction::DoneStatus : Transaction::CancelledStatus);
                     });
}
}
