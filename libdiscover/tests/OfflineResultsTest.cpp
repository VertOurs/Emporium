/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include "../backends/PackageKitBackend/OfflineResultsPolicy.h"

using namespace Qt::StringLiterals;

/**
 * OfflineResultsPolicy.h (lot 20): a report of an offline update that failed,
 * or that does not exist, is cleared, as Discover does; the report of a
 * success is kept; nothing is cleared when packagekitd did not say.
 */
class OfflineResultsTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testRead_data()
    {
        QTest::addColumn<QString>("error");
        QTest::addColumn<bool>("success");
        QTest::addColumn<int>("answer");

        QTest::newRow("an update that succeeded") << QString() << true << int(OfflineResultsPolicy::Keep);
        QTest::newRow("an update that failed") << QString() << false << int(OfflineResultsPolicy::Clear);
        // busctl call org.freedesktop.PackageKit /org/freedesktop/PackageKit org.freedesktop.PackageKit.Offline GetResults, PackageKit 1.3.5
        QTest::newRow("no report") << u"org.gtk.GDBus.UnmappedGError.Quark._pk_2dengine_2derror_2dquark.Code1"_s << false << int(OfflineResultsPolicy::Clear);
        // No answer in time, or nobody to answer
        for (const char *name :
             {"NoReply", "Timeout", "TimedOut", "ServiceUnknown", "NameHasNoOwner", "Disconnected", "AccessDenied", "UnknownMethod", "Spawn.ExecFailed"}) {
            QTest::newRow(name) << u"org.freedesktop.DBus.Error."_s + QLatin1String(name) << false << int(OfflineResultsPolicy::Unknown);
        }
        QTest::newRow("QtDBus") << u"org.qtproject.QtDBus.Error.InvalidSignature"_s << false << int(OfflineResultsPolicy::Unknown);
        // Whatever comes with an error is not a report
        QTest::newRow("an error and a success") << u"org.freedesktop.DBus.Error.NoReply"_s << true << int(OfflineResultsPolicy::Unknown);
    }

    void testRead()
    {
        QFETCH(QString, error);
        QFETCH(bool, success);
        QFETCH(int, answer);
        QCOMPARE(int(OfflineResultsPolicy::read(error, success)), answer);
    }
};

QTEST_GUILESS_MAIN(OfflineResultsTest)

#include "OfflineResultsTest.moc"
