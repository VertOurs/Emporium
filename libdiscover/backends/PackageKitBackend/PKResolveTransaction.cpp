/*
 *   SPDX-FileCopyrightText: 2017 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include "PKResolveTransaction.h"
#include "PackageKitBackend.h"
#include "PackageKitBusy.h"
#include <PackageKit/Daemon>

#include <QDebug>

PKResolveTransaction::PKResolveTransaction(PackageKitBackend *backend)
    : m_backend(backend)
{
    m_floodTimer.setInterval(1000);
    m_floodTimer.setSingleShot(true);
    connect(&m_floodTimer, &QTimer::timeout, this, &PKResolveTransaction::start);
}

void PKResolveTransaction::start()
{
    if (PackageKitBusy::later(this, "resolve", [this] { start(); })) return; // Emporium: see PackageKitBusy.h
    Q_EMIT started();

    PackageKit::Transaction *tArch = PackageKit::Daemon::resolve(m_packageNames, PackageKit::Transaction::FilterArch);
    connect(tArch, &PackageKit::Transaction::package, m_backend, &PackageKitBackend::addPackageArch);
    // Emporium (lot 20): a call without answer is made again once, without a window, see PackageKitBusy.h
    connect(tArch, &PackageKit::Transaction::errorCode, this, [this](PackageKit::Transaction::Error error, const QString &message) { if (!PackageKitBusy::resolveError(this, message)) m_backend->transactionError(error, message); });

    PackageKit::Transaction *tNotArch = PackageKit::Daemon::resolve(m_packageNames, PackageKit::Transaction::FilterNotArch);
    connect(tNotArch, &PackageKit::Transaction::package, m_backend, &PackageKitBackend::addPackageNotArch);
    connect(tNotArch, &PackageKit::Transaction::errorCode, this, [this](PackageKit::Transaction::Error error, const QString &message) { if (!PackageKitBusy::resolveError(this, message)) m_backend->transactionError(error, message); });

    m_transactions = {tArch, tNotArch};

    for (auto transaction : std::as_const(m_transactions)) {
        connect(transaction, &PackageKit::Transaction::finished, this, &PKResolveTransaction::transactionFinished);
    }
}

void PKResolveTransaction::transactionFinished(PackageKit::Transaction::Exit exit)
{
    auto transaction = qobject_cast<PackageKit::Transaction *>(sender());
    if (exit != PackageKit::Transaction::ExitSuccess) {
        qWarning() << "failed" << exit << transaction;
    }

    m_transactions.removeAll(transaction);
    if (m_transactions.isEmpty()) {
        if (PackageKitBusy::resolveAgain(this)) return; // Emporium (lot 20): once, after a call without answer, see PackageKitBusy.h
        Q_EMIT allFinished();
        deleteLater();
    }
}

void PKResolveTransaction::addPackageNames(const QStringList &packageNames)
{
    m_packageNames += packageNames;
    m_packageNames.removeDuplicates();
    m_floodTimer.start();
}

#include "moc_PKResolveTransaction.cpp"
