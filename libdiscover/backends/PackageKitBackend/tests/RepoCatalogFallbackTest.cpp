/*
 *   SPDX-FileCopyrightText: 2026 Souk contributors
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include "RepoCatalogFallback.h"

#include <AppStreamQt/component.h>
#include <AppStreamQt/icon.h>
#include <AppStreamQt/pool.h>
#include <KCompressionDevice>
#include <KTar>

#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QTest>

using namespace Qt::StringLiterals;

/*
 * Reproduces what PackageKit leaves in /var/cache/PackageKit on Mageia 10 and
 * checks that it ends up as a catalog AppStream can load, package names and
 * icons included. Needs neither PackageKit nor a network connection.
 */
class RepoCatalogFallbackTest : public QObject
{
    Q_OBJECT

    QTemporaryDir m_dir;

    // The format of Mageia's catalog: AppStream 0.8. Its icon names are prefixed by their size
    // ("64x64/alpha.png"), current catalogs have the plain file name: pass both as @p icon.
    static QByteArray catalogXml(const QByteArray &id, const QByteArray &package, const QByteArray &icon)
    {
        return "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
               "<components origin=\"Mageia.Org\" version=\"0.8\">\n"
               "  <component type=\"desktop\">\n"
               "    <id>" + id + ".desktop</id>\n"
               "    <pkgname>" + package + "</pkgname>\n"
               "    <name>" + id + "</name>\n"
               "    <summary>An application for the test</summary>\n"
               "    <icon type=\"cached\" height=\"64\" width=\"64\">" + icon + "</icon>\n"
               "    <categories><category>Utility</category></categories>\n"
               "  </component>\n"
               "</components>\n";
    }

    static void writeGzip(const QString &path, const QByteArray &content)
    {
        KCompressionDevice device(path, KCompressionDevice::GZip);
        QVERIFY(device.open(QIODevice::WriteOnly));
        QCOMPARE(device.write(content), content.size());
        device.close();
    }

    // One repository as PackageKit's dnf5 backend stores it
    void addRepo(const QString &release,
                 const QString &repo,
                 const QByteArray &checksum,
                 const QByteArray &id,
                 const QByteArray &package,
                 const QByteArray &iconPrefix = "64x64/")
    {
        const QString repodata = cacheDir() + u'/' + release + u"/metadata/"_s + repo + u"/repodata"_s;
        QVERIFY(QDir().mkpath(repodata));
        writeGzip(repodata + u'/' + QString::fromLatin1(checksum) + u"-appstream.xml.gz"_s, catalogXml(id, package, iconPrefix + package + ".png"));
        writeGzip(repodata + u'/' + QString::fromLatin1(checksum) + u"-primary.xml.gz"_s, "<metadata/>");

        KTar icons(repodata + u'/' + QString::fromLatin1(checksum) + u"-appstream-icons.tar.gz"_s, u"application/gzip"_s);
        QVERIFY(icons.open(QIODevice::WriteOnly));
        QVERIFY(icons.writeFile(u"64x64/"_s + QString::fromLatin1(package) + u".png"_s, QByteArray("png of " + package)));
        // Must never leave the directory of the icons
        QVERIFY(icons.writeSymLink(u"64x64/link.png"_s, u"/etc/passwd"_s));
        QVERIFY(icons.close());
    }

    QString cacheDir() const
    {
        return m_dir.filePath(u"PackageKit"_s);
    }

    QString targetDir() const
    {
        return m_dir.filePath(u"target"_s);
    }

private Q_SLOTS:
    void initTestCase()
    {
        QVERIFY(m_dir.isValid());
        addRepo(u"10"_s, u"mageia-x86_64-6e632c9d"_s, "aaaa", "org.example.Alpha", "alpha");
        addRepo(u"10"_s, u"updates-x86_64-4587b522"_s, "bbbb", "org.example.Beta", "beta", QByteArray());
        // A repository without AppStream data, and the cache of another release
        QVERIFY(QDir().mkpath(cacheDir() + u"/10/metadata/nonfree-x86_64-00000000/repodata"_s));
        addRepo(u"9"_s, u"mageia-x86_64-6e632c9d"_s, "cccc", "org.example.Old", "old");
    }

    void testHasCatalog()
    {
        const QString dir = m_dir.filePath(u"swcatalog/xml"_s);
        QVERIFY(!RepoCatalogFallback::hasCatalog({dir}));
        // What Mageia 10 has: the directory, with nothing in it
        QVERIFY(QDir().mkpath(dir));
        QVERIFY(!RepoCatalogFallback::hasCatalog({m_dir.filePath(u"missing"_s), dir}));
        writeGzip(dir + u"/mageia.xml.gz"_s, catalogXml("org.example.Alpha", "alpha", "alpha.png"));
        QVERIFY(RepoCatalogFallback::hasCatalog({m_dir.filePath(u"missing"_s), dir}));
    }

    void testFind()
    {
        const auto catalogs = RepoCatalogFallback::find(cacheDir(), u"10"_s);
        QCOMPARE(catalogs.size(), 2);
        QCOMPARE(catalogs[0].repo, u"mageia-x86_64-6e632c9d"_s);
        QVERIFY(catalogs[0].xml.endsWith(u"/aaaa-appstream.xml.gz"_s));
        QVERIFY(catalogs[0].icons.endsWith(u"/aaaa-appstream-icons.tar.gz"_s));
        QCOMPARE(catalogs[1].repo, u"updates-x86_64-4587b522"_s);

        // Unknown release: the most recent cache is better than nothing
        QVERIFY(!RepoCatalogFallback::find(cacheDir(), u"cauldron"_s).isEmpty());
        QVERIFY(RepoCatalogFallback::find(m_dir.filePath(u"missing"_s), u"10"_s).isEmpty());
    }

    void testInstall()
    {
        const auto catalogs = RepoCatalogFallback::find(cacheDir(), u"10"_s);
        QVERIFY(RepoCatalogFallback::install(catalogs, targetDir()));

        const QDir xml(targetDir() + u"/xml"_s);
        QCOMPARE(xml.entryList(QDir::Files, QDir::Name), (QStringList{u"mageia-x86_64-6e632c9d.xml.gz"_s, u"updates-x86_64-4587b522.xml.gz"_s}));
        QCOMPARE(QFileInfo(xml.filePath(u"mageia-x86_64-6e632c9d.xml.gz"_s)).symLinkTarget(), catalogs[0].xml);

        // The icons of both repositories, in the directory named after the origin of the catalogs
        const QDir icons(targetDir() + u"/icons/Mageia.Org/64x64"_s);
        QCOMPARE(icons.entryList(QDir::Files, QDir::Name), (QStringList{u"alpha.png"_s, u"beta.png"_s}));
        // The link of the archive was not extracted
        QVERIFY(!QFileInfo(icons.filePath(u"link.png"_s)).isSymLink());

        // An archive is extracted once: starting again must not cost anything
        QVERIFY(QFile::remove(icons.filePath(u"alpha.png"_s)));
        QVERIFY(RepoCatalogFallback::install(catalogs, targetDir()));
        QVERIFY(!QFile::exists(icons.filePath(u"alpha.png"_s)));
        // Back to a complete directory for the next tests
        QVERIFY(QDir(targetDir()).removeRecursively());
        QVERIFY(RepoCatalogFallback::install(catalogs, targetDir()));
    }

    // The point of it all: AppStream finds the applications, with the package to install and the icon
    void testLoadedByAppStream()
    {
        QVERIFY(RepoCatalogFallback::install(RepoCatalogFallback::find(cacheDir(), u"10"_s), targetDir()));

        AppStream::Pool pool;
        pool.setFlags({});
        pool.setLoadStdDataLocations(false);
        pool.addExtraDataLocation(targetDir(), AppStream::Metadata::FormatStyleCatalog);
        QVERIFY2(pool.load(), qPrintable(pool.lastError()));

        const auto components = pool.componentsById(u"org.example.Alpha.desktop"_s).toList();
        QCOMPARE(components.size(), 1);
        QCOMPARE(components[0].packageNames(), QStringList{u"alpha"_s});
        // AppStream drops the icons it does not find on disk
        const auto icons = components[0].icons();
        QCOMPARE(icons.size(), 1);
        QCOMPARE(QFileInfo(icons[0].url().toLocalFile()).canonicalFilePath(),
                 QFileInfo(targetDir() + u"/icons/Mageia.Org/64x64/alpha.png"_s).canonicalFilePath());

        // Same thing with the icon named the current way
        const auto beta = pool.componentsById(u"org.example.Beta.desktop"_s).toList();
        QCOMPARE(beta.size(), 1);
        QCOMPARE(beta[0].icons().size(), 1);
        QCOMPARE(beta[0].icons()[0].url().toLocalFile(), targetDir() + u"/icons/Mageia.Org/64x64/beta.png"_s);

        QCOMPARE(pool.componentsById(u"org.example.Old.desktop"_s).size(), 0);
    }

    // PackageKit replaces the files when the repository changes: their name contains their checksum
    void testUpdateAndRemoval()
    {
        QVERIFY(RepoCatalogFallback::install(RepoCatalogFallback::find(cacheDir(), u"10"_s), targetDir()));

        QVERIFY(QDir(cacheDir() + u"/10/metadata/mageia-x86_64-6e632c9d"_s).removeRecursively());
        QVERIFY(QDir(cacheDir() + u"/10/metadata/updates-x86_64-4587b522"_s).removeRecursively());
        addRepo(u"10"_s, u"mageia-x86_64-6e632c9d"_s, "dddd", "org.example.Gamma", "gamma");

        const auto catalogs = RepoCatalogFallback::find(cacheDir(), u"10"_s);
        QCOMPARE(catalogs.size(), 1);
        QVERIFY(RepoCatalogFallback::install(catalogs, targetDir()));

        const QDir xml(targetDir() + u"/xml"_s);
        QCOMPARE(xml.entryList(QDir::Files | QDir::System), QStringList{u"mageia-x86_64-6e632c9d.xml.gz"_s});
        QCOMPARE(QFileInfo(xml.filePath(u"mageia-x86_64-6e632c9d.xml.gz"_s)).symLinkTarget(), catalogs[0].xml);
        QVERIFY(QFile::exists(targetDir() + u"/icons/Mageia.Org/64x64/gamma.png"_s));

        // No repository left: nothing to give to AppStream
        QVERIFY(QDir(cacheDir() + u"/10"_s).removeRecursively());
        QVERIFY(QDir(cacheDir() + u"/9"_s).removeRecursively());
        QVERIFY(!RepoCatalogFallback::install(RepoCatalogFallback::find(cacheDir(), u"10"_s), targetDir()));
        QVERIFY(xml.entryList(QDir::Files | QDir::System).isEmpty());
    }
};

QTEST_GUILESS_MAIN(RepoCatalogFallbackTest)

#include "RepoCatalogFallbackTest.moc"
