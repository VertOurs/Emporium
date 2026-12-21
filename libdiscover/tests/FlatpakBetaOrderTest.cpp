/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include <algorithm>

#include "../backends/FlatpakBackend/FlatpakBetaOrder.h"

using namespace Qt::StringLiterals;

/**
 * FlatpakBetaOrder.h (lot 15): Flathub Beta, added after Flathub, never
 * goes before Flathub.
 */
class FlatpakBetaOrderTest : public QObject
{
    Q_OBJECT

    /// The sources in the order of their rows, as FlatpakSourcesBackend::originIndex() answers
    static auto rowsOf(const QStringList &sources)
    {
        return [sources](const QString &remote) {
            const qsizetype row = sources.indexOf(remote);
            return row < 0 ? FlatpakBetaOrder::NoRow : static_cast<int>(row);
        };
    }

    static QStringList sorted(const QStringList &sources, QStringList remotes)
    {
        std::sort(remotes.begin(), remotes.end(), [&sources](const QString &left, const QString &right) {
            return FlatpakBetaOrder::lessThan(left, right, rowsOf(sources));
        });
        return remotes;
    }

private Q_SLOTS:
    void testStableOf_data()
    {
        QTest::addColumn<QString>("remote");
        QTest::addColumn<QString>("stable");
        QTest::newRow("flathub-beta") << u"flathub-beta"_s << u"flathub"_s;
        QTest::newRow("flathub") << u"flathub"_s << QString();
        QTest::newRow("another catalogue") << u"kdeapps-beta"_s << u"kdeapps"_s;
        QTest::newRow("two suffixes") << u"flathub-beta-beta"_s << u"flathub-beta"_s;
        // Not named as the beta of another remote
        QTest::newRow("beta alone") << u"beta"_s << QString();
        QTest::newRow("suffix alone") << u"-beta"_s << QString();
        QTest::newRow("no dash") << u"flathubbeta"_s << QString();
        QTest::newRow("upper case") << u"flathub-BETA"_s << QString();
        QTest::newRow("in the middle") << u"flathub-beta-mirror"_s << QString();
        // Bad input
        QTest::newRow("empty") << QString() << QString();
        QTest::newRow("too long") << (QString(FlatpakBetaOrder::MaximumName, u'x') + u"-beta"_s) << QString();
        QTest::newRow("longest") << (QString(FlatpakBetaOrder::MaximumName - 5, u'x') + u"-beta"_s) << QString(FlatpakBetaOrder::MaximumName - 5, u'x');
        QTest::newRow("not ASCII") << u"dépôt\u202e-beta"_s << u"dépôt\u202e"_s;
    }

    void testStableOf()
    {
        QFETCH(QString, remote);
        QFETCH(QString, stable);
        QCOMPARE(FlatpakBetaOrder::stableOf(remote), stable);
    }

    void testFlathubFirst()
    {
        using FlatpakBetaOrder::lessThan;
        // Flathub Beta added after Flathub: FlatpakSourcesBackend::addRemote() gives it the first row
        const QStringList added{u"flathub-beta"_s, u"flathub"_s};
        QVERIFY(lessThan(u"flathub"_s, u"flathub-beta"_s, rowsOf(added)));
        QVERIFY(!lessThan(u"flathub-beta"_s, u"flathub"_s, rowsOf(added)));
        // Flathub first already: nothing changes
        const QStringList saved{u"flathub"_s, u"flathub-beta"_s};
        QVERIFY(lessThan(u"flathub"_s, u"flathub-beta"_s, rowsOf(saved)));
        QVERIFY(!lessThan(u"flathub-beta"_s, u"flathub"_s, rowsOf(saved)));
        // Never before itself
        QVERIFY(!lessThan(u"flathub"_s, u"flathub"_s, rowsOf(added)));
        QVERIFY(!lessThan(u"flathub-beta"_s, u"flathub-beta"_s, rowsOf(added)));
    }

    void testOtherRemotesKeepTheirRows()
    {
        using FlatpakBetaOrder::lessThan;
        // Without a remote named "flathub", "flathub-beta" is a remote as any other
        const QStringList alone{u"flathub-beta"_s, u"fedora"_s};
        QVERIFY(lessThan(u"flathub-beta"_s, u"fedora"_s, rowsOf(alone)));
        QVERIFY(!lessThan(u"fedora"_s, u"flathub-beta"_s, rowsOf(alone)));
        // Two catalogues: the order of the rows, as Discover
        const QStringList two{u"fedora"_s, u"flathub"_s};
        QVERIFY(lessThan(u"fedora"_s, u"flathub"_s, rowsOf(two)));
        QVERIFY(!lessThan(u"flathub"_s, u"fedora"_s, rowsOf(two)));
        // A remote that is not listed (INT_MAX) goes last, as before
        QVERIFY(lessThan(u"flathub"_s, u"gone"_s, rowsOf(two)));
        QVERIFY(!lessThan(u"gone"_s, u"flathub"_s, rowsOf(two)));
        QVERIFY(!lessThan(u"gone"_s, u"gone-beta"_s, rowsOf(two)));
        QVERIFY(!lessThan(QString(), QString(), rowsOf(two)));
    }

    // std::sort needs one order: the beta takes the place right after its stable remote,
    // whatever stands between them, and nothing else moves
    void testOneOrder_data()
    {
        QTest::addColumn<QStringList>("sources");
        QTest::addColumn<QStringList>("expected");
        QTest::newRow("beta first") << QStringList{u"flathub-beta"_s, u"flathub"_s} << QStringList{u"flathub"_s, u"flathub-beta"_s};
        QTest::newRow("another between") << QStringList{u"flathub-beta"_s, u"fedora"_s, u"flathub"_s}
                                         << QStringList{u"fedora"_s, u"flathub"_s, u"flathub-beta"_s};
        QTest::newRow("another after") << QStringList{u"flathub-beta"_s, u"flathub"_s, u"fedora"_s}
                                       << QStringList{u"flathub"_s, u"flathub-beta"_s, u"fedora"_s};
        QTest::newRow("beta last") << QStringList{u"flathub"_s, u"fedora"_s, u"flathub-beta"_s} << QStringList{u"flathub"_s, u"fedora"_s, u"flathub-beta"_s};
        QTest::newRow("two catalogues") << QStringList{u"kdeapps-beta"_s, u"flathub-beta"_s, u"flathub"_s, u"kdeapps"_s}
                                        << QStringList{u"flathub"_s, u"flathub-beta"_s, u"kdeapps"_s, u"kdeapps-beta"_s};
        QTest::newRow("a beta of a beta") << QStringList{u"flathub-beta-beta"_s, u"flathub-beta"_s, u"flathub"_s}
                                          << QStringList{u"flathub"_s, u"flathub-beta"_s, u"flathub-beta-beta"_s};
    }

    void testOneOrder()
    {
        QFETCH(QStringList, sources);
        QFETCH(QStringList, expected);
        // Every order the entries can come in gives the same list
        QStringList remotes = sources;
        std::sort(remotes.begin(), remotes.end());
        do {
            QCOMPARE(sorted(sources, remotes), expected);
        } while (std::next_permutation(remotes.begin(), remotes.end()));
        // And "<" is one order: never both ways, and transitive
        for (const QString &a : std::as_const(sources)) {
            for (const QString &b : std::as_const(sources)) {
                const bool ab = FlatpakBetaOrder::lessThan(a, b, rowsOf(sources));
                const bool ba = FlatpakBetaOrder::lessThan(b, a, rowsOf(sources));
                QVERIFY2(!(ab && ba), qPrintable(a + u' ' + b));
                QVERIFY2(a == b || ab || ba, qPrintable(a + u' ' + b));
                for (const QString &c : std::as_const(sources)) {
                    if (ab && FlatpakBetaOrder::lessThan(b, c, rowsOf(sources))) {
                        QVERIFY2(FlatpakBetaOrder::lessThan(a, c, rowsOf(sources)), qPrintable(a + u' ' + b + u' ' + c));
                    }
                }
            }
        }
    }
};

QTEST_GUILESS_MAIN(FlatpakBetaOrderTest)

#include "FlatpakBetaOrderTest.moc"
