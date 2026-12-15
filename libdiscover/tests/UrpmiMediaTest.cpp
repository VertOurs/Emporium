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

    // Lot 12. A medium written with its address instead of a mirror list: the urpmi.cfg of the
    // mageia:10 image (read on 2026-12-14), where Nonfree and Tainted are ignored; the same with
    // the two Nonfree media turned on.
    void testMediaWithAnAddress()
    {
        const QByteArray image =
            "{\n}\n\n"
            "Core\\ Release\\ (mageia-101) https://distrib-coffee.ipsl.jussieu.fr/pub/linux/Mageia/distrib/10/x86_64/media/core/release {\n  key-ids: "
            "80420f66\n}\n\n"
            "Nonfree\\ Release\\ (mageia-1011) https://distrib-coffee.ipsl.jussieu.fr/pub/linux/Mageia/distrib/10/x86_64/media/nonfree/release {\n  "
            "ignore\n}\n\n"
            "Nonfree\\ Updates\\ (mageia-1013) https://distrib-coffee.ipsl.jussieu.fr/pub/linux/Mageia/distrib/10/x86_64/media/nonfree/updates {\n  ignore\n  "
            "update\n}\n\n"
            "Nonfree\\ 32bit\\ Release\\ (mageia-1036) https://distrib-coffee.ipsl.jussieu.fr/pub/linux/Mageia/distrib/10/i686/media/nonfree/release {\n  "
            "ignore\n}\n";
        QVERIFY(UrpmiMedia::activeRepositories(image, u"x86_64"_s).isEmpty());

        QByteArray on = image;
        on.replace("media/nonfree/release {\n  ignore\n}", "media/nonfree/release {\n}");
        on.replace("media/nonfree/updates {\n  ignore\n", "media/nonfree/updates {\n");
        const QList<Repository> expected{
            {u"mageia-x86_64-nonfree"_s, u"nonfree"_s},
            {u"updates-x86_64-nonfree"_s, u"nonfree"_s},
        };
        // the 32-bit medium, turned on by the same replacement, does not count
        QCOMPARE(UrpmiMedia::activeRepositories(on, u"x86_64"_s), expected);
        // debug, testing and backports media have another address
        const QByteArray others =
            "A https://m.example/distrib/10/x86_64/media/debug/nonfree/release {\n}\n"
            "B https://m.example/distrib/10/x86_64/media/nonfree/updates_testing {\n}\n"
            "C https://m.example/distrib/10/x86_64/media/nonfree/backports {\n}\n"
            "D https://m.example/x86_64/media/nonfree/release/../../../../etc {\n}\n";
        QVERIFY(UrpmiMedia::activeRepositories(others, u"x86_64"_s).isEmpty());
    }

    // Lot 12, owner's VM of 2026-12-12: "urpmi uses no Tainted or Nonfree medium" was logged
    // while "Nonfree Release (Installer)" existed. The media of the installation disc do not
    // count (urpmi never updates them) but the log names them. The address below follows the
    // format urpm/cfg.pm reads and the cdrom: scheme urpm::is_cdrom_url() tests; the file of
    // that VM was not read.
    void testInstallerMedia()
    {
        const QByteArray config =
            "{\n}\n"
            "Core\\ Release\\ (Installer) cdrom://x86_64/media/core/release {\n  key-ids: 80420f66\n}\n"
            "Nonfree\\ Release\\ (Installer) cdrom://x86_64/media/nonfree/release {\n  key-ids: 80420f66\n}\n";
        const auto scanned = UrpmiMedia::scan(config, u"x86_64"_s);
        QVERIFY(scanned.repositories.isEmpty());
        QCOMPARE(scanned.installerMedia, QStringList{u"Nonfree Release (Installer)"_s});
        const QString line = UrpmiMedia::nothingToAlign(scanned);
        QVERIFY2(line.contains(u"no online Tainted or Nonfree medium"_s), qPrintable(line));
        QVERIFY2(line.contains(u"Nonfree Release (Installer)"_s), qPrintable(line));

        // An ISO image or a "static" medium is not updated either
        const QByteArray iso = "Nonfree\\ ISO /mnt/iso/x86_64/media/nonfree/release {\n  static\n}\n";
        QVERIFY(UrpmiMedia::scan(iso, u"x86_64"_s).repositories.isEmpty());
        QCOMPARE(UrpmiMedia::scan(iso, u"x86_64"_s).installerMedia.size(), 1);

        // Ignored, the medium of the installer is not even named (the owner's own machine, 8 Dec.)
        QFile file(QStringLiteral(URPMI_CFG));
        QVERIFY(file.open(QIODevice::ReadOnly));
        QVERIFY(UrpmiMedia::scan(file.readAll(), u"x86_64"_s).installerMedia.isEmpty());
        // and without any, the line says nothing about them
        QCOMPARE(UrpmiMedia::nothingToAlign({}), u"urpmi uses no online Tainted or Nonfree medium"_s);
    }

    void testBadNames()
    {
        // A very long name is cut, and at most a few names are kept for the log
        QByteArray config;
        for (int i = 0; i < 50; ++i) {
            config += QByteArray(300, 'N') + QByteArray::number(i) + " cdrom://x86_64/media/nonfree/release {\n}\n";
        }
        const auto scanned = UrpmiMedia::scan(config, u"x86_64"_s);
        QVERIFY(scanned.installerMedia.size() <= UrpmiMedia::maxNamesKept);
        for (const QString &name : scanned.installerMedia) {
            QVERIFY(name.size() <= UrpmiMedia::maxNameLength);
        }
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
