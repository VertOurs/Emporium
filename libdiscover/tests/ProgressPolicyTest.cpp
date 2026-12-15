/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include "../backends/PackageKitBackend/ProgressPolicy.h"

/**
 * ProgressPolicy.h: what to show of the percentage of a transaction of
 * PackageKit, which says 101 when it does not know (owner's acceptance test
 * of 2026-12-15: "Tâches (0 %)" during a whole update).
 */
class ProgressPolicyTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testKnown()
    {
        QVERIFY(ProgressPolicy::known(0));
        QVERIFY(ProgressPolicy::known(50));
        QVERIFY(ProgressPolicy::known(100));
        // PK_BACKEND_PERCENTAGE_INVALID
        QVERIFY(!ProgressPolicy::known(101));
        // Nothing PackageKit sends; not a percentage either
        QVERIFY(!ProgressPolicy::known(102));
        QVERIFY(!ProgressPolicy::known(4294967295U));
    }

    void testNext_data()
    {
        QTest::addColumn<int>("scaled");
        QTest::addColumn<int>("shown");
        QTest::addColumn<int>("expected");

        // Not known, or a status without a place on the scale: nothing moves,
        // and nothing is made up (Discover showed 50 %)
        QTest::newRow("not known at the start") << -1 << 0 << 0;
        QTest::newRow("not known after the download") << -1 << 47 << 47;
        // Known: forward
        QTest::newRow("first value") << 12 << 0 << 12;
        QTest::newRow("forward") << 60 << 47 << 60;
        QTest::newRow("the same") << 47 << 47 << 47;
        QTest::newRow("the end") << 100 << 99 << 100;
        // Never back (dnf5 starts again from 0 for the installation)
        QTest::newRow("back to 0") << 0 << 47 << 47;
        QTest::newRow("back a little") << 46 << 47 << 47;
        // Bad input stays within 0 and 100
        QTest::newRow("above 100") << 250 << 10 << 100;
        QTest::newRow("far below 0") << -2000000000 << 10 << 10;
    }

    void testNext()
    {
        QFETCH(int, scaled);
        QFETCH(int, shown);
        QFETCH(int, expected);
        QCOMPARE(ProgressPolicy::next(scaled, shown), expected);
    }
};

QTEST_GUILESS_MAIN(ProgressPolicyTest)

#include "ProgressPolicyTest.moc"
