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
            [&done, &backend] {
                done << u"refresh"_s;
                RefreshOutcome::refreshStarted(&backend);
            });
        QCOMPARE(done, QStringList{u"list"_s});
        RefreshOutcome::listed(&backend, true);
        QCOMPARE(done, (QStringList{u"list"_s, u"refresh"_s}));
        QVERIFY(!RefreshOutcome::failed(&backend));

        // The refresh fails: nobody asked, no window; the updates are not listed again
        QVERIFY(!RefreshOutcome::shows(&backend, true, u"Failed to download metadata"_s));
        QVERIFY(RefreshOutcome::failed(&backend));
        QVERIFY(!RefreshOutcome::refreshEnded(&backend));
        QVERIFY(RefreshOutcome::failed(&backend));
        // Nothing waits any more
        RefreshOutcome::listed(&backend, true);
        QCOMPARE(done.size(), 2);
    }

    void testAskedRefreshShowsItsError()
    {
        QObject backend;
        RefreshOutcome::asked();
        RefreshOutcome::refreshStarted(&backend);
        QVERIFY(RefreshOutcome::shows(&backend, true, u"Failed to download metadata"_s));
        QVERIFY(!RefreshOutcome::refreshEnded(&backend));
        QVERIFY(RefreshOutcome::failed(&backend));

        // The next check, which nobody asks for (the hourly one), is silent again
        RefreshOutcome::refreshStarted(&backend);
        QVERIFY(!RefreshOutcome::shows(&backend, true, u"Failed to download metadata"_s));
        QVERIFY(!RefreshOutcome::refreshEnded(&backend));
    }

    void testARefreshThatWorksForgetsTheFailure()
    {
        QObject backend;
        RefreshOutcome::refreshStarted(&backend);
        QVERIFY(!RefreshOutcome::shows(&backend, true, u"no network"_s));
        QVERIFY(!RefreshOutcome::refreshEnded(&backend));
        QVERIFY(RefreshOutcome::failed(&backend));

        RefreshOutcome::asked();
        RefreshOutcome::refreshStarted(&backend);
        QVERIFY(RefreshOutcome::refreshEnded(&backend));
        QVERIFY(!RefreshOutcome::failed(&backend));
        // The list of updates that follows, asked for with the refresh: its error would be shown
        QVERIFY(RefreshOutcome::shows(&backend, false, u"the list failed"_s));
        QVERIFY(RefreshOutcome::failed(&backend));
        RefreshOutcome::listed(&backend, true);
        // The check is over: the next error belongs to a check nobody asked for
        QVERIFY(!RefreshOutcome::shows(&backend, false, u"the list failed again"_s));
    }

    void testRefreshDuringAList()
    {
        // Lot 19 (Discover 6.6.7): a refresh asked for while the updates are listed waits for the
        // end of the list, once, instead of being dropped
        QObject backend;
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
        RefreshOutcome::listed(&backend, true);
        QCOMPARE(done, QStringList{u"asked"_s});
        // Its errors are shown: the user asked for it
        QVERIFY(RefreshOutcome::shows(&backend, true, u"no network"_s));

        // The list is over: the next refresh does not wait, and nothing runs twice
        QVERIFY(!RefreshOutcome::waitsForList(refresh(u"later"_s)));
        RefreshOutcome::listed(&backend, true);
        QCOMPARE(done.size(), 1);
    }

    // Lot 20: the page says that it searches until the first list, never "Up to date" before
    void testSearchingFromTheStart()
    {
        QObject backend;
        QVERIFY(!RefreshOutcome::searching(&backend));
        RefreshOutcome::searchStarts(&backend);
        QVERIFY(RefreshOutcome::searching(&backend));
        // The list the lists on the disk know, then the refresh, which may itself wait for
        // packagekitd before it starts: still searching
        int refreshes = 0;
        RefreshOutcome::listThen(RefreshOutcome::listStarted, [&refreshes] {
            refreshes++;
        });
        RefreshOutcome::listed(&backend, true);
        QCOMPARE(refreshes, 1);
        QVERIFY(RefreshOutcome::searching(&backend));
        RefreshOutcome::refreshStarted(&backend);
        QVERIFY(RefreshOutcome::searching(&backend));
        // The end of the refresh: the list that follows it is still to come
        QVERIFY(RefreshOutcome::refreshEnded(&backend));
        QVERIFY(RefreshOutcome::searching(&backend));
        RefreshOutcome::listStarted();
        RefreshOutcome::listed(&backend, true);
        QVERIFY(!RefreshOutcome::searching(&backend));
        QVERIFY(!RefreshOutcome::failed(&backend));
    }

    // Lot 20: the search always ends, and a search that failed is not "Up to date"
    void testSearchingEndsWhenItFails()
    {
        QObject backend;
        // The refresh fails: no list follows
        RefreshOutcome::searchStarts(&backend);
        RefreshOutcome::refreshStarted(&backend);
        QVERIFY(!RefreshOutcome::shows(&backend, true, u"no network"_s));
        QVERIFY(!RefreshOutcome::refreshEnded(&backend));
        QVERIFY(!RefreshOutcome::searching(&backend));
        QVERIFY(RefreshOutcome::failed(&backend));

        // The list gets no answer (packagekitd silent)
        QObject silent;
        RefreshOutcome::searchStarts(&silent);
        RefreshOutcome::listStarted();
        QVERIFY(!RefreshOutcome::shows(&silent, false, u"Did not receive a reply"_s));
        RefreshOutcome::listed(&silent, false);
        QVERIFY(!RefreshOutcome::searching(&silent));
        QVERIFY(RefreshOutcome::failed(&silent));

        // The list ends without a success and without a word (packagekitd gone)
        QObject gone;
        RefreshOutcome::searchStarts(&gone);
        RefreshOutcome::listStarted();
        RefreshOutcome::listed(&gone, false);
        QVERIFY(!RefreshOutcome::searching(&gone));
        QVERIFY(RefreshOutcome::failed(&gone));

        // Nothing to search for: an update waits for the restart
        QObject triggered;
        RefreshOutcome::searchStarts(&triggered);
        RefreshOutcome::searchOver(&triggered);
        QVERIFY(!RefreshOutcome::searching(&triggered));
        QVERIFY(!RefreshOutcome::failed(&triggered));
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
