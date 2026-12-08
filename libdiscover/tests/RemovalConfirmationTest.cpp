/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QRegularExpression>
#include <QTest>

#include "../backends/PackageKitBackend/RemovalConfirmation.h"

using namespace Qt::StringLiterals;

/**
 * The question asked before a removal (RemovalConfirmation.h): only when
 * other applications go too, and the names from the catalogs cannot break
 * the dialog.
 */
class RemovalConfirmationTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase()
    {
        // The English text, whatever the language of the machine and the
        // catalogues installed next to the test
        KLocalizedString::setLanguages({u"en_US"_s});
    }

    void testNoQuestionWithoutOtherApplications_data()
    {
        QTest::addColumn<QStringList>("others");
        QTest::newRow("nothing") << QStringList{};
        QTest::newRow("blank names") << QStringList{u""_s, u"   "_s};
        QTest::newRow("only the application itself") << QStringList{u"Audacity"_s, u" Audacity "_s};
    }

    void testNoQuestionWithoutOtherApplications()
    {
        QFETCH(QStringList, others);
        QVERIFY(RemovalConfirmation::text(u"Audacity"_s, others).isEmpty());
    }

    void testListsTheOtherApplications()
    {
        const QString text = RemovalConfirmation::text(u"GIMP"_s, {u"Zeta"_s, u"alpha"_s, u"Zeta"_s});
        QVERIFY(text.contains(u"<b>GIMP</b>"_s));
        // sorted, once each, as list items left as markup
        QVERIFY(text.contains(u"<ul><li>alpha</li><li>Zeta</li></ul>"_s));
        QCOMPARE(text.count(u"Zeta"_s), 1);
    }

    void testMarkupInNamesIsEscaped()
    {
        const QString text = RemovalConfirmation::text(u"<i>x</i>"_s, {u"<img src=http://example.org/a>"_s, u"A & B"_s});
        QVERIFY(!text.contains(u"<img"_s));
        QVERIFY(!text.contains(u"<i>x"_s));
        QVERIFY(text.contains(u"&lt;img src=http://example.org/a&gt;"_s));
        QVERIFY(text.contains(u"A &amp; B"_s));
        // escaped once, not twice
        QVERIFY(!text.contains(u"&amp;lt;"_s));
    }

    void testLongNamesAreCut()
    {
        const QString longName(10000, u'a');
        const QString text = RemovalConfirmation::text(longName, {longName + u'b'});
        QVERIFY(text.size() < 2000);
        QVERIFY(text.contains(QChar(0x2026)));
    }

    void testManyApplicationsAreCut()
    {
        QStringList others;
        for (int i = 0; i < 5000; ++i) {
            others << u"App %1"_s.arg(i, 4, 10, u'0');
        }
        const QString text = RemovalConfirmation::text(u"Base"_s, others);
        QCOMPARE(text.count(u"<li>"_s), RemovalConfirmation::maxShownApplications + 1);
        // KI18n groups the digits as the locale says ("4,990", "4 990")
        QVERIFY2(text.contains(QRegularExpression(u"<li>and 4\\D?990 others</li>"_s)), qPrintable(text.right(200)));
        QVERIFY(!text.contains(u"App 0010"_s));
    }
};

QTEST_GUILESS_MAIN(RemovalConfirmationTest)

#include "RemovalConfirmationTest.moc"
