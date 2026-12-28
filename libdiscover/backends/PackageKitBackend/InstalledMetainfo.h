/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "InstalledMetainfoPolicy.h"
#include "PackageKitBusy.h"
#include "libdiscover_backend_packagekit_debug.h"
#include <AppStreamQt/bundle.h>
#include <AppStreamQt/component-box.h>
#include <AppStreamQt/component.h>
#include <AppStreamQt/launchable.h>
#include <PackageKit/Daemon>
#include <PackageKit/Transaction>
#include <QObject>
#include <QPointer>
#include <functional>
#include <memory>

/**
 * The part of InstalledMetainfoPolicy.h that talks to AppStream and to
 * PackageKit (read that file first). PackageKitBackend.cpp, a file of KDE,
 * calls it in one-line places:
 *   - packageNames(component) wherever it read component.packageNames();
 *   - resolve() once the AppStream pool is loaded.
 */
namespace InstalledMetainfo
{
/// Component identifier (lower case) to the package that installed its metainfo file
inline QHash<QString, QString> &table()
{
    static QHash<QString, QString> found;
    return found;
}

/// The package names of a component: its own, or the one found for its metainfo file
inline QStringList packageNames(const AppStream::Component &component)
{
    QStringList names = component.packageNames();
    if (!names.isEmpty() || table().isEmpty()) {
        return names;
    }
    const auto it = table().constFind(InstalledMetainfoPolicy::key(component.id()));
    return it == table().constEnd() ? names : QStringList{it.value()};
}

/**
 * Looks up the package of every component of @p components that has none,
 * one PackageKit query after the other, then calls @p changed if something
 * was learnt (the lists must then be asked again).
 *
 * The pool is loaded again when a catalog changes, and this runs again: while
 * the questions of the time before are still being asked (they wait during a
 * refresh), those go on with the newer list instead (lot 21). Two chains had
 * one key in the queue of PackageKitBusy.h, and one of them was lost.
 */
inline void resolve(QObject *context, const AppStream::ComponentBox &components, const std::function<void()> &changed)
{
    struct Work {
        QList<QPair<QString, QString>> todo; // component key, file
        int learnt = 0;
        std::function<void()> next;
        std::function<void()> changed;
        QPointer<QObject> context;
    };
    // The chain that runs: it holds itself until its end (next)
    static std::weak_ptr<Work> s_running;
    auto work = std::make_shared<Work>();
    QSet<QString> seen;
    for (const auto &component : components) {
        const QString key = InstalledMetainfoPolicy::key(component.id());
        if (seen.contains(key) || table().contains(key)) {
            continue;
        }
        const QString file = InstalledMetainfoPolicy::fileToLookUp(component.packageNames(),
                                                                   !component.bundles().isEmpty(),
                                                                   component.launchable(AppStream::Launchable::KindDesktopId).entries());
        if (file.isEmpty()) {
            continue;
        }
        seen.insert(key);
        if (work->todo.size() >= InstalledMetainfoPolicy::maxApplications) {
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "InstalledMetainfo: more than" << InstalledMetainfoPolicy::maxApplications
                                                       << "installed applications without a package in the catalog, the rest is not looked up";
            break;
        }
        work->todo.append({key, file});
    }
    if (work->todo.isEmpty()) {
        return;
    }
    qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "InstalledMetainfo:" << work->todo.size()
                                               << "installed application(s) known from a metainfo file only - asking PackageKit which package owns each";

    if (const auto running = s_running.lock(); running && running->next && running->context == context) {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "InstalledMetainfo: the questions that are being asked go on with this list";
        running->todo = std::move(work->todo);
        running->changed = changed;
        return;
    }
    work->changed = changed;
    work->context = context;
    s_running = work;

    QPointer<QObject> guard(context);
    work->next = [work, guard] {
        if (!guard) {
            work->next = nullptr;
            return;
        }
        if (work->todo.isEmpty()) {
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "InstalledMetainfo: done," << work->learnt << "package(s) found";
            // Copied first: clearing work->next destroys this lambda and what it captured. Nothing
            // captured is read after that line.
            const auto done = work->learnt > 0 ? work->changed : std::function<void()>();
            work->next = nullptr; // the last reference to this function is the one running
            if (done) {
                done();
            }
            return;
        }
        // While packagekitd cannot answer (the refresh of the lists), the next question waits
        if (PackageKitBusy::later(guard.data(), "installedMetainfo", [work] {
                if (work->next) {
                    work->next();
                }
            })) {
            return;
        }
        const auto [key, file] = work->todo.takeFirst();
        auto answers = std::make_shared<QStringList>();
        auto transaction = PackageKit::Daemon::searchFiles(file, PackageKit::Transaction::FilterInstalled);
        QObject::connect(transaction, &PackageKit::Transaction::package, guard, [answers](PackageKit::Transaction::Info, const QString &packageId) {
            if (answers->size() < 8) {
                answers->append(PackageKit::Daemon::packageName(packageId));
            }
        });
        QObject::connect(transaction, &PackageKit::Transaction::finished, guard, [work, answers, key, file](PackageKit::Transaction::Exit exit) {
            const QString package = exit == PackageKit::Transaction::ExitSuccess ? InstalledMetainfoPolicy::packageFromAnswer(*answers) : QString();
            if (package.isEmpty()) {
                qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "InstalledMetainfo:" << key << "- no single installed package owns" << file << *answers;
            } else {
                qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "InstalledMetainfo:" << key << "is installed by the package" << package;
                table().insert(key, package);
                work->learnt++;
            }
            if (work->next) {
                work->next();
            }
        });
    };
    work->next();
}
}
