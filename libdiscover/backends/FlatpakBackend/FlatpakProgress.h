/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QList>
#include <QtGlobal>

/**
 * Overall progress of a Flatpak transaction, weighted by download size.
 *
 * Discover gave every operation the same share of the bar. Installing Pinta
 * from Flathub (owner's machine, 2026-12-08) took 8 operations, and the GNOME
 * runtime, more than half of the bytes, was the 7th: the bar sat between 75
 * and 87 % for most of the wait.
 *
 * Weights: the bytes really transferred for the operations already done, the
 * bytes transferred so far (at most its announced size) for the current one,
 * the announced download size for the ones still to come. The announced
 * sizes come from the metadata of the remote (written by whoever publishes
 * that remote, Flathub for most people) and can be far too large: 387 MB
 * announced for org.gnome.Platform.Locale, 0.9 MB transferred. Replacing an
 * announced size by the real bytes only ever shrinks the total, so the bar
 * jumps forward, never back.
 *
 * Returns 0 to 99 (100 is set when the transaction ends). Falls back to the
 * equal shares of Discover when no size is known.
 */
namespace FlatpakProgress
{
inline int overall(const QList<quint64> &announcedSizes, const QList<quint64> &transferredBytes, int current, int currentPercent)
{
    const qsizetype count = announcedSizes.size();
    if (count == 0 || current < 0 || current >= count) {
        return 0;
    }
    currentPercent = qBound(0, currentPercent, 100);

    auto transferred = [&transferredBytes](qsizetype i) -> quint64 {
        return i < transferredBytes.size() ? transferredBytes.at(i) : 0;
    };

    // long double: sums of sizes announced by a remote cannot overflow
    long double done = 0;
    long double total = 0;
    for (qsizetype i = 0; i < count; ++i) {
        const quint64 announced = announcedSizes.at(i);
        if (i < current) {
            done += transferred(i);
            total += transferred(i);
        } else if (i == current) {
            done += qMin(transferred(i), announced);
            total += announced;
        } else {
            total += announced;
        }
    }

    int result;
    if (total <= 0) {
        result = int((100LL * current + currentPercent) / count);
    } else {
        result = int(done * 100 / total);
    }
    return qBound(0, result, 99);
}
}
