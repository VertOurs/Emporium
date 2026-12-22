/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include "../backends/PackageKitBackend/RemovalBlockersPolicy.h"

using namespace Qt::StringLiterals;
using RemovalBlockersPolicy::Answer;

/**
 * What is said when an application cannot be removed because installed
 * software requires it (RemovalBlockersPolicy.h, lot 16): which packages of
 * the answer of PackageKit count, and a message that the names PackageKit
 * and the catalogs give cannot break.
 */
class RemovalBlockersTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase()
    {
        // The English text, whatever the language of the machine and the
        // catalogues installed next to the test
        KLocalizedString::setLanguages({u"en_US"_s});
        QLocale::setDefault(QLocale(QLocale::English, QLocale::UnitedStates));
    }

    void testNothingRequiresIt()
    {
        QVERIFY(RemovalBlockersPolicy::blockers({}, {}).isEmpty());
        QVERIFY(RemovalBlockersPolicy::message(u"KMines"_s, {}).isEmpty());
    }

    void testOnlyInstalledPackagesCount()
    {
        // What the repositories offer and nobody installed forbids nothing
        const QList<Answer> answers{{u"plasma-workspace"_s, true, {}}, {u"yakuake"_s, false, {}}, {u"task-plasma"_s, false, {}}};
        QCOMPARE(RemovalBlockersPolicy::blockers(answers, {}), QStringList{u"plasma-workspace"_s});
    }

    void testPackagesRemovedWithItDoNotCount()
    {
        // The handbook of KMines requires KMines and is removed with it
        const QList<Answer> answers{{u"kmines-handbook"_s, true, {}}, {u"kmines"_s, true, {}}};
        QVERIFY(RemovalBlockersPolicy::blockers(answers, {u"kmines"_s, u"kmines-handbook"_s}).isEmpty());
    }

    void testNamesOnceSortedApplicationsByTheirName()
    {
        const QList<Answer> answers{
            {u"plasma-workspace"_s, true, {}},
            {u"dolphin"_s, true, u"Dolphin"_s},
            {u"plasma-workspace"_s, true, {}},
            {u" "_s, true, {}},
            {u"ark"_s, true, u"Ark"_s},
        };
        QCOMPARE(RemovalBlockersPolicy::blockers(answers, {}), (QStringList{u"Ark"_s, u"Dolphin"_s, u"plasma-workspace"_s}));
    }

    void testPartsOfTheSameSoftwareComeLast()
    {
        // konsole-doc requires konsole; with Yakuake installed it is not removed with it
        const QList<Answer> answers{{u"konsole-doc"_s, true, {}}, {u"yakuake"_s, true, u"Yakuake"_s}, {u"konsolekalendar"_s, true, {}}};
        QCOMPARE(RemovalBlockersPolicy::blockers(answers, {}, {u"konsole"_s}), (QStringList{u"konsolekalendar"_s, u"Yakuake"_s, u"konsole-doc"_s}));
        QCOMPARE(RemovalBlockersPolicy::blockers(answers, {u"konsole-doc"_s}, {u"konsole"_s, u""_s}), (QStringList{u"konsolekalendar"_s, u"Yakuake"_s}));
    }

    void testMessageOne()
    {
        QCOMPARE(RemovalBlockersPolicy::message(u"Konsole"_s, {u"plasma-workspace"_s}),
                 u"Konsole cannot be removed: plasma-workspace needs it. Nothing was removed."_s);
        QCOMPARE(RemovalBlockersPolicy::title(u"Konsole"_s), u"Cannot remove 'Konsole'"_s);
    }

    void testMessageSeveral()
    {
        QCOMPARE(RemovalBlockersPolicy::message(u"Dolphin"_s, {u"a"_s, u"b"_s}), u"Dolphin cannot be removed: a and b need it. Nothing was removed."_s);
        QCOMPARE(RemovalBlockersPolicy::message(u"Dolphin"_s, {u"a"_s, u"b"_s, u"c"_s}),
                 u"Dolphin cannot be removed: a, b, and c need it. Nothing was removed."_s);
    }

    void testAFewNamesAtMost()
    {
        QStringList many;
        for (int i = 0; i < 40; ++i) {
            many << u"package-%1"_s.arg(i, 2, 10, QLatin1Char('0'));
        }
        const QString message = RemovalBlockersPolicy::message(u"lib64qt6core6"_s, many);
        QCOMPARE(message, u"lib64qt6core6 cannot be removed: package-00, package-01, package-02 and 37 others need it. Nothing was removed."_s);
        QVERIFY(!message.contains(u"package-03"_s));
    }

    void testBadNames()
    {
        // Written by whoever publishes a repository: a name that is a tag, a very long one,
        // one over several lines. The message is plain text and stays short.
        const QString tag = u"<img src=http://example.org/a>"_s;
        const QString longName = QString(500, u'x');
        const QList<Answer> answers{{tag, true, {}}, {longName, true, {}}, {u"two\nlines"_s, true, u"An\n  application "_s}};
        const QStringList blockers = RemovalBlockersPolicy::blockers(answers, {});
        QCOMPARE(blockers.size(), 3);
        QVERIFY(blockers.contains(tag));
        QVERIFY(blockers.contains(u"An application"_s));
        for (const QString &name : blockers) {
            QVERIFY(name.size() <= RemovalBlockersPolicy::maxNameLength);
            QVERIFY(!name.contains(u'\n'));
        }
        const QString message = RemovalBlockersPolicy::message(longName, blockers);
        QVERIFY(message.size() < 4 * RemovalBlockersPolicy::maxNameLength + 100);
        QVERIFY(!message.contains(u'\n'));
        QVERIFY(RemovalBlockersPolicy::title(longName).size() < RemovalBlockersPolicy::maxNameLength + 30);
    }
};

QTEST_GUILESS_MAIN(RemovalBlockersTest)

#include "RemovalBlockersTest.moc"
