/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include "../backends/PackageKitBackend/InstalledMetainfoPolicy.h"

using namespace Qt::StringLiterals;

/**
 * InstalledMetainfoPolicy.h, with the identifiers read in mageia:10 on
 * 2026-12-14 for kcolorchooser-25.12.1-1.mga10.
 */
class InstalledMetainfoTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testKColorChooserOfMageia()
    {
        // The component of /usr/share/metainfo/org.kde.kcolorchooser.appdata.xml: no package, no
        // bundle, <launchable type="desktop-id">org.kde.kcolorchooser.desktop</launchable>
        QCOMPARE(InstalledMetainfoPolicy::fileToLookUp({}, false, {u"org.kde.kcolorchooser.desktop"_s}),
                 u"/usr/share/applications/org.kde.kcolorchooser.desktop"_s);
        // "pkgcli -f installed search file /usr/share/applications/org.kde.kcolorchooser.desktop"
        QCOMPARE(InstalledMetainfoPolicy::packageFromAnswer({u"kcolorchooser"_s}), u"kcolorchooser"_s);
        // The identifier is the same on both sides, whatever the letter case
        QCOMPARE(InstalledMetainfoPolicy::key(u"org.kde.kcolorchooser.desktop"_s), InstalledMetainfoPolicy::key(u"org.kde.KColorChooser.desktop"_s));
    }

    void testNotACandidate()
    {
        // A component of the catalog has its package; the Flathub one is a bundle
        QVERIFY(InstalledMetainfoPolicy::fileToLookUp({u"kcalc"_s}, false, {u"org.kde.kcalc.desktop"_s}).isEmpty());
        QVERIFY(InstalledMetainfoPolicy::fileToLookUp({}, true, {u"org.kde.kcolorchooser.desktop"_s}).isEmpty());
        // Nothing to launch: nothing to ask about
        QVERIFY(InstalledMetainfoPolicy::fileToLookUp({}, false, {}).isEmpty());
    }

    void testBadLaunchables_data()
    {
        QTest::addColumn<QString>("launchable");
        QTest::newRow("a path") << u"../../etc/passwd.desktop"_s;
        QTest::newRow("a directory") << u"kde/org.kde.kcalc.desktop"_s;
        QTest::newRow("absolute") << u"/usr/share/applications/a.desktop"_s;
        QTest::newRow("not a desktop file") << u"org.kde.kcalc"_s;
        QTest::newRow("only the suffix") << u".desktop"_s;
        QTest::newRow("hidden") << u".hidden.desktop"_s;
        QTest::newRow("a blank") << u"a b.desktop"_s;
        QTest::newRow("shell characters") << u"a;reboot.desktop"_s;
        QTest::newRow("a quote") << u"a'b.desktop"_s;
        QTest::newRow("not ASCII") << u"é.desktop"_s;
        QTest::newRow("too long") << QString(InstalledMetainfoPolicy::maxIdLength, u'a') + u".desktop"_s;
        QTest::newRow("empty") << QString();
    }

    void testBadLaunchables()
    {
        QFETCH(QString, launchable);
        QVERIFY(InstalledMetainfoPolicy::fileToLookUp({}, false, {launchable}).isEmpty());
        // A good one after a bad one is still used
        QCOMPARE(InstalledMetainfoPolicy::fileToLookUp({}, false, {launchable, u"ok.app.desktop"_s}), u"/usr/share/applications/ok.app.desktop"_s);
    }

    void testBadAnswers()
    {
        QVERIFY(InstalledMetainfoPolicy::packageFromAnswer({}).isEmpty());
        // Two packages claim the file: none is believed
        QVERIFY(InstalledMetainfoPolicy::packageFromAnswer({u"kcolorchooser"_s, u"other"_s}).isEmpty());
        // The same package twice (two architectures) is one answer
        QCOMPARE(InstalledMetainfoPolicy::packageFromAnswer({u"kcolorchooser"_s, u"kcolorchooser"_s}), u"kcolorchooser"_s);
        QVERIFY(InstalledMetainfoPolicy::packageFromAnswer({u"a b"_s}).isEmpty());
        QVERIFY(InstalledMetainfoPolicy::packageFromAnswer({u"-rf"_s}).isEmpty());
        QVERIFY(InstalledMetainfoPolicy::packageFromAnswer({u"a/b"_s}).isEmpty());
        QVERIFY(InstalledMetainfoPolicy::packageFromAnswer({QString()}).isEmpty());
        QVERIFY(InstalledMetainfoPolicy::packageFromAnswer({QString(InstalledMetainfoPolicy::maxPackageNameLength + 1, u'a')}).isEmpty());
        QCOMPARE(InstalledMetainfoPolicy::packageFromAnswer({u"lib64qt6core6"_s}), u"lib64qt6core6"_s);
        QCOMPARE(InstalledMetainfoPolicy::packageFromAnswer({u"gcc-c++"_s}), u"gcc-c++"_s);
    }
};

QTEST_GUILESS_MAIN(InstalledMetainfoTest)

#include "InstalledMetainfoTest.moc"
