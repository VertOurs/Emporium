/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include "../backends/FlatpakBackend/FlatpakProgress.h"

/**
 * Overall progress of a Flatpak transaction (FlatpakProgress.h), with the
 * sizes seen while installing Pinta from Flathub on the owner's machine
 * (2026-12-08, debug log of FlatpakTransactionThread).
 */
class FlatpakProgressTest : public QObject
{
    Q_OBJECT

    // Announced download size and bytes really transferred, per operation
    const QList<quint64> announced{715192, 147800616, 147825836, 14250044, 14632477, 386825597, 421133420, 57475274};
    const QList<quint64> real{23462, 146753840, 28159814, 14111810, 14420555, 923747, 334517325, 49944564};

    // Runs the whole transaction in steps of 5 %, returns every value shown
    QList<int> replay() const
    {
        QList<int> shown;
        QList<quint64> transferred;
        for (int op = 0; op < announced.size(); ++op) {
            for (int percent = 0; percent <= 100; percent += 5) {
                transferred.resize(op + 1, 0);
                transferred[op] = real.at(op) * percent / 100;
                shown << FlatpakProgress::overall(announced, transferred, op, percent);
            }
        }
        return shown;
    }

private Q_SLOTS:
    void testNeverGoesBack()
    {
        const QList<int> shown = replay();
        for (int i = 1; i < shown.size(); ++i) {
            QVERIFY2(shown.at(i) >= shown.at(i - 1), qPrintable(QStringLiteral("step %1: %2 after %3").arg(i).arg(shown.at(i)).arg(shown.at(i - 1))));
        }
        QVERIFY(shown.last() <= 99);
    }

    void testBigRuntimeMovesTheBar()
    {
        // org.gnome.Platform, the 7th operation: with equal shares the bar
        // only went from 75 to 87 % while it downloaded more than half of the bytes
        QList<quint64> transferred = real.mid(0, 6);
        transferred << 0;
        const int start = FlatpakProgress::overall(announced, transferred, 6, 0);
        transferred[6] = real.at(6);
        const int end = FlatpakProgress::overall(announced, transferred, 6, 100);
        QVERIFY2(end - start >= 40, qPrintable(QStringLiteral("from %1 to %2").arg(start).arg(end)));
    }

    void testBadInput()
    {
        // nothing, or an index outside the list
        QCOMPARE(FlatpakProgress::overall({}, {}, 0, 50), 0);
        QCOMPARE(FlatpakProgress::overall({10}, {}, -1, 50), 0);
        QCOMPARE(FlatpakProgress::overall({10}, {}, 3, 50), 0);
        // no size known: the equal shares of Discover
        QCOMPARE(FlatpakProgress::overall({0, 0}, {}, 1, 50), 75);
        // percentages and byte counts out of range
        QCOMPARE(FlatpakProgress::overall({0, 0}, {}, 0, 1000), 50);
        QCOMPARE(FlatpakProgress::overall({100}, {1000000}, 0, -20), 99);
        // sizes a remote could announce to overflow a sum of integers
        const quint64 huge = std::numeric_limits<quint64>::max();
        const int value = FlatpakProgress::overall({huge, huge, huge}, {huge}, 1, 50);
        QVERIFY(value >= 0 && value <= 99);
    }
};

QTEST_GUILESS_MAIN(FlatpakProgressTest)

#include "FlatpakProgressTest.moc"
