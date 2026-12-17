/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QtGlobal>

/**
 * What to show of the percentage PackageKit gives for a transaction.
 *
 * Owner's acceptance test of 2026-12-15 (Mageia 10): during an update of
 * RPMs the line of the tasks said "Tâches (0 %)" from the start to the end,
 * and the log repeated "percentage cannot be calculated".
 *
 * PackageKit says when it does not know: the property Percentage is 101
 * (PK_BACKEND_PERCENTAGE_INVALID in src/pk-backend.h of PackageKit 1.3.5; in
 * PackageKit-Qt 1.1.4, transaction.h: "percentage, or 101 if not known"). It
 * is the value of a transaction that waits or computes: the daemon sends it
 * when the transaction starts to wait for polkit and when it is ready to
 * run (pk_transaction_set_state()).
 * PKTransaction.cpp (from Discover) replaced it with 50.
 *
 * Here a percentage that is not known changes nothing: the progress stays
 * where it is, 0 at first. The interface reads 0 as "not known": no
 * percentage is written and, since lot 14, no bar is drawn; a small sign
 * turns next to "Tasks" until the first percentage comes (ProgressView.qml).
 * The bar without a value of lot 13 is drawn by Breeze over the whole width:
 * the owner read it as a full bar (acceptance test of 2026-12-16).
 *
 * Nothing here talks to PackageKit: ProgressPolicyTest checks the answers.
 */
namespace ProgressPolicy
{
/// Whether PackageKit knows the percentage it gives (0 to 100)
inline bool known(uint percentage)
{
    return percentage <= 100;
}

/**
 * The progress to show next, from 0 to 100.
 *
 * @p scaled  the percentage placed on the scale of the whole task (the
 *            download is its first half, the rest its second half:
 *            percentageWithStatus() in PackageKitUpdater.cpp); negative
 *            when the percentage is not known, or when the status has no
 *            place on that scale
 * @p shown   what is shown now
 *
 * Never back: the dnf5 backend counts the download, then starts again from
 * 0 for the installation.
 */
inline int next(int scaled, int shown)
{
    if (scaled < 0 || scaled < shown) {
        return shown;
    }
    return qMin(scaled, 100);
}
}
