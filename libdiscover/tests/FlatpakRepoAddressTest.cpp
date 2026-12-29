/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QFile>
#include <QTemporaryDir>
#include <QTest>

#include <unistd.h>

#include "../backends/FlatpakBackend/FlatpakRepoAddress.h"

using namespace Qt::StringLiterals;
using FlatpakRepoAddress::Verdict;

/**
 * FlatpakRepoAddress.h (lot 22, part A4): the addresses "Add Source…" gives to
 * the Flatpak backend. A web address, or a file that can be read; anything
 * else is refused before the dialog closes.
 */
class FlatpakRepoAddressTest : public QObject
{
    Q_OBJECT

    QTemporaryDir m_dir;

    QString path(const QString &name) const
    {
        return m_dir.filePath(name);
    }

    static QString fileAddress(const QString &path)
    {
        return QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded);
    }

private Q_SLOTS:
    void initTestCase()
    {
        QVERIFY(m_dir.isValid());
        for (const QString &name : {u"a.flatpakrepo"_s, u"my repo.flatpakrepo"_s, u"secret.flatpakrepo"_s}) {
            QFile file(path(name));
            QVERIFY(file.open(QIODevice::WriteOnly));
            file.write("[Flatpak Repo]\nUrl=https://example.org/repo/\n");
        }
        QVERIFY(QFile::setPermissions(path(u"secret.flatpakrepo"_s), QFileDevice::Permissions()));
        QVERIFY(QDir(m_dir.path()).mkdir(u"directory.flatpakrepo"_s));
    }

    void cleanupTestCase()
    {
        QFile::setPermissions(path(u"secret.flatpakrepo"_s), QFileDevice::ReadOwner | QFileDevice::WriteOwner);
    }

    void testWebAddresses_data()
    {
        QTest::addColumn<QString>("address");
        QTest::addColumn<Verdict>("verdict");
        QTest::newRow("Flathub") << u"https://dl.flathub.org/repo/flathub.flatpakrepo"_s << Verdict::Usable;
        QTest::newRow("http") << u"http://example.org/a.flatpakrepo"_s << Verdict::Usable;
        QTest::newRow("upper case scheme") << u"HTTPS://Example.org/a.flatpakrepo"_s << Verdict::Usable;
        QTest::newRow("a port and a query") << u"https://example.org:8443/a.flatpakrepo?x=1"_s << Verdict::Usable;
        QTest::newRow("a host alone") << u"https://example.org"_s << Verdict::Usable;
        // What the owner's acceptance tests typed, and what a keyboard types by mistake
        QTest::newRow("a word") << u"abc"_s << Verdict::NotAnAddress;
        QTest::newRow("a name of a remote") << u"flathub"_s << Verdict::NotAnAddress;
        QTest::newRow("no scheme") << u"example.org/a.flatpakrepo"_s << Verdict::NotAnAddress;
        QTest::newRow("a path from the home directory") << u"~/a.flatpakrepo"_s << Verdict::NotAnAddress;
        QTest::newRow("a relative path") << u"a.flatpakrepo"_s << Verdict::NotAnAddress;
        QTest::newRow("https without a host") << u"https://"_s << Verdict::NotAnAddress;
        QTest::newRow("https with a path only") << u"https:///a.flatpakrepo"_s << Verdict::NotAnAddress;
        // Other schemes
        QTest::newRow("ftp") << u"ftp://example.org/a.flatpakrepo"_s << Verdict::NotAnAddress;
        QTest::newRow("flatpak+https") << u"flatpak+https://example.org/a.flatpakrepo"_s << Verdict::NotAnAddress;
        QTest::newRow("javascript") << u"javascript:alert(1)"_s << Verdict::NotAnAddress;
        QTest::newRow("data") << u"data:text/plain,[Flatpak Repo]"_s << Verdict::NotAnAddress;
        QTest::newRow("mailto") << u"mailto:someone@example.org"_s << Verdict::NotAnAddress;
        // Bad input
        QTest::newRow("empty") << QString() << Verdict::Empty;
        QTest::newRow("blanks") << u" \t\n "_s << Verdict::Empty;
        QTest::newRow("not an address at all") << u"https://exa mple.org/%zz"_s << Verdict::NotAnAddress;
        QTest::newRow("the longest") << (u"https://example.org/"_s + QString(FlatpakRepoAddress::MaximumLength - 20, u'a')) << Verdict::Usable;
        QTest::newRow("too long") << (u"https://example.org/"_s + QString(FlatpakRepoAddress::MaximumLength - 19, u'a')) << Verdict::TooLong;
        QTest::newRow("far too long") << QString(1'000'000, u'/') << Verdict::TooLong;
        QTest::newRow("a control character") << u"https://example.org/\u0000a"_s << Verdict::Usable;
    }

    void testWebAddresses()
    {
        QFETCH(QString, address);
        QFETCH(Verdict, verdict);
        QCOMPARE(FlatpakRepoAddress::check(address), verdict);
        QCOMPARE(FlatpakRepoAddress::usable(address), verdict == Verdict::Usable);
    }

    void testFiles()
    {
        using FlatpakRepoAddress::check;
        QCOMPARE(check(fileAddress(path(u"a.flatpakrepo"_s))), Verdict::Usable);
        // As SoukAddFlatpakRepoDialog.qml writes a path: each part encoded
        QCOMPARE(check(u"file://"_s + m_dir.path() + u"/my%20repo.flatpakrepo"_s), Verdict::Usable);
        QCOMPARE(check(u"FILE://"_s + path(u"a.flatpakrepo"_s)), Verdict::Usable);
        // What the owner typed on 28 Dec. 2026: the page then said "Adding…" for three minutes
        QCOMPARE(check(u"file:///nowhere/a.flatpakrepo"_s), Verdict::FileMissing);
        QCOMPARE(check(fileAddress(path(u"missing.flatpakrepo"_s))), Verdict::FileMissing);
        QCOMPARE(check(u"file://"_s), Verdict::FileMissing);
        QCOMPARE(check(u"file:"_s), Verdict::FileMissing);
        // A file on another machine is not a local file that exists
        QCOMPARE(check(u"file://elsewhere"_s + path(u"a.flatpakrepo"_s)), Verdict::FileMissing);
        QCOMPARE(check(fileAddress(path(u"directory.flatpakrepo"_s))), Verdict::NotAFile);
        QCOMPARE(check(fileAddress(m_dir.path())), Verdict::NotAFile);
        QVERIFY(!FlatpakRepoAddress::usable(u"file:///nowhere/a.flatpakrepo"_s));
        QVERIFY(!FlatpakRepoAddress::usable(fileAddress(path(u"directory.flatpakrepo"_s))));
        QVERIFY(FlatpakRepoAddress::usable(fileAddress(path(u"a.flatpakrepo"_s))));
    }

    void testFileThatCannotBeRead()
    {
        if (geteuid() == 0) {
            QSKIP("the administrator can read every file");
        }
        QCOMPARE(FlatpakRepoAddress::check(fileAddress(path(u"secret.flatpakrepo"_s))), Verdict::FileUnreadable);
        QVERIFY(!FlatpakRepoAddress::usable(fileAddress(path(u"secret.flatpakrepo"_s))));
    }
};

QTEST_GUILESS_MAIN(FlatpakRepoAddressTest)

#include "FlatpakRepoAddressTest.moc"
