/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QTest>

#include "../EmporiumPrefix.h"

using namespace Qt::StringLiterals;

/**
 * EmporiumPrefix.h (lot 15): Emporium installed in a prefix of its own finds
 * its plugins, catalogues and data files there, ahead of the files of the
 * same names of the package "discover" under /usr.
 */
class EmporiumPrefixTest : public QObject
{
    Q_OBJECT

    static void write(const QString &path)
    {
        QVERIFY(QDir().mkpath(QFileInfo(path).path()));
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write("x");
    }

private Q_SLOTS:
    void initTestCase()
    {
        // The data directory of the user becomes ~/.qttest/share
        QStandardPaths::setTestModeEnabled(true);
    }

    void testLocateData()
    {
        QTemporaryDir own;
        QTemporaryDir system;
        QVERIFY(own.isValid() && system.isValid());
        qputenv("XDG_DATA_DIRS", QFile::encodeName(system.path()));
        const QString name = u"libdiscover/categories/emporium-prefix-test.xml"_s;
        const QString ofUser = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u'/' + name;
        QFile::remove(ofUser);

        // Nowhere: empty, as QStandardPaths::locate()
        QCOMPARE(EmporiumPrefix::locateData(name, own.path()), QString());
        // Only in a directory of the system, as the file of the package "discover" is: found there
        write(system.filePath(name));
        QCOMPARE(EmporiumPrefix::locateData(name, own.path()), system.filePath(name));
        // In the prefix of Emporium too: that one, not the one of the system
        write(own.filePath(name));
        QCOMPARE(EmporiumPrefix::locateData(name, own.path()), own.filePath(name));
        // A copy of the user replaces both (discover/data/selection-mageia.txt says so)
        write(ofUser);
        QCOMPARE(EmporiumPrefix::locateData(name, own.path()), ofUser);
        QVERIFY(QFile::remove(ofUser));
        QCOMPARE(EmporiumPrefix::locateData(name, own.path()), own.filePath(name));

        // Bad input: an empty name, a name that goes nowhere, a prefix that does not exist
        QCOMPARE(EmporiumPrefix::locateData(QString(), u"/nonexistent/emporium-prefix-test"_s), QString());
        QCOMPARE(EmporiumPrefix::locateData(u"emporium-prefix-test/none"_s, own.path()), QString());
        QCOMPARE(EmporiumPrefix::locateData(name, u"/nonexistent/emporium-prefix-test"_s), system.filePath(name));
        QCOMPARE(EmporiumPrefix::locateData(name, QString()), system.filePath(name));
    }

    void testUseOwnDirectories()
    {
        const QString plugins = QStringLiteral(EMPORIUM_PLUGIN_DIR);
        QVERIFY(!plugins.isEmpty());
        QVERIFY(QDir::isAbsolutePath(plugins));
        QVERIFY(QDir::isAbsolutePath(QStringLiteral(EMPORIUM_DATA_DIR)));
        QVERIFY(QDir::isAbsolutePath(QStringLiteral(EMPORIUM_LOCALE_DIR)));

        EmporiumPrefix::useOwnDirectories();
        const QStringList paths = QCoreApplication::libraryPaths();
        // Qt takes a directory that exists, in its canonical form, and no other
        // (QCoreApplication::addLibraryPath()); before the first install there is none
        const QString canonical = QDir(plugins).canonicalPath();
        if (canonical.isEmpty()) {
            QVERIFY2(!paths.contains(plugins), qPrintable(paths.join(u' ')));
        } else {
            // First: QPluginLoader takes "discover/<name>" from the first directory that has it
            QCOMPARE(paths.constFirst(), canonical);
        }
    }
};

QTEST_GUILESS_MAIN(EmporiumPrefixTest)

#include "EmporiumPrefixTest.moc"
