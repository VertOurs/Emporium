/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include "../backends/PackageKitBackend/ForcedRefresh.h"

#include <QTemporaryDir>
#include <QTest>

using namespace Qt::StringLiterals;

/**
 * The date of the last forced refresh (ForcedRefresh.h, lot 21,
 * docs/internal/STATE.md; V1 audit, CPP-05): a refresh that failed left its
 * date, and the next one, asked for a moment later, downloaded nothing.
 */
class ForcedRefreshTest : public QObject
{
    Q_OBJECT

    QTemporaryDir m_dir;
    KSharedConfig::Ptr m_config;
    KConfigGroup m_file;

    static QDateTime ago(qint64 seconds)
    {
        return QDateTime::currentDateTimeUtc().addSecs(-seconds);
    }

private Q_SLOTS:
    void init()
    {
        ForcedRefresh::state() = {};
        m_config = KSharedConfig::openConfig(m_dir.filePath(QString::fromLatin1(QTest::currentTestFunction())), KConfig::SimpleConfig);
        m_file = m_config->group(u"PackageKit"_s);
    }

    void testFailedAfterADate()
    {
        const QDateTime before = ago(7200);
        ForcedRefresh::write(m_file, before);
        QVERIFY(ForcedRefresh::olderThan(3600, m_file));

        // While it runs, and if the program is closed then: it counts
        ForcedRefresh::starts(true, m_file);
        QVERIFY(!ForcedRefresh::olderThan(300, m_file));

        QVERIFY(ForcedRefresh::failed(m_file).isValid());
        QCOMPARE(ForcedRefresh::date(m_file), before);
        QVERIFY(ForcedRefresh::olderThan(300, m_file));
        // Told twice
        QVERIFY(!ForcedRefresh::failed(m_file).isValid());
        QCOMPARE(ForcedRefresh::date(m_file), before);
    }

    void testFailedTheFirstTime()
    {
        QVERIFY(ForcedRefresh::olderThan(300, m_file));
        ForcedRefresh::starts(true, m_file);
        QVERIFY(!ForcedRefresh::olderThan(300, m_file));
        ForcedRefresh::failed(m_file);
        QVERIFY(!m_file.hasKey(ForcedRefresh::dateKey));
        QVERIFY(ForcedRefresh::olderThan(300, m_file));
    }

    void testNotForced()
    {
        const QDateTime before = ago(100);
        ForcedRefresh::write(m_file, before);
        ForcedRefresh::starts(false, m_file);
        QCOMPARE(ForcedRefresh::date(m_file), before);
        QVERIFY(!ForcedRefresh::failed(m_file).isValid());
        QCOMPARE(ForcedRefresh::date(m_file), before);
        // Nor does it bring back the date of a forced one that succeeded before it
        ForcedRefresh::starts(true, m_file);
        const QDateTime forced = ForcedRefresh::date(m_file);
        ForcedRefresh::starts(false, m_file);
        ForcedRefresh::failed(m_file);
        QCOMPARE(ForcedRefresh::date(m_file), forced);
    }

    // Given up, then it ends well after all
    void testLateSuccess()
    {
        ForcedRefresh::write(m_file, ago(7200));
        ForcedRefresh::starts(true, m_file);
        const QDateTime startedAt = ForcedRefresh::failed(m_file);
        QVERIFY(ForcedRefresh::olderThan(3600, m_file));
        ForcedRefresh::lateSuccess(startedAt, m_file);
        QVERIFY(!ForcedRefresh::olderThan(300, m_file));

        // A newer one has succeeded meanwhile: its date stays
        const QDateTime newer = QDateTime::currentDateTimeUtc();
        ForcedRefresh::write(m_file, newer);
        ForcedRefresh::lateSuccess(newer.addSecs(-1000), m_file);
        QCOMPARE(ForcedRefresh::date(m_file), newer);

        // A newer one runs, then fails: the date of the late one is there
        ForcedRefresh::write(m_file, ago(7200));
        ForcedRefresh::starts(true, m_file);
        const QDateTime late = ago(900);
        ForcedRefresh::lateSuccess(late, m_file);
        QVERIFY(!ForcedRefresh::olderThan(300, m_file));
        ForcedRefresh::failed(m_file);
        QCOMPARE(ForcedRefresh::date(m_file), late);

        // It was not forced: nothing is written
        ForcedRefresh::lateSuccess({}, m_file);
        QCOMPARE(ForcedRefresh::date(m_file), late);
    }

    // Bad input: the file is in the directory of the user
    void testBadDate()
    {
        for (const QString &bad : {u"yesterday"_s, QString(), u"2026,13,45,99,99,99,UTC"_s, QString(100000, u'9')}) {
            m_file.writeEntry(ForcedRefresh::dateKey, bad);
            QVERIFY(ForcedRefresh::olderThan(3600, m_file));
            ForcedRefresh::starts(true, m_file);
            QVERIFY(!ForcedRefresh::olderThan(3600, m_file));
            ForcedRefresh::failed(m_file);
            QVERIFY(ForcedRefresh::olderThan(3600, m_file));
        }
        // In the future (the clock was changed)
        ForcedRefresh::write(m_file, ago(-7200));
        QVERIFY(ForcedRefresh::olderThan(3600, m_file));
    }
};

QTEST_GUILESS_MAIN(ForcedRefreshTest)

#include "ForcedRefreshTest.moc"
