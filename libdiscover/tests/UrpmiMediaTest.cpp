/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QFile>
#include <QTest>

#include "../backends/PackageKitBackend/UrpmiMedia.h"

using namespace Qt::StringLiterals;

/**
 * Reading /etc/urpmi/urpmi.cfg (UrpmiMedia.h). The data file reproduces the
 * media of the owner's Mageia 10 machine on 2026-12-08: Tainted and Nonfree Release and
 * Updates on, every other Tainted and Nonfree medium off except Tainted
 * Backports Testing Debug.
 */
class UrpmiMediaTest : public QObject
{
    Q_OBJECT

    using Repository = UrpmiMedia::Repository;

private Q_SLOTS:
    void testRealFile()
    {
        QFile file(QStringLiteral(URPMI_CFG));
        QVERIFY(file.open(QIODevice::ReadOnly));
        const auto found = UrpmiMedia::activeRepositories(file.readAll(), u"x86_64"_s);
        const QList<Repository> expected{
            {u"mageia-x86_64-nonfree"_s, u"nonfree"_s},
            {u"updates-x86_64-nonfree"_s, u"nonfree"_s},
            {u"mageia-x86_64-tainted"_s, u"tainted"_s},
            {u"updates-x86_64-tainted"_s, u"tainted"_s},
        };
        QCOMPARE(found, expected);
    }

    void testIgnoredAndOtherMedia()
    {
        const QByteArray config =
            "{\n}\n"
            "Tainted\\ Updates\\ (x)  {\n  ignore\n  with-dir: media/tainted/updates\n}\n"
            "Tainted\\ Backports\\ (x)  {\n  with-dir: media/tainted/backports\n}\n"
            "Debug  {\n  with-dir: media/debug/tainted/release\n}\n"
            "Core\\ 32bit  {\n  with-dir: media/../../i686/media/nonfree/updates\n}\n"
            "Core\\ Release  {\n  with-dir: media/core/release\n}\n";
        QVERIFY(UrpmiMedia::activeRepositories(config, u"x86_64"_s).isEmpty());
    }

    void testBadInput()
    {
        QVERIFY(UrpmiMedia::activeRepositories({}, u"x86_64"_s).isEmpty());
        QVERIFY(UrpmiMedia::activeRepositories("not a config at all \xff\xfe", u"x86_64"_s).isEmpty());
        // a block never closed counts for nothing
        QVERIFY(UrpmiMedia::activeRepositories("A {\n with-dir: media/tainted/release\n", u"x86_64"_s).isEmpty());
        // the same medium twice is listed once
        const QByteArray twice = "A {\nwith-dir: media/tainted/release\n}\nB {\nwith-dir: media/tainted/release\n}\n";
        QCOMPARE(UrpmiMedia::activeRepositories(twice, u"x86_64"_s).size(), 1);
        // an architecture that would make a strange repository name
        QVERIFY(UrpmiMedia::activeRepositories(twice, u"x86_64; rm -rf"_s).isEmpty());
        QVERIFY(UrpmiMedia::activeRepositories(twice, QString()).isEmpty());
        // too large: not read at all
        QByteArray huge(UrpmiMedia::maxFileSize + 1, ' ');
        huge.prepend(twice);
        QVERIFY(UrpmiMedia::activeRepositories(huge, u"x86_64"_s).isEmpty());
        // too many media: the ones past the limit are not read
        QByteArray many;
        for (int i = 0; i < UrpmiMedia::maxMedia; ++i) {
            many += "M {\n}\n";
        }
        many += twice;
        QVERIFY(UrpmiMedia::activeRepositories(many, u"x86_64"_s).isEmpty());
    }
};

QTEST_GUILESS_MAIN(UrpmiMediaTest)

#include "UrpmiMediaTest.moc"
