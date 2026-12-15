/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include "../backends/PackageKitBackend/CancelPolicy.h"

using namespace Qt::StringLiterals;

/**
 * CancelPolicy.h: when Cancel may be used on a transaction of PackageKit,
 * and what a transaction reported as "cancelled" really did. The names are
 * those of the owner's acceptance test of 2026-12-12 on Mageia 10.
 */
class CancelPolicyTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testCancellable_data()
    {
        QTest::addColumn<bool>("allowCancel");
        QTest::addColumn<bool>("simulated");
        QTest::addColumn<bool>("started");
        QTest::addColumn<QString>("backend");
        QTest::addColumn<bool>("expected");

        // PackageKit says no: never, whatever the backend
        QTest::newRow("allow-cancel false, dnf5") << false << false << true << u"dnf5"_s << false;
        QTest::newRow("allow-cancel false, simulation") << false << true << true << u"dnf5"_s << false;
        QTest::newRow("allow-cancel false, apt") << false << false << true << u"apt"_s << false;
        // The simulation: Emporium just does not go on
        QTest::newRow("dnf5, simulation") << true << true << true << u"dnf5"_s << true;
        // Waiting for its turn or for the password: the daemon really drops it
        QTest::newRow("dnf5, not started") << true << false << false << u"dnf5"_s << true;
        // dnf5 at work: allow-cancel stays true and the cancel is ignored
        QTest::newRow("dnf5, at work") << true << false << true << u"dnf5"_s << false;
        // The other backends are believed
        QTest::newRow("apt, at work") << true << false << true << u"apt"_s << true;
        QTest::newRow("no backend name, at work") << true << false << true << QString() << true;
        QTest::newRow("a name that only looks like it") << true << false << true << u"dnf5-evil"_s << true;
    }

    void testCancellable()
    {
        QFETCH(bool, allowCancel);
        QFETCH(bool, simulated);
        QFETCH(bool, started);
        QFETCH(QString, backend);
        QFETCH(bool, expected);
        QCOMPARE(CancelPolicy::cancellable(allowCancel, simulated, started, backend), expected);
    }

    void testHappenedAnyway_data()
    {
        QTest::addColumn<bool>("removal");
        QTest::addColumn<QStringList>("wanted");
        QTest::addColumn<QStringList>("installedNow");
        QTest::addColumn<bool>("expected");

        // The owner's case: the removal went to its end, then "cancelled"
        QTest::newRow("removal done") << true << QStringList{u"kcolorchooser"_s} << QStringList{} << true;
        QTest::newRow("removal really cancelled") << true << QStringList{u"kcolorchooser"_s} << QStringList{u"kcolorchooser"_s} << false;
        QTest::newRow("removal of two, one left") << true << QStringList{u"kcalc"_s, u"kmines"_s} << QStringList{u"kmines"_s} << false;
        QTest::newRow("install done") << false << QStringList{u"kmines"_s} << QStringList{u"kmines"_s} << true;
        QTest::newRow("install really cancelled") << false << QStringList{u"kmines"_s} << QStringList{} << false;
        QTest::newRow("install of two, one missing") << false << QStringList{u"kcalc"_s, u"kmines"_s} << QStringList{u"kcalc"_s} << false;
        // Nothing to compare with proves nothing
        QTest::newRow("no name, removal") << true << QStringList{} << QStringList{} << false;
        QTest::newRow("no name, install") << false << QStringList{} << QStringList{u"kmines"_s} << false;
        // Names that were not asked do not count
        QTest::newRow("install, another package answered") << false << QStringList{u"kmines"_s} << QStringList{u"kmines-data"_s} << false;
        QTest::newRow("removal, another package answered") << true << QStringList{u"kmines"_s} << QStringList{u"glibc"_s} << true;
    }

    void testHappenedAnyway()
    {
        QFETCH(bool, removal);
        QFETCH(QStringList, wanted);
        QFETCH(QStringList, installedNow);
        QFETCH(bool, expected);
        QCOMPARE(CancelPolicy::happenedAnyway(removal ? CancelPolicy::Wanted::Removed : CancelPolicy::Wanted::Installed, wanted, installedNow), expected);
    }

    void testPackageNamesBadInput()
    {
        // A local file is named by its path; shell characters, blanks and
        // empty names are not package names
        const QStringList names{
            u"kcolorchooser"_s,
            u"lib64qt6core6"_s,
            u"gcc-c++"_s,
            u"kcolorchooser"_s,
            u"file:///home/vertours/a.rpm"_s,
            u"/tmp/a.rpm"_s,
            u"a b"_s,
            u"a;rm -rf /"_s,
            u"$(reboot)"_s,
            u"-leading-dash"_s,
            QString(),
            u"é"_s,
            QString(CancelPolicy::maxNameLength + 1, u'a'),
        };
        QCOMPARE(CancelPolicy::packageNames(names), (QStringList{u"kcolorchooser"_s, u"lib64qt6core6"_s, u"gcc-c++"_s}));

        QStringList many;
        for (int i = 0; i < CancelPolicy::maxPackages * 3; ++i) {
            many += u"package%1"_s.arg(i);
        }
        QCOMPARE(CancelPolicy::packageNames(many).size(), CancelPolicy::maxPackages);
    }
};

QTEST_GUILESS_MAIN(CancelPolicyTest)

#include "CancelPolicyTest.moc"
