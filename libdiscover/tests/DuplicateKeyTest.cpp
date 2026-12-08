/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QFile>
#include <QTest>

#include <resources/ResourcesProxyModel.h>

using namespace Qt::StringLiterals;

/**
 * How Emporium recognises the same application in two sources: see
 * ResourcesProxyModel::duplicateKey() and emporium-same-applications.txt.
 */
class DuplicateKeyTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testNormalisation_data()
    {
        QTest::addColumn<QString>("mageia");
        QTest::addColumn<QString>("flathub");
        QTest::addColumn<bool>("same");

        // Pairs found in the catalogs of Mageia 10 and Flathub on 2026-12-08
        QTest::newRow("desktop suffix") << u"org.gnome.Shotwell.desktop"_s << u"org.gnome.Shotwell"_s << true;
        QTest::newRow("desktop suffix on the other side") << u"org.godotengine.Godot"_s << u"org.godotengine.Godot.desktop"_s << true;
        QTest::newRow("letter case") << u"io.mpv.mpv"_s << u"io.mpv.Mpv"_s << true;
        QTest::newRow("case and suffix") << u"org.scummvm.scummvm.desktop"_s << u"org.scummvm.ScummVM"_s << true;
        QTest::newRow("identical") << u"org.kde.kate"_s << u"org.kde.kate"_s << true;
        QTest::newRow("different applications") << u"org.kde.kate.desktop"_s << u"org.kde.kwrite"_s << false;
        QTest::newRow("only .desktop in common") << u"brasero.desktop"_s << u"pinta.desktop"_s << false;
        QTest::newRow("desktop inside the identifier") << u"org.example.desktop.tool"_s << u"org.example.tool"_s << false;
    }

    void testNormalisation()
    {
        QFETCH(QString, mageia);
        QFETCH(QString, flathub);
        QFETCH(bool, same);
        const QHash<QString, QString> noPairs;
        QCOMPARE(ResourcesProxyModel::duplicateKey(mageia, noPairs) == ResourcesProxyModel::duplicateKey(flathub, noPairs), same);
    }

    void testPairs()
    {
        const auto pairs = ResourcesProxyModel::parseSameApplications(
            "# a comment\n"
            "\n"
            "pinta.desktop = com.github.PintaProject.Pinta\n"
            "  org.xbmc.kodi=tv.kodi.Kodi  \n"
            "a.desktop = b\n"
            "b = c\n"
            "d = a\n");
        const auto key = [&pairs](const QString &id) {
            return ResourcesProxyModel::duplicateKey(id, pairs);
        };
        QCOMPARE(key(u"pinta.desktop"_s), key(u"com.github.PintaProject.Pinta"_s));
        QCOMPARE(key(u"Pinta"_s), key(u"com.github.pintaproject.pinta.desktop"_s));
        QCOMPARE(key(u"org.xbmc.kodi"_s), key(u"tv.kodi.Kodi"_s));
        QVERIFY(key(u"pinta.desktop"_s) != key(u"org.xbmc.kodi"_s));
        // Chained pairs make one group, in whatever order they are written
        QCOMPARE(key(u"a"_s), key(u"c"_s));
        QCOMPARE(key(u"d"_s), key(u"b.desktop"_s));
        // An identifier that is in no pair is only normalised
        QCOMPARE(key(u"org.kde.Kate.desktop"_s), u"org.kde.kate"_s);
    }

    void testOtherIdentifiers()
    {
        // What the page of an application asks the sources for, to list the other sources
        const auto pairs = ResourcesProxyModel::parseSameApplications("pinta.desktop = com.github.PintaProject.Pinta\n");
        const QStringList pinta = ResourcesProxyModel::sameApplicationIds(u"pinta.desktop"_s, pairs);
        QVERIFY(pinta.contains(u"com.github.pintaproject.pinta"_s));
        QVERIFY(pinta.contains(u"pinta.desktop"_s));
        const QStringList flathubPinta = ResourcesProxyModel::sameApplicationIds(u"com.github.PintaProject.Pinta"_s, pairs);
        QVERIFY(flathubPinta.contains(u"pinta.desktop"_s));
        // Without a pair: the two spellings of the identifier
        QCOMPARE(ResourcesProxyModel::sameApplicationIds(u"org.gnome.Shotwell"_s, pairs), (QStringList{u"org.gnome.shotwell"_s, u"org.gnome.shotwell.desktop"_s}));
    }

    void testBadInput()
    {
        // Lines that are not pairs are skipped; the valid ones around them are kept
        QTest::ignoreMessage(QtWarningMsg, QRegularExpression(u"6 lines are not of the form"_s));
        const char input[] =
            "no separator here\n"
            "a = b = c\n"
            "= b\n"
            "a =\n"
            "two words = b\n"
            "\xff\xfe\x00garbage\n"
            "good.desktop = org.example.Good\n";
        // sizeof: the input holds a NUL byte
        const auto pairs = ResourcesProxyModel::parseSameApplications(QByteArray(input, sizeof(input) - 1));
        // One entry per identifier that is replaced by another one
        QCOMPARE(pairs.size(), 1);
        QCOMPARE(ResourcesProxyModel::duplicateKey(u"good"_s, pairs), ResourcesProxyModel::duplicateKey(u"org.example.good"_s, pairs));
        QVERIFY(ResourcesProxyModel::parseSameApplications(QByteArray()).isEmpty());

        // Only the first 5000 lines are read
        QByteArray many;
        for (int i = 0; i < 6000; ++i) {
            many += "left" + QByteArray::number(i) + " = right" + QByteArray::number(i) + "\n";
        }
        QCOMPARE(ResourcesProxyModel::parseSameApplications(many).size(), 5000);
    }

    void testShippedFile()
    {
        QFile file(QStringLiteral(SAME_APPLICATIONS_FILE));
        QVERIFY2(file.open(QIODevice::ReadOnly), SAME_APPLICATIONS_FILE);
        // No warning: every line of the shipped file is a comment or a pair
        const auto pairs = ResourcesProxyModel::parseSameApplications(file.readAll());
        QVERIFY(pairs.size() >= 20);
        QCOMPARE(ResourcesProxyModel::duplicateKey(u"pinta.desktop"_s, pairs), ResourcesProxyModel::duplicateKey(u"com.github.PintaProject.Pinta"_s, pairs));
        QCOMPARE(ResourcesProxyModel::duplicateKey(u"org.xbmc.kodi"_s, pairs), ResourcesProxyModel::duplicateKey(u"tv.kodi.Kodi"_s, pairs));
        // Two programs that only share their name stay apart
        QVERIFY(ResourcesProxyModel::duplicateKey(u"org.gnome.Photos.desktop"_s, pairs) != ResourcesProxyModel::duplicateKey(u"org.kde.koko.desktop"_s, pairs));
    }
};

QTEST_GUILESS_MAIN(DuplicateKeyTest)

#include "DuplicateKeyTest.moc"
