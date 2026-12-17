/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QFile>
#include <QTemporaryDir>
#include <QTest>

#include "../InstalledDesktopComment.h"

using namespace Qt::StringLiterals;

/**
 * Lot 14, point 11: the translated comment of an installed desktop file
 * (InstalledDesktopComment.h). The file is an extract of
 * /usr/share/applications/firefox.desktop of firefox-153.8.0-1.mga10, read
 * in the mageia:10 container on 2026-12-16.
 */
class InstalledDesktopCommentTest : public QObject
{
    Q_OBJECT

    QTemporaryDir m_dir;

    QString write(const QString &name, const QByteArray &contents)
    {
        QString path = m_dir.filePath(name);
        QFile file(path);
        if (!file.open(QIODevice::WriteOnly)) {
            return {};
        }
        file.write(contents);
        return path;
    }

    static QByteArray firefox()
    {
        return "[Desktop Entry]\n"
               "Name=Firefox\n"
               "GenericName=Web Browser\n"
               "GenericName[fr]=Navigateur Web\n"
               "Comment=Browse the Web\n"
               "Comment[fr]=Navigue sur Internet\n"
               "Comment[it]=Naviga su Internet\n"
               "Exec=firefox %u\n"
               "Icon=firefox\n"
               "Type=Application\n";
    }

private Q_SLOTS:
    void testFirefoxOfMageia()
    {
        const QString path = write(u"firefox.desktop"_s, firefox());
        QVERIFY(!path.isEmpty());
        // A French session: the locale of Qt is "fr_FR"
        QCOMPARE(InstalledDesktopComment::translatedIn(path, u"fr_FR"_s), u"Navigue sur Internet"_s);
        QCOMPARE(InstalledDesktopComment::translatedIn(path, u"fr"_s), u"Navigue sur Internet"_s);
        QCOMPARE(InstalledDesktopComment::translatedIn(path, u"it_IT"_s), u"Naviga su Internet"_s);
        // No German in the file: nothing, not the English comment
        QCOMPARE(InstalledDesktopComment::translatedIn(path, u"de_DE"_s), QString());
        // An English session has nothing to gain
        QCOMPARE(InstalledDesktopComment::translatedIn(path, u"en_US"_s), QString());
        QCOMPARE(InstalledDesktopComment::translatedIn(path, u"C"_s), QString());
    }

    void testNoComment()
    {
        const QString path = write(u"plain.desktop"_s, "[Desktop Entry]\nName=Plain\nName[fr]=Simple\nType=Application\n");
        QCOMPARE(InstalledDesktopComment::translatedIn(path, u"fr_FR"_s), QString());
        // A translation that says the same as the original is not one
        const QString same = write(u"same.desktop"_s, "[Desktop Entry]\nName=Same\nComment=Editor\nComment[fr]=Editor\nType=Application\n");
        QCOMPARE(InstalledDesktopComment::translatedIn(same, u"fr_FR"_s), QString());
    }

    void testBadInput()
    {
        // No such file, a directory
        QCOMPARE(InstalledDesktopComment::translatedIn(m_dir.filePath(u"missing.desktop"_s), u"fr_FR"_s), QString());
        QCOMPARE(InstalledDesktopComment::translatedIn(m_dir.path(), u"fr_FR"_s), QString());
        // Not a desktop file at all
        const QString garbage = write(u"garbage.desktop"_s, QByteArray(4096, '\xff'));
        QCOMPARE(InstalledDesktopComment::translatedIn(garbage, u"fr_FR"_s), QString());
        // A comment nobody would read
        const QString longComment =
            write(u"long.desktop"_s, "[Desktop Entry]\nName=Long\nComment=Short\nComment[fr]=" + QByteArray(5000, 'a') + "\nType=Application\n");
        QCOMPARE(InstalledDesktopComment::translatedIn(longComment, u"fr_FR"_s), QString());
        // A file far larger than a desktop file
        const QString huge = write(u"huge.desktop"_s, firefox() + QByteArray(2097152, '#'));
        QCOMPARE(InstalledDesktopComment::translatedIn(huge, u"fr_FR"_s), QString());
        // Line breaks and spaces are flattened
        const QString spaced = write(u"spaced.desktop"_s, "[Desktop Entry]\nName=Spaced\nComment=One\nComment[fr]=  Un   deux  \nType=Application\n");
        QCOMPARE(InstalledDesktopComment::translatedIn(spaced, u"fr_FR"_s), u"Un deux"_s);
    }

    void testDesktopIds()
    {
        QVERIFY(InstalledDesktopComment::isDesktopId(u"firefox.desktop"_s));
        QVERIFY(InstalledDesktopComment::isDesktopId(u"org.mozilla.firefox.desktop"_s));
        // A path, a hidden file, another kind of file, nothing: never looked for
        QVERIFY(!InstalledDesktopComment::isDesktopId(u"../../etc/passwd.desktop"_s));
        QVERIFY(!InstalledDesktopComment::isDesktopId(u"/usr/share/applications/firefox.desktop"_s));
        QVERIFY(!InstalledDesktopComment::isDesktopId(u".desktop"_s));
        QVERIFY(!InstalledDesktopComment::isDesktopId(u".hidden.desktop"_s));
        QVERIFY(!InstalledDesktopComment::isDesktopId(u"firefox"_s));
        QVERIFY(!InstalledDesktopComment::isDesktopId(QString()));
        QVERIFY(!InstalledDesktopComment::isDesktopId(QString(300, u'a') + u".desktop"_s));
        // Names that are not installed, bad names, more names than are ever tried: nothing
        QCOMPARE(InstalledDesktopComment::forApplication({u"emporium-test-not-installed.desktop"_s, u"../x.desktop"_s, QString()}, u"fr_FR"_s), QString());
        QStringList many;
        for (int index = 0; index < 100; ++index) {
            many += u"emporium-test-not-installed-%1.desktop"_s.arg(index);
        }
        QCOMPARE(InstalledDesktopComment::forApplication(many, u"fr_FR"_s), QString());
        QCOMPARE(InstalledDesktopComment::forApplication({}, u"fr_FR"_s), QString());
    }
};

QTEST_GUILESS_MAIN(InstalledDesktopCommentTest)

#include "InstalledDesktopCommentTest.moc"
