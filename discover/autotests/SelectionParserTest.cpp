/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QFile>
#include <QTest>

#include "../SelectionParser.h"

using namespace Qt::StringLiterals;

class SelectionParserTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testText()
    {
        const QStringList selection = parseSelection(
            "# a comment\n"
            "\n"
            "org.kde.kate   # trailing comment\n"
            "  appstream://org.videolan.VLC  \n"
            "org.kde.kate\n"
            "dummy://dummy.1\n");
        QCOMPARE(selection, (QStringList{u"appstream://org.kde.kate"_s, u"appstream://org.videolan.VLC"_s, u"dummy://dummy.1"_s}));
    }

    void testJson()
    {
        // The format of the lists of KDE Discover
        const QStringList selection = parseSelection("[\n  \"appstream://org.kde.krita\",\n  \"appstream://org.kde.kate.desktop\"\n]\n");
        QCOMPARE(selection, (QStringList{u"appstream://org.kde.krita"_s, u"appstream://org.kde.kate.desktop"_s}));
    }

    void testBadInput()
    {
        QVERIFY(parseSelection(QByteArray()).isEmpty());
        QVERIFY(parseSelection("[ this is not json").isEmpty());
        QVERIFY(parseSelection("[1, 2, {\"a\": 3}, null]").isEmpty());
        const char binary[] = "\xff\xfe\x00\x01\n\x00\n";
        QVERIFY(parseSelection(QByteArray(binary, sizeof(binary) - 1)).isEmpty());

        // Only appstream: (and the dummy: of the test backend) are kept: no file, no web address
        const QStringList selection = parseSelection(
            "file:///home/user/evil.rpm\n"
            "https://example.org/app.flatpakref\n"
            "flatpak+https://example.org/app.flatpakref\n"
            "two words\n"
            "appstream://\n"
            + QByteArray(300, 'a') + "\n"
            "org.kde.kate\n");
        QCOMPARE(selection, QStringList{u"appstream://org.kde.kate"_s});

        // At most 100 entries by default
        QByteArray many;
        for (int i = 0; i < 500; ++i) {
            many += "org.example.app" + QByteArray::number(i) + "\n";
        }
        QCOMPARE(parseSelection(many).size(), 100);
        QCOMPARE(parseSelection(many, 7).size(), 7);
    }

    void testShippedFile()
    {
        QFile file(QStringLiteral(SELECTION_FILE));
        QVERIFY2(file.open(QIODevice::ReadOnly), SELECTION_FILE);
        const QStringList selection = parseSelection(file.readAll());
        QCOMPARE(selection.size(), 20);
        QVERIFY(selection.contains(u"appstream://org.mozilla.firefox"_s));
    }
};

QTEST_GUILESS_MAIN(SelectionParserTest)

#include "SelectionParserTest.moc"
