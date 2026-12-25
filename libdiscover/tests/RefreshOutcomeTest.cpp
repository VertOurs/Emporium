/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include "../backends/PackageKitBackend/RefreshOutcome.h"

using namespace Qt::StringLiterals;

/**
 * What happens when a check for updates cannot be made (RefreshOutcome.h,
 * lot 16): the error of a check nobody asked for is not shown, the one of a
 * check the user asked for is; after a refresh that failed the updates are
 * not listed again; the check is remembered as failed until one succeeds.
 */
class RefreshOutcomeTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init()
    {
        RefreshOutcome::state() = RefreshOutcome::State();
    }

    void testStartWithoutNetwork()
    {
        QObject backend;
        QStringList done;
        // The start: the list the lists on the disk know, then the refresh
        RefreshOutcome::listThen(
            [&done] {
                done << u"list"_s;
            },
            [&done] {
                done << u"refresh"_s;
                RefreshOutcome::refreshStarted();
            });
        QCOMPARE(done, QStringList{u"list"_s});
        RefreshOutcome::listed();
        QCOMPARE(done, (QStringList{u"list"_s, u"refresh"_s}));
        QVERIFY(!RefreshOutcome::failed(&backend));

        // The refresh fails: nobody asked, no window; the updates are not listed again
        QVERIFY(!RefreshOutcome::shows(&backend, true, u"Failed to download metadata"_s));
        QVERIFY(RefreshOutcome::failed(&backend));
        QVERIFY(!RefreshOutcome::refreshEnded(&backend));
        QVERIFY(RefreshOutcome::failed(&backend));
        // Nothing waits any more
        RefreshOutcome::listed();
        QCOMPARE(done.size(), 2);
    }

    void testAskedRefreshShowsItsError()
    {
        QObject backend;
        RefreshOutcome::asked();
        RefreshOutcome::refreshStarted();
        QVERIFY(RefreshOutcome::shows(&backend, true, u"Failed to download metadata"_s));
        QVERIFY(!RefreshOutcome::refreshEnded(&backend));
        QVERIFY(RefreshOutcome::failed(&backend));

        // The next check, which nobody asks for (the hourly one), is silent again
        RefreshOutcome::refreshStarted();
        QVERIFY(!RefreshOutcome::shows(&backend, true, u"Failed to download metadata"_s));
        QVERIFY(!RefreshOutcome::refreshEnded(&backend));
    }

    void testARefreshThatWorksForgetsTheFailure()
    {
        QObject backend;
        RefreshOutcome::refreshStarted();
        QVERIFY(!RefreshOutcome::shows(&backend, true, u"no network"_s));
        QVERIFY(!RefreshOutcome::refreshEnded(&backend));
        QVERIFY(RefreshOutcome::failed(&backend));

        RefreshOutcome::asked();
        RefreshOutcome::refreshStarted();
        QVERIFY(RefreshOutcome::refreshEnded(&backend));
        QVERIFY(!RefreshOutcome::failed(&backend));
        // The list of updates that follows, asked for with the refresh: its error would be shown
        QVERIFY(RefreshOutcome::shows(&backend, false, u"the list failed"_s));
        QVERIFY(RefreshOutcome::failed(&backend));
        RefreshOutcome::listed();
        // The check is over: the next error belongs to a check nobody asked for
        QVERIFY(!RefreshOutcome::shows(&backend, false, u"the list failed again"_s));
    }

    void testRefreshDuringAList()
    {
        // Lot 19 (Discover 6.6.7): a refresh asked for while the updates are listed waits for the
        // end of the list, once, instead of being dropped
        QStringList done;
        const auto refresh = [&done](const QString &name) {
            return [&done, name] {
                done << name;
            };
        };
        QVERIFY(!RefreshOutcome::waitsForList(refresh(u"nothing is listed"_s)));

        // The start: the refresh waits for the list; the user asks for a check meanwhile
        RefreshOutcome::listThen(RefreshOutcome::listStarted, refresh(u"start"_s));
        RefreshOutcome::asked();
        QVERIFY(RefreshOutcome::waitsForList(refresh(u"asked"_s)));
        QCOMPARE(done, QStringList());
        RefreshOutcome::listed();
        QCOMPARE(done, QStringList{u"asked"_s});
        // Its errors are shown: the user asked for it
        QObject backend;
        QVERIFY(RefreshOutcome::shows(&backend, true, u"no network"_s));

        // The list is over: the next refresh does not wait, and nothing runs twice
        QVERIFY(!RefreshOutcome::waitsForList(refresh(u"later"_s)));
        RefreshOutcome::listed();
        QCOMPARE(done.size(), 1);
    }

    void testBadMessage()
    {
        // The text of the error comes from packagekitd: only logged, and cut
        QObject backend;
        const QString huge = QString(100000, u'x') + u"\n<img src=x>"_s;
        QVERIFY(!RefreshOutcome::shows(&backend, false, huge));
        QVERIFY(!RefreshOutcome::shows(&backend, false, QString()));
        QVERIFY(RefreshOutcome::failed(&backend));
    }
};

QTEST_GUILESS_MAIN(RefreshOutcomeTest)

#include "RefreshOutcomeTest.moc"
