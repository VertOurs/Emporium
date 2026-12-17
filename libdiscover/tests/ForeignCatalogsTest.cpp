/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QFile>
#include <QTemporaryDir>
#include <QTest>

#include "../backends/PackageKitBackend/ForeignCatalogs.h"

using namespace Qt::StringLiterals;

/**
 * ForeignCatalogs.h: which Flatpak remotes have an AppStream catalog on
 * disk. The layout is the one of a mageia:10 container with Flathub added
 * for the user (2026-12-15):
 * ~/.local/share/flatpak/appstream/flathub/x86_64/active/appstream.xml.gz.
 */
class ForeignCatalogsTest : public QObject
{
    Q_OBJECT

    static void write(const QString &path, const QByteArray &contents = "x")
    {
        QVERIFY(QDir().mkpath(QFileInfo(path).path()));
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(contents);
    }

private Q_SLOTS:
    void testStamp()
    {
        QTemporaryDir user;
        QTemporaryDir system;
        const QStringList roots{user.path() + u"/flatpak/appstream"_s, system.path() + u"/appstream"_s};

        // No Flatpak at all, then a remote without a catalog yet
        QCOMPARE(ForeignCatalogs::stamp(roots), QString());
        QVERIFY(QDir().mkpath(roots.at(0) + u"/flathub/x86_64"_s));
        QCOMPARE(ForeignCatalogs::stamp(roots), QString());

        // The catalog of Flathub arrives
        const QString flathub = roots.at(0) + u"/flathub/x86_64/active/appstream.xml.gz"_s;
        write(flathub);
        const QString one = ForeignCatalogs::stamp(roots);
        QCOMPARE(one, flathub + u'\n');

        // Updated: the same stamp (no list searches again for that)
        write(flathub, "a longer catalog");
        QCOMPARE(ForeignCatalogs::stamp(roots), one);

        // A second remote, for the whole computer, with a catalog that is not compressed
        const QString beta = roots.at(1) + u"/flathub-beta/x86_64/active/appstream.xml"_s;
        write(beta);
        QCOMPARE(ForeignCatalogs::stamp(roots), one + beta + u'\n');

        // Removed again
        QVERIFY(QFile::remove(flathub));
        QCOMPARE(ForeignCatalogs::stamp(roots), beta + u'\n');
    }

    void testBadInput()
    {
        QTemporaryDir dir;
        const QString root = dir.path() + u"/appstream"_s;
        // A file where a remote is expected, a directory where the catalog is expected
        write(root + u"/not-a-remote"_s);
        QVERIFY(QDir().mkpath(root + u"/odd/x86_64/active/appstream.xml.gz"_s));
        QCOMPARE(ForeignCatalogs::stamp({root}), QString());
        // A root that does not exist, or is a file
        QCOMPARE(ForeignCatalogs::stamp({dir.path() + u"/missing"_s, root + u"/not-a-remote"_s}), QString());

        // More remotes and architectures than the bounds
        for (int remote = 0; remote < ForeignCatalogs::maxRemotes * 2; ++remote) {
            for (int architecture = 0; architecture < ForeignCatalogs::maxArchitectures * 2; ++architecture) {
                write(u"%1/r%2/a%3/active/appstream.xml.gz"_s.arg(root).arg(remote, 3, 10, u'0').arg(architecture));
            }
        }
        // "odd" and "not-a-remote" sort before "r000": they take two of the places
        const qsizetype expected = qsizetype(ForeignCatalogs::maxRemotes - 1) * ForeignCatalogs::maxArchitectures;
        QCOMPARE(ForeignCatalogs::stamp({root}).count(u'\n'), expected);
    }

    void testRoots()
    {
        const QStringList roots = ForeignCatalogs::roots();
        QCOMPARE(roots.size(), 2);
        QVERIFY(roots.at(0).endsWith(u"/flatpak/appstream"_s) || !qEnvironmentVariableIsEmpty("FLATPAK_USER_DIR"));
        QVERIFY(QDir::isAbsolutePath(roots.at(0)));
        QCOMPARE(roots.at(1), u"/var/lib/flatpak/appstream"_s);
    }

    // Lot 14, point 6: where Flatpak keeps the installation of the user, from the environment
    // and not from QStandardPaths, which answers ~/.qttest/share in the test mode of Qt
    void testUserInstallation_data()
    {
        QTest::addColumn<QString>("flatpakUserDir");
        QTest::addColumn<QString>("xdgDataHome");
        QTest::addColumn<QString>("home");
        QTest::addColumn<QString>("expected");

        QTest::newRow("a plain session") << QString() << QString() << u"/home/me"_s << u"/home/me/.local/share/flatpak"_s;
        // The bench of tools/check-real.sh: XDG_DATA_HOME is build-check/real-home/data
        QTest::newRow("XDG_DATA_HOME set") << QString() << u"/b/real-home/data"_s << u"/b/real-home/home"_s << u"/b/real-home/data/flatpak"_s;
        QTest::newRow("FLATPAK_USER_DIR wins") << u"/srv/flatpak-user"_s << u"/b/data"_s << u"/home/me"_s << u"/srv/flatpak-user"_s;
        QTest::newRow("trailing slashes") << u"/srv/flatpak-user//"_s << QString() << u"/home/me"_s << u"/srv/flatpak-user"_s;
        // Bad input: relative values are not used
        QTest::newRow("relative XDG_DATA_HOME") << QString() << u"data"_s << u"/home/me"_s << u"/home/me/.local/share/flatpak"_s;
        QTest::newRow("relative FLATPAK_USER_DIR") << u"../elsewhere"_s << u"/b/data"_s << u"/home/me"_s << u"/b/data/flatpak"_s;
    }

    void testUserInstallation()
    {
        QFETCH(QString, flatpakUserDir);
        QFETCH(QString, xdgDataHome);
        QFETCH(QString, home);
        QFETCH(QString, expected);
        QCOMPARE(ForeignCatalogs::userInstallation(flatpakUserDir, xdgDataHome, home), expected);
    }
};

QTEST_GUILESS_MAIN(ForeignCatalogsTest)

#include "ForeignCatalogsTest.moc"
