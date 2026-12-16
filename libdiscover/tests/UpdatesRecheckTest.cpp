/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include "../UpdateModel/UpdatesRecheckPolicy.h"

/**
 * Lot 14, point 5: when the list of the Updates page is read again although
 * the number of updates did not change (UpdatesRecheck.h).
 */
class UpdatesRecheckTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testMissesBackend_data()
    {
        QTest::addColumn<int>("known");
        QTest::addColumn<int>("rows");
        QTest::addColumn<bool>("running");
        QTest::addColumn<bool>("misses");

        // The scenario rpm-update: PackageKit knows one update (rootcerts), the page opened
        // while it was adding applications and lists nothing
        QTest::newRow("one update known, none listed") << 1 << 0 << false << true;
        QTest::newRow("many known, none listed") << 120 << 0 << false << true;
        // The usual case: the list has the updates of the backend; what the user ticked stays
        QTest::newRow("one known, one listed") << 1 << 1 << false << false;
        // A backend counts packages and the list has resources: the numbers may differ
        QTest::newRow("more known than listed") << 5 << 3 << false << false;
        QTest::newRow("nothing to update") << 0 << 0 << false << false;
        // While an update runs the list is the one being installed
        QTest::newRow("update running") << 1 << 0 << true << false;
        // Bad input: numbers no backend should give
        QTest::newRow("negative count") << -1 << 0 << false << false;
        QTest::newRow("negative rows") << 1 << -4 << false << true;
    }

    void testMissesBackend()
    {
        QFETCH(int, known);
        QFETCH(int, rows);
        QFETCH(bool, running);
        QFETCH(bool, misses);
        QCOMPARE(UpdatesRecheckPolicy::missesBackend(known, rows, running), misses);
    }
};

QTEST_GUILESS_MAIN(UpdatesRecheckTest)

#include "UpdatesRecheckTest.moc"
