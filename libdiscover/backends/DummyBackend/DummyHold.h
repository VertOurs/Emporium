/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QTimer>
#include <Transaction/Transaction.h>
#include <functional>

/**
 * For the keyboard paths of tools/tests/interactions.qml only: a transaction
 * of the dummy backend that lasts long enough to be looked at, in two phases
 * like a real one. It downloads (Cancel allowed), then commits (Cancel no
 * longer allowed, as a backend of PackageKit says while rpm works), then ends.
 *
 * Each phase lasts EMPORIUM_DUMMY_PHASE_MS milliseconds, a variable that
 * tools/check.sh sets for that run. Without it, or with 0, nothing changes:
 * the transaction of Discover's dummy backend ends in half a second. The
 * variable is read from the environment of the user who starts the program
 * and is bounded to one minute.
 */
namespace DummyHold
{
inline int phaseMs()
{
    static const int ms = qBound(0, qEnvironmentVariableIntValue("EMPORIUM_DUMMY_PHASE_MS"), 60000);
    return ms;
}

/// Returns true when it paces the transaction itself; @p finish then ends it
inline bool takesOver(Transaction *transaction, const std::function<void()> &finish)
{
    const int ms = phaseMs();
    if (ms <= 0) {
        return false;
    }
    auto timer = new QTimer(transaction);
    timer->setInterval(qMax(1, ms / 20));
    QObject::connect(timer, &QTimer::timeout, transaction, [transaction, timer, finish, ms] {
        if (transaction->status() == Transaction::CancelledStatus) {
            timer->stop();
            return;
        }
        if (transaction->progress() < 100) {
            transaction->setProgress(qMin(100, transaction->progress() + 5));
            return;
        }
        timer->stop();
        transaction->setStatus(Transaction::CommittingStatus);
        transaction->setCancellable(false);
        QTimer::singleShot(ms, transaction, [transaction, finish] {
            if (transaction->status() != Transaction::CancelledStatus) {
                finish();
            }
        });
    });
    timer->start();
    return true;
}
}
