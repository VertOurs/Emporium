/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QRegularExpression>
#include <QString>
#include <QStringList>

/**
 * When the Cancel button of a PackageKit transaction may be used, and what a
 * transaction that PackageKit reports as "cancelled" really did.
 *
 * Owner's acceptance test of 2026-12-12 (Mageia 10, twice): Cancel clicked
 * while an RPM was being removed; rpm removed everything, then PackageKit
 * answered "cancelled" and Emporium said "cancelled".
 *
 * Why, read in the PackageKit that Mageia 10 ships
 * (packagekit-1.3.5-1.1.mga10.src.rpm):
 *   - backends/dnf5/pk-backend-dnf5.cpp: pk_backend_cancel() has an empty
 *     body, and nothing in backends/dnf5/ calls
 *     pk_backend_job_set_allow_cancel() or looks whether the job was
 *     cancelled: the property AllowCancel stays true from the first second to
 *     the last, and the work goes on to its end;
 *   - src/pk-transaction.c, pk_transaction_cancel(): the daemon accepts the
 *     call, sets the exit code to "cancelled" and calls that empty function.
 *     Only a transaction that has not started yet (it waits for its turn or
 *     for the password) is really stopped there.
 * So on this backend "allow-cancel" cannot be followed alone: it never turns
 * false.
 *
 * Owner's acceptance test of 2026-12-15 (Mageia 10, twice): Cancel clicked
 * while the password window was open; the window stayed open, then
 * packagekitd aborted ("pk_transaction_finished_emit: assertion failed:
 * (!transaction->emitted_finished)").
 *
 * Why, read in the same source (src/pk-transaction.c):
 *   - pk_transaction_authorize_actions() sets the state "waiting for auth"
 *     (the client sees the status "waiting for authentication"), then sends
 *     the question to polkit;
 *   - pk_transaction_cancel() ends a transaction in that state at once
 *     ("Finished", cancelled) and does not withdraw the question;
 *   - when polkit answers "no" (the window is closed, or times out),
 *     pk_transaction_authorize_actions_finished_cb() emits "Finished" a
 *     second time, which is the assertion.
 * A new transaction says "wait" before that: the client reads its
 * properties, then sends the call that makes the daemon ask polkit, and
 * learns about "waiting for authentication" a moment later. So "wait" is
 * only safe after "waiting for authentication" was seen: Stage below.
 *
 * Nothing here talks to PackageKit: PKTransaction.cpp gives the facts
 * (CancelOutcome.h), CancelPolicyTest checks the answers.
 */
namespace CancelPolicy
{
/// At most this many package names are asked back to PackageKit
constexpr int maxPackages = 200;
/// rpm names are far shorter; a longer one is not a package name
constexpr int maxNameLength = 256;

/**
 * Backends of PackageKit that accept a cancel and go on anyway (see above).
 * The name is the property BackendName of the daemon, written by the
 * PackageKit package of the distribution.
 */
inline bool backendIgnoresCancel(const QString &backendName)
{
    return backendName == QLatin1String("dnf5");
}

/**
 * Where a transaction of PackageKit is, as its client can tell from the
 * statuses it has seen (stage() below).
 */
enum class Stage : quint8 {
    /// "unknown" or "wait", and "waiting for authentication" was not seen
    /// yet: the call has left, the question to polkit may have left too
    BeforePassword,
    /// "waiting for authentication": polkit was asked and has not answered
    Password,
    /// "wait" after "waiting for authentication": authorised, it waits for
    /// its turn behind another transaction
    Queued,
    /// any other status: the backend works
    Started,
};

/**
 * @p waiting             the status is "unknown" or "wait"
 * @p waitingForPassword  the status is "waiting for authentication"
 * @p passwordSeen        "waiting for authentication" was seen earlier on
 *                        this transaction
 */
inline Stage stage(bool waiting, bool waitingForPassword, bool passwordSeen)
{
    if (waitingForPassword) {
        return Stage::Password;
    }
    if (waiting) {
        return passwordSeen ? Stage::Queued : Stage::BeforePassword;
    }
    return Stage::Started;
}

/// For the log
inline const char *stageName(Stage stage)
{
    switch (stage) {
    case Stage::BeforePassword:
        return "before the password";
    case Stage::Password:
        return "password asked";
    case Stage::Queued:
        return "waiting for its turn";
    case Stage::Started:
        break;
    }
    return "at work";
}

/**
 * Whether Cancel can still stop the transaction, and safely.
 *
 * @p allowCancel   the property AllowCancel of the transaction
 * @p simulated     the transaction only computes what would change (the
 *                  first step of every install and removal): stopping there
 *                  is Emporium's own doing, it just does not go on. The
 *                  daemon asks polkit nothing for it
 *                  (pk_transaction_obtain_authorization())
 * @p stage         where the transaction is
 *
 * While polkit is asked, or may be, Cancel is off on every backend: the
 * password window has its own Cancel, which the daemon handles well.
 */
inline bool cancellable(bool allowCancel, bool simulated, Stage stage, const QString &backendName)
{
    if (!allowCancel) {
        return false;
    }
    if (simulated) {
        return true;
    }
    switch (stage) {
    case Stage::BeforePassword:
    case Stage::Password:
        return false;
    case Stage::Queued:
        return true;
    case Stage::Started:
        break;
    }
    return !backendIgnoresCancel(backendName);
}

/**
 * The package names that can be asked back to PackageKit: plain rpm names
 * only (a local file to install is named by its path: left out), each once,
 * bounded in length and count.
 */
inline QStringList packageNames(const QStringList &names)
{
    static const QRegularExpression plainName(QStringLiteral("^[A-Za-z0-9][A-Za-z0-9._+-]*$"));
    QStringList ret;
    for (const QString &name : names) {
        if (ret.size() >= maxPackages) {
            break;
        }
        if (name.size() > maxNameLength || !plainName.match(name).hasMatch() || ret.contains(name)) {
            continue;
        }
        ret.append(name);
    }
    return ret;
}

enum class Wanted : quint8 {
    Installed,
    Removed,
};

/**
 * Whether what was asked is done although PackageKit said "cancelled".
 *
 * @p wantedNames   the packages the transaction was about (packageNames())
 * @p installedNow  the names among them that PackageKit reports as installed
 *                  after the transaction (they come from the rpm database
 *                  through packagekitd; names that were not asked are ignored)
 *
 * A removal is done when none of them is installed any more, an
 * installation when all of them are. Anything in between stays "cancelled".
 */
inline bool happenedAnyway(Wanted wanted, const QStringList &wantedNames, const QStringList &installedNow)
{
    if (wantedNames.isEmpty()) {
        return false;
    }
    int stillInstalled = 0;
    for (const QString &name : wantedNames) {
        if (installedNow.contains(name)) {
            ++stillInstalled;
        }
    }
    return wanted == Wanted::Removed ? stillInstalled == 0 : stillInstalled == wantedNames.size();
}
}
