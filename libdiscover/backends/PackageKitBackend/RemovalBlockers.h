/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "PackageKitBackend.h"
#include "PackageKitBusy.h"
#include "PackageKitResource.h"
#include "RemovalBlockersPolicy.h"
#include "RemovalConfirmation.h"
#include "libdiscover_backend_packagekit_debug.h"
#include <PackageKit/Daemon>
#include <PackageKit/Transaction>
#include <Transaction/Transaction.h>
#include <memory>
#include <resources/AbstractResource.h>

/**
 * Emporium (lot 16, V1 audit, V1-CPP-12): an RPM that another installed
 * package requires is not removed, and the user is told which one requires
 * it, before any password is asked.
 *
 * Why: PackageKit 1.3.5 with the dnf5 backend (Mageia 10) never removes the
 * packages that depend on the one it is asked to remove ("allow_deps" is
 * read and not used, backends/dnf5/dnf5-backend-thread.cpp), its simulated
 * removal lists the package alone, and the real one then asks the password
 * and fails with "Transaction failed: " and no reason. Removing Konsole,
 * which plasma-workspace requires, ended that way.
 *
 * PKTransaction.cpp (a file of KDE) calls thenRemove(), one line, where the
 * simulated removal ended well. thenRemove() asks PackageKit which packages
 * require the ones being removed (the role RequiredBy):
 *   - an installed one that is not removed with them: the removal is not
 *     started, Transaction::refused() carries the message of
 *     RemovalBlockersPolicy.h to the window, and the task ends;
 *   - none, or no answer: the removal goes on as before (the question of
 *     RemovalConfirmation.h when other applications go too, else at once).
 * A package that requires the application and that PackageKit removes with
 * it forbids nothing: the simulated removal lists it (the handbook or the
 * documentation of an application, installed with it: "pkgcli remove
 * konsole" also removes konsole-doc).
 * Emporium never offers to remove the packages that depend on the
 * application.
 *
 * The question is asked without the filter "installed": the dnf5 backend
 * keeps the latest version of each package before it filters, so an
 * installed package that has an update pending would not be in the answer.
 * A package of the answer counts when PackageKit says it is installed, or
 * when the backend knows an installed package of that name.
 *
 * Known limit: the backend lists every package that requires something the
 * removed package provides, also when another installed package provides
 * the same thing; such a removal is refused although it would have worked
 * (docs/internal/STATE.md, "Known limits").
 *
 * Who writes what is read here, and the bounds: RemovalBlockersPolicy.h.
 * The decision is logged at info level.
 */
namespace RemovalBlockers
{
inline void ask(Transaction *transaction,
                PackageKitBackend *backend,
                const QStringList &packageIds,
                const QString &application,
                const QSet<QString> &going,
                const QSet<QString> &ownNames,
                const QString &question);

/**
 * @p resources: what is being removed; @p ownNames: the names of its
 * packages; @p alsoRemoved: the identifiers of the other packages the
 * simulated removal takes; @p question: the question of
 * RemovalConfirmation.h, empty when there is none to ask.
 */
inline void thenRemove(Transaction *transaction,
                       PackageKitBackend *backend,
                       const QVector<AbstractResource *> &resources,
                       const QSet<QString> &ownNames,
                       const QStringList &alsoRemoved,
                       const QString &question)
{
    QStringList packageIds;
    for (AbstractResource *resource : resources) {
        if (auto package = qobject_cast<PackageKitResource *>(resource)) {
            packageIds += package->installedPackageId();
        }
    }
    packageIds.removeAll(QString());
    packageIds.removeDuplicates();
    QSet<QString> going = ownNames;
    for (const QString &packageId : alsoRemoved) {
        going.insert(PackageKit::Daemon::packageName(packageId));
    }
    ask(transaction, backend, packageIds, resources.isEmpty() ? QString() : resources.constFirst()->name(), going, ownNames, question);
}

inline void ask(Transaction *transaction,
                PackageKitBackend *backend,
                const QStringList &packageIds,
                const QString &application,
                const QSet<QString> &going,
                const QSet<QString> &ownNames,
                const QString &question)
{
    const auto goOn = [transaction, question] {
        if (question.isEmpty()) {
            transaction->proceed();
        } else {
            Q_EMIT transaction->proceedRequest(RemovalConfirmation::title(), question);
        }
    };
    if (packageIds.isEmpty() || !backend) {
        goOn();
        return;
    }
    if (PackageKitBusy::later(transaction, "removalBlockers", [transaction, backend, packageIds, application, going, ownNames, question] {
            ask(transaction, backend, packageIds, application, going, ownNames, question);
        })) {
        return;
    }

    auto answers = std::make_shared<QList<RemovalBlockersPolicy::Answer>>();
    auto query = PackageKit::Daemon::requiredBy(packageIds, PackageKit::Transaction::FilterNone, false);
    QObject::connect(query, &PackageKit::Transaction::package, transaction, [answers, backend](PackageKit::Transaction::Info info, const QString &packageId) {
        if (answers->size() >= RemovalBlockersPolicy::maxAnswers) {
            return;
        }
        RemovalBlockersPolicy::Answer answer;
        answer.packageName = PackageKit::Daemon::packageName(packageId);
        answer.installed = info == PackageKit::Transaction::InfoInstalled;
        const auto resources = backend->resourcesByPackageName(answer.packageName);
        for (AbstractResource *resource : resources) {
            answer.installed = answer.installed || resource->isInstalled();
            if (answer.applicationName.isEmpty() && resource->type() == AbstractResource::Application) {
                answer.applicationName = resource->name();
            }
        }
        answers->append(answer);
    });
    QObject::connect(query, &PackageKit::Transaction::errorCode, transaction, [](PackageKit::Transaction::Error error, const QString &details) {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "RemovalBlockers: PackageKit could not say what requires the application:" << error << details.left(200);
    });
    QObject::connect(query,
                     &PackageKit::Transaction::finished,
                     transaction,
                     [transaction, answers, application, going, ownNames, goOn](PackageKit::Transaction::Exit exit) {
                         if (transaction->status() == Transaction::CancelledStatus || transaction->status() == Transaction::DoneWithErrorStatus) {
                             return;
                         }
                         const QStringList blockers =
                             exit == PackageKit::Transaction::ExitSuccess ? RemovalBlockersPolicy::blockers(*answers, going, ownNames) : QStringList();
                         if (blockers.isEmpty()) {
                             qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG)
                                 << "RemovalBlockers:" << application << "- no installed package requires it (" << answers->size()
                                 << "packages in the answer, exit" << exit << "): the removal goes on";
                             goOn();
                             return;
                         }
                         qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "RemovalBlockers:" << application << "is required by" << blockers.size()
                                                                    << "installed package(s):" << blockers.mid(0, 10) << "- not removed, no password asked";
                         Q_EMIT transaction->refused(RemovalBlockersPolicy::title(application), RemovalBlockersPolicy::message(application, blockers));
                         transaction->setStatus(Transaction::DoneWithErrorStatus);
                     });
}
}
