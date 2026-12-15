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
 * The part of CancelPolicy.h that talks to PackageKit. PKTransaction.cpp (a
 * file of KDE) calls it in three places, one line each:
 *   - cancellable() wherever it read "allowCancel" alone;
 *   - settle() where it set the status "cancelled".
 */
namespace CancelOutcome
{
/// Whether the Cancel button may be used on this transaction of PackageKit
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
    const auto status = transaction->status();
    const bool started = status != PackageKit::Transaction::StatusUnknown && status != PackageKit::Transaction::StatusWait
        && status != PackageKit::Transaction::StatusWaitingForAuth;
    const bool simulated = transaction->transactionFlags() & PackageKit::Transaction::TransactionFlagSimulate;
    return CancelPolicy::cancellable(transaction->allowCancel(), simulated, started, PackageKit::Daemon::backendName());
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
