/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include "../backends/PackageKitBackend/InlineMessagesPolicy.h"

#include <QTest>
#include <memory>

using namespace Qt::StringLiterals;

/**
 * The messages of the PackageKit backend above the pages, each under its name
 * (InlineMessagesPolicy.h, lot 21, docs/internal/STATE.md). Discover keeps the
 * last one emitted only, and an empty one took any of them away.
 */
class InlineMessagesTest : public QObject
{
    Q_OBJECT

    using Name = InlineMessagesPolicy::Name;
    using Message = std::shared_ptr<QString>;

    static Message message(const QString &text)
    {
        return std::make_shared<QString>(text);
    }

private Q_SLOTS:
    void testNothing()
    {
        InlineMessagesPolicy::Table<Message> table;
        QVERIFY(!table.top());
        // What a refresh does when nothing was announced: nothing changes on screen
        QVERIFY(!table.withdraw(Name::NewVersion));
        QVERIFY(!table.top());
    }

    // The defect: a refresh takes back the new version of the system, and took the warning too
    void testOnlyItself()
    {
        InlineMessagesPolicy::Table<Message> table;
        const auto warning = message(u"off for Emporium"_s);
        QVERIFY(table.show(Name::UrpmiAlignment, u"off"_s, warning));
        QVERIFY(!table.withdraw(Name::NewVersion));
        QCOMPARE(table.top(), warning);
        QVERIFY(!table.show(Name::NewVersion, u"Mageia 11"_s, message(u"Mageia 11"_s)));
        QCOMPARE(table.top(), warning);
        QVERIFY(!table.withdraw(Name::NewVersion));
        QCOMPARE(table.top(), warning);
        QVERIFY(table.withdraw(Name::UrpmiAlignment));
        QVERIFY(!table.top());
    }

    // The one that is left shows again
    void testOrder()
    {
        InlineMessagesPolicy::Table<Message> table;
        QVERIFY(table.show(Name::NewVersion, u"n"_s, message(u"n"_s)));
        QVERIFY(table.show(Name::UrpmiAlignment, u"u"_s, message(u"u"_s)));
        QVERIFY(table.show(Name::EndOfLife, u"e"_s, message(u"e"_s)));
        QVERIFY(table.show(Name::Working, u"w1"_s, message(u"w1"_s)));
        QVERIFY(table.show(Name::Working, u"w2"_s, message(u"w2"_s)));
        QCOMPARE(*table.top(), u"w2"_s);
        // Under the one that shows: nothing changes on screen, but it counts
        QVERIFY(!table.show(Name::UrpmiAlignment, u"u2"_s, message(u"u2"_s)));
        QCOMPARE(*table.top(), u"w2"_s);
        QVERIFY(table.withdraw(Name::Working));
        QCOMPARE(*table.top(), u"e"_s);
        QVERIFY(!table.withdraw(Name::Working));
        QVERIFY(table.withdraw(Name::EndOfLife));
        QCOMPARE(*table.top(), u"u2"_s);
        QVERIFY(table.withdraw(Name::UrpmiAlignment));
        QCOMPARE(*table.top(), u"n"_s);
        QVERIFY(table.withdraw(Name::NewVersion));
        QVERIFY(!table.top());
    }

    // The same message again: the one that is there stays, the page is not told
    void testSameMessage()
    {
        InlineMessagesPolicy::Table<Message> table;
        const auto first = message(u"off for Emporium: Nonfree"_s);
        QVERIFY(table.show(Name::UrpmiAlignment, u"Nonfree"_s, first));
        QVERIFY(!table.show(Name::UrpmiAlignment, u"Nonfree"_s, message(u"off for Emporium: Nonfree"_s)));
        QCOMPARE(table.top(), first);
        // Another text is another message
        const auto second = message(u"off for Emporium: Nonfree, Tainted"_s);
        QVERIFY(table.show(Name::UrpmiAlignment, u"Nonfree, Tainted"_s, second));
        QCOMPARE(table.top(), second);
        // Taken away, then back
        QVERIFY(table.withdraw(Name::UrpmiAlignment));
        QVERIFY(table.show(Name::UrpmiAlignment, u"Nonfree, Tainted"_s, second));
        // An empty identity is one too
        QVERIFY(table.show(Name::Working, QString(), first));
        QVERIFY(!table.show(Name::Working, QString(), second));
        QCOMPARE(table.top(), first);
    }
};

QTEST_GUILESS_MAIN(InlineMessagesTest)

#include "InlineMessagesTest.moc"
