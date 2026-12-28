/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include <limits>
#include <memory>

#include "../backends/PackageKitBackend/PackageKitBusyPolicy.h"

using namespace Qt::StringLiterals;

/**
 * PackageKitBusyPolicy.h: when a call to packagekitd waits, and the calls
 * that wait (first-launch refresh lot: "Did not receive a reply" while
 * packagekitd 1.3.5 downloads the package lists in its main loop).
 */
class PackageKitBusyTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testIsNoReply_data()
    {
        QTest::addColumn<QString>("message");
        QTest::addColumn<bool>("noReply");
        // The text of the log of the owner's VM, 18 Dec. 2026 (libdbus, DBUS_ERROR_NO_REPLY)
        QTest::newRow("libdbus")
            << u"Did not receive a reply. Possible causes include: the remote application did not send a reply, the message bus security policy blocked the reply, the reply timeout expired, or the network connection was broken."_s
            << true;
        QTest::newRow("short") << u"Did not receive a reply"_s << true;
        // Real errors of PackageKit stay errors
        QTest::newRow("download") << u"Failed to download metadata for repo 'emporium-bench-slow'"_s << false;
        QTest::newRow("access denied") << u"Rejected send message, 1 matched rules"_s << false;
        QTest::newRow("service unknown") << u"The name org.freedesktop.PackageKit was not provided by any .service files"_s << false;
        // Bad input
        QTest::newRow("empty") << QString() << false;
        QTest::newRow("inside") << u"Error: Did not receive a reply"_s << false;
        QTest::newRow("lower case") << u"did not receive a reply"_s << false;
        QTest::newRow("long") << (u"Did not receive a reply"_s + QString(100000, u'x')) << true;
        QTest::newRow("binary") << QString::fromUtf8(QByteArray("\0\xff\xfe", 3)) << false;
    }

    void testIsNoReply()
    {
        QFETCH(QString, message);
        QFETCH(bool, noReply);
        QCOMPARE(PackageKitBusyPolicy::isNoReply(message), noReply);
    }

    void testMustWait()
    {
        using PackageKitBusyPolicy::Moment;
        using PackageKitBusyPolicy::mustWait;
        // packagekitd answered a moment ago and nothing runs: at once, as before
        QVERIFY(!mustWait({.msSinceAnswer = 0}));
        QVERIFY(!mustWait({.msSinceAnswer = PackageKitBusyPolicy::freshAnswerMs}));
        // The refresh of Emporium runs, or packagekitd was asked and has not answered
        QVERIFY(mustWait({.refreshing = true, .msSinceAnswer = 0}));
        QVERIFY(mustWait({.probing = true, .msSinceAnswer = 0}));
        // Never asked (the start of the program), or the answer is old
        QVERIFY(mustWait(Moment()));
        QVERIFY(mustWait({.msSinceAnswer = PackageKitBusyPolicy::freshAnswerMs + 1}));
        QVERIFY(mustWait({.msSinceAnswer = std::numeric_limits<qint64>::max()}));
        QVERIFY(mustWait({.msSinceAnswer = std::numeric_limits<qint64>::min()}));
    }

    // Lot 20: the search of the selection of Explore failed after a refresh, while the
    // first repository of the group was being turned off
    void testMustWaitDuringAChange()
    {
        using PackageKitBusyPolicy::mustWait;
        // An answer does not count while a repository is being changed: asked again for each call
        QVERIFY(mustWait({.changing = true, .msSinceAnswer = 0}));
        // The calls that waited for that answer are made
        QVERIFY(!mustWait({.releasing = true, .changing = true, .msSinceAnswer = 0}));
        // One of them started a refresh: those after it wait for its end
        QVERIFY(mustWait({.refreshing = true, .releasing = true, .msSinceAnswer = 0}));
    }

    void testMsBeforeAsking()
    {
        using PackageKitBusyPolicy::msBeforeAsking;
        using PackageKitBusyPolicy::settleMs;
        // PackageKit 1.3.5 tells its backend 100 ms after the end of the operation
        QVERIFY(settleMs > 100);
        // No operation yet: at once
        QCOMPARE(msBeforeAsking(0, -1), 0);
        QCOMPARE(msBeforeAsking(123456, -1), 0);
        // An operation has just ended: not before settleMs, whether to ask or to believe an answer
        QCOMPARE(msBeforeAsking(1000, 1000), settleMs);
        QCOMPARE(msBeforeAsking(1000 + settleMs - 1, 1000), 1);
        QCOMPARE(msBeforeAsking(1000 + settleMs, 1000), 0);
        QCOMPARE(msBeforeAsking(1000000, 1000), 0);
        // The question was put before the end of the operation: its answer does not count
        QVERIFY(msBeforeAsking(900, 1000) > 0);
    }

    // Only a call without answer is made again, and once
    void testReadAgain()
    {
        const QString noReply = u"Did not receive a reply. Possible causes include: the remote application did not send a reply"_s;
        PackageKitBusyPolicy::ReadAgain resolve;
        // It went well
        QVERIFY(!resolve.take());
        // The two transactions of a search got no answer: no window, the search again, once
        QVERIFY(resolve.quiet(noReply));
        QVERIFY(resolve.quiet(noReply));
        QVERIFY(resolve.take());
        QVERIFY(!resolve.take());
        // Again no answer: shown, and not made a third time
        QVERIFY(!resolve.quiet(noReply));
        QVERIFY(!resolve.take());

        // An error of PackageKit is shown at once, and nothing is made again
        PackageKitBusyPolicy::ReadAgain other;
        QVERIFY(!other.quiet(u"Failed to download metadata for repo 'core'"_s));
        QVERIFY(!other.quiet(QString()));
        QVERIFY(!other.take());
    }

    // Group switch lot: what the end of the transaction of a change of a repository reports
    void testChangeEnd()
    {
        using PackageKitBusyPolicy::changeEnd;
        // ExitSuccess of PackageKit-Qt 1.1.4
        QCOMPARE(changeEnd(1), u"done"_s);
        // ExitUnknown (destroyed without an end), ExitFailed (an error, the password refused,
        // the window closed, a D-Bus call without answer), ExitCancelled, ExitKilled
        // (packagekitd stopped)
        for (const int exit : {0, 2, 3, 6}) {
            QCOMPARE(changeEnd(exit), u"failed"_s);
        }
        // Bad input: values PackageKit-Qt 1.1.4 does not define
        for (const int exit : {-1, 12, 255, std::numeric_limits<int>::max(), std::numeric_limits<int>::min()}) {
            QCOMPARE(changeEnd(exit), u"failed"_s);
        }
    }

    void testWaitingCalls()
    {
        PackageKitBusyPolicy::WaitingCalls calls;
        QObject page;
        QObject list;
        QStringList made;
        using Added = PackageKitBusyPolicy::WaitingCalls::Added;

        QCOMPARE(calls.add(&page,
                           "resolve",
                           [&made] {
                               made << u"resolve"_s;
                           }),
                 Added::Waits);
        // The same call again while it waits: the newest one, in the same rank (lot 21)
        QCOMPARE(calls.add(&page,
                           "resolve",
                           [&made] {
                               made << u"resolve again"_s;
                           }),
                 Added::Replaced);
        QVERIFY(calls.contains(&page, "resolve"));
        // Another object, or another key: another call
        QCOMPARE(calls.add(&list,
                           "resolve",
                           [&made] {
                               made << u"list"_s;
                           }),
                 Added::Waits);
        QCOMPARE(calls.add(&page,
                           "details",
                           [&made] {
                               made << u"details"_s;
                           }),
                 Added::Waits);
        // Without a key: every call waits, even the same one twice
        QCOMPARE(calls.add(&page,
                           nullptr,
                           [&made] {
                               made << u"no key 1"_s;
                           }),
                 Added::Waits);
        QCOMPARE(calls.add(&page,
                           nullptr,
                           [&made] {
                               made << u"no key 2"_s;
                           }),
                 Added::Waits);
        QCOMPARE(calls.add(&page,
                           "",
                           [&made] {
                               made << u"empty key"_s;
                           }),
                 Added::Waits);
        QCOMPARE(calls.size(), 6);

        // In the order they came
        for (const auto &call : calls.takeAll()) {
            call.function();
        }
        QCOMPARE(made, (QStringList{u"resolve again"_s, u"list"_s, u"details"_s, u"no key 1"_s, u"no key 2"_s, u"empty key"_s}));
        QCOMPARE(calls.size(), 0);
        QVERIFY(!calls.contains(&page, "resolve"));
    }

    // Lot 21 (V1 audit, CPP-02): "refresh" waits, not forced; F5 asks for a forced one, which was
    // lost. And a forced one that waits is not replaced by the hourly check.
    void testWeight()
    {
        using Added = PackageKitBusyPolicy::WaitingCalls::Added;
        PackageKitBusyPolicy::WaitingCalls calls;
        QObject backend;
        QStringList made;
        const auto call = [&made](const QString &what) {
            return [&made, what] {
                made << what;
            };
        };
        QCOMPARE(calls.add(&backend, "refresh", call(u"hourly"_s), 0), Added::Waits);
        QCOMPARE(calls.add(&backend, "getUpdates", call(u"list"_s)), Added::Waits);
        QCOMPARE(calls.add(&backend, "refresh", call(u"F5, forced"_s), 1), Added::Replaced);
        QCOMPARE(calls.add(&backend, "refresh", call(u"hourly again"_s), 0), Added::Kept);
        QCOMPARE(calls.add(&backend, "refresh", call(u"F5 again, forced"_s), 1), Added::Replaced);
        QCOMPARE(calls.size(), 2);
        for (const auto &waiting : calls.takeAll()) {
            waiting.function();
        }
        QCOMPARE(made, (QStringList{u"F5 again, forced"_s, u"list"_s}));
        // Nothing waits any more: a light one waits again
        QCOMPARE(calls.add(&backend, "refresh", call(u"hourly"_s), 0), Added::Waits);
    }

    // The arguments of the newest call are the ones used: "trigger" and "setupTransaction" (the
    // flags), "enableRepositories" (what is left)
    void testArguments()
    {
        PackageKitBusyPolicy::WaitingCalls calls;
        QObject task;
        QObject otherTask;
        QList<int> flags;
        const auto trigger = [&flags](int flag) {
            return [&flags, flag] {
                flags << flag;
            };
        };
        calls.add(&task, "trigger", trigger(1));
        calls.add(&otherTask, "trigger", trigger(10));
        calls.add(&task, "trigger", trigger(2));
        // Without a key nothing is replaced: the details of two groups of packages
        calls.add(&task, nullptr, trigger(3));
        calls.add(&task, nullptr, trigger(4));
        for (const auto &waiting : calls.takeAll()) {
            waiting.function();
        }
        QCOMPARE(flags, (QList<int>{2, 10, 3, 4}));
    }

    // Lot 21 (V1 audit, CPP-01): the limit of a search, and the variable of the test bench
    void testSearchLimit()
    {
        using PackageKitBusyPolicy::longestWaitMs;
        using PackageKitBusyPolicy::searchLimitMs;
        QCOMPARE(searchLimitMs(QString()), longestWaitMs);
        QCOMPARE(longestWaitMs, 15 * 60 * 1000);
        QCOMPARE(searchLimitMs(u"15"_s), 15000);
        QCOMPARE(searchLimitMs(u"5"_s), 5000);
        QCOMPARE(searchLimitMs(u"900"_s), longestWaitMs);
        for (const QString &bad : {u"4"_s, u"0"_s, u"-20"_s, u"901"_s, u"9999"_s, u"12s"_s, u"1.5"_s, u"1e2"_s, u"off"_s, QString(100000, u'1')}) {
            QCOMPARE(searchLimitMs(bad), longestWaitMs);
        }
    }

    void testForgetAndGone()
    {
        PackageKitBusyPolicy::WaitingCalls calls;
        QObject kept;
        auto task = std::make_unique<QObject>();
        auto gone = std::make_unique<QObject>();
        QStringList made;
        calls.add(&kept, "a", [&made] {
            made << u"kept"_s;
        });
        calls.add(task.get(), "a", [&made] {
            made << u"task"_s;
        });
        calls.add(task.get(), "b", [&made] {
            made << u"task b"_s;
        });
        calls.add(gone.get(), "a", [&made] {
            made << u"gone"_s;
        });
        // A task cancelled while its call waited
        QCOMPARE(calls.forget(task.get()), 2);
        QCOMPARE(calls.forget(task.get()), 0);
        QCOMPARE(calls.forget(nullptr), 0);
        // An object deleted while its call waited
        gone.reset();
        task.reset();
        const auto left = calls.takeAll();
        QCOMPARE(left.size(), 1);
        left.first().function();
        QCOMPARE(made, QStringList{u"kept"_s});
        // A call without an object is dropped too
        calls.add(nullptr, "x", [&made] {
            made << u"null"_s;
        });
        QCOMPARE(calls.takeAll().size(), 0);
    }

    void testBound()
    {
        PackageKitBusyPolicy::WaitingCalls calls;
        QObject object;
        int made = 0;
        for (qsizetype i = 0; i < PackageKitBusyPolicy::mostWaiting; ++i) {
            QCOMPARE(calls.add(&object,
                               nullptr,
                               [&made] {
                                   made++;
                               }),
                     PackageKitBusyPolicy::WaitingCalls::Waits);
        }
        // One more: the caller makes it now, as before
        QCOMPARE(calls.add(&object,
                           nullptr,
                           [&made] {
                               made++;
                           }),
                 PackageKitBusyPolicy::WaitingCalls::Full);
        QCOMPARE(calls.size(), PackageKitBusyPolicy::mostWaiting);
        for (const auto &call : calls.takeAll()) {
            call.function();
        }
        QCOMPARE(made, PackageKitBusyPolicy::mostWaiting);
    }
};

QTEST_GUILESS_MAIN(PackageKitBusyTest)

#include "PackageKitBusyTest.moc"
