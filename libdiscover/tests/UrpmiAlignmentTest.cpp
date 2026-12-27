/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include "../backends/PackageKitBackend/UrpmiAlignment.h"

#include <QTest>

using namespace Qt::StringLiterals;

/**
 * What a comparison of the repositories of urpmi and dnf says
 * (UrpmiAlignment.h, lot 21, docs/internal/STATE.md; V1 audit, CPP-08): a list
 * that did not come was read as "nothing is off".
 */
class UrpmiAlignmentTest : public QObject
{
    Q_OBJECT

    const QList<UrpmiMedia::Repository> m_wanted{
        {.dnfId = u"mageia-x86_64-nonfree"_s, .section = u"nonfree"_s},
        {.dnfId = u"updates-x86_64-nonfree"_s, .section = u"nonfree"_s},
        {.dnfId = u"updates-x86_64-tainted"_s, .section = u"tainted"_s},
    };

private Q_SLOTS:
    void testOff()
    {
        const auto comparison = UrpmiAlignment::compare(
            m_wanted,
            {{u"mageia-x86_64"_s, true}, {u"mageia-x86_64-nonfree"_s, false}, {u"updates-x86_64-nonfree"_s, false}, {u"updates-x86_64-tainted"_s, false}},
            true);
        QVERIFY(comparison.made);
        QCOMPARE(comparison.missing, (QStringList{u"mageia-x86_64-nonfree"_s, u"updates-x86_64-nonfree"_s, u"updates-x86_64-tainted"_s}));
        QCOMPARE(comparison.sections, (QStringList{u"nonfree"_s, u"tainted"_s}));
    }

    void testAligned()
    {
        // One that dnf does not know is left alone
        const auto comparison = UrpmiAlignment::compare(m_wanted, {{u"mageia-x86_64-nonfree"_s, true}, {u"updates-x86_64-nonfree"_s, true}}, true);
        QVERIFY(comparison.made);
        QVERIFY(comparison.missing.isEmpty());
        QVERIFY(comparison.sections.isEmpty());
    }

    void testOneLeft()
    {
        const auto comparison = UrpmiAlignment::compare(m_wanted, {{u"mageia-x86_64-nonfree"_s, true}, {u"updates-x86_64-tainted"_s, false}}, true);
        QVERIFY(comparison.made);
        QCOMPARE(comparison.missing, QStringList{u"updates-x86_64-tainted"_s});
        QCOMPARE(comparison.sections, QStringList{u"tainted"_s});
    }

    // The list did not come, came in part, or is empty: nothing can be said
    void testFailed()
    {
        QVERIFY(!UrpmiAlignment::compare(m_wanted, {}, false).made);
        QVERIFY(!UrpmiAlignment::compare(m_wanted, {{u"mageia-x86_64-nonfree"_s, true}, {u"updates-x86_64-nonfree"_s, false}}, false).made);
        QVERIFY(UrpmiAlignment::compare(m_wanted, {{u"updates-x86_64-nonfree"_s, false}}, false).missing.isEmpty());
        QVERIFY(!UrpmiAlignment::compare(m_wanted, {}, true).made);
    }
};

QTEST_GUILESS_MAIN(UrpmiAlignmentTest)

#include "UrpmiAlignmentTest.moc"
