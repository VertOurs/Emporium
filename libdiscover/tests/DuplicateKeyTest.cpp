/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QFile>
#include <QTest>

#include <resources/PreferredDuplicate.h>
#include <resources/ResourcesProxyModel.h>

#include "../backends/PackageKitBackend/PackageAliases.h"

using namespace Qt::StringLiterals;

// What PackageAliases::adopt() reads of an AppStream component
struct FakeComponent {
    QString m_id;
    QStringList m_packages;
    QString id() const
    {
        return m_id;
    }
    QStringList packageNames() const
    {
        return m_packages;
    }
};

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
        QCOMPARE(ResourcesProxyModel::sameApplicationIds(u"org.gnome.Shotwell"_s, pairs),
                 (QStringList{u"org.gnome.shotwell"_s, u"org.gnome.shotwell.desktop"_s}));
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

    // An application the distribution packages without AppStream metadata: the Firefox of Mageia 10
    // (package "firefox", firefox.desktop, no metainfo file) and the one of Flathub
    // (org.mozilla.firefox). See PackageAliases.h.
    void testPackageAliases()
    {
        const auto pairs = ResourcesProxyModel::parseSameApplications("org.mozilla.firefox = package:firefox\npinta.desktop = com.github.PintaProject.Pinta\n");
        // What the page of the Flathub application asks every backend for
        const QStringList asked = ResourcesProxyModel::sameApplicationIds(u"org.mozilla.firefox"_s, pairs);
        QVERIFY(asked.contains(u"org.mozilla.firefox"_s));
        QCOMPARE(PackageAliases::packageNames(asked), QStringList{u"firefox"_s});
        // An application without such a line names no package
        QVERIFY(PackageAliases::packageNames(ResourcesProxyModel::sameApplicationIds(u"pinta.desktop"_s, pairs)).isEmpty());
        QVERIFY(PackageAliases::packageNames({u"org.mozilla.firefox"_s, u"firefox.desktop"_s, u"firefox"_s}).isEmpty());

        // The shipped file has the line, and the usual pairs still work next to it
        QFile file(QStringLiteral(SAME_APPLICATIONS_FILE));
        QVERIFY(file.open(QIODevice::ReadOnly));
        const auto shipped = ResourcesProxyModel::parseSameApplications(file.readAll());
        QCOMPARE(PackageAliases::packageNames(ResourcesProxyModel::sameApplicationIds(u"org.mozilla.firefox"_s, shipped)), QStringList{u"firefox"_s});
        QCOMPARE(PackageAliases::packageNames(ResourcesProxyModel::sameApplicationIds(u"org.mozilla.Thunderbird"_s, shipped)), QStringList{u"thunderbird"_s});
        QVERIFY(ResourcesProxyModel::duplicateKey(u"org.mozilla.firefox"_s, shipped)
                != ResourcesProxyModel::duplicateKey(u"org.mozilla.Thunderbird"_s, shipped));
    }

    // Lot 12: kcolorchooser installed as an RPM on Mageia 10 only showed as a Flatpak (owner,
    // 2026-12-12). Identifiers read in mageia:10 on 2026-12-14: the metainfo file of the RPM
    // (kcolorchooser-25.12.1-1.mga10, /usr/share/metainfo/org.kde.kcolorchooser.appdata.xml) and
    // the catalog of Flathub both say "org.kde.kcolorchooser.desktop". The two were never compared:
    // the RPM was not known as an application at all (InstalledMetainfoPolicy.h).
    void testKColorChooserIsOneApplication()
    {
        QFile file(QStringLiteral(SAME_APPLICATIONS_FILE));
        QVERIFY(file.open(QIODevice::ReadOnly));
        const auto shipped = ResourcesProxyModel::parseSameApplications(file.readAll());
        const QString mageia = ResourcesProxyModel::duplicateKey(u"org.kde.kcolorchooser.desktop"_s, shipped);
        const QString flathub = ResourcesProxyModel::duplicateKey(u"org.kde.kcolorchooser.desktop"_s, shipped);
        QCOMPARE(mageia, flathub);
        QCOMPARE(mageia, u"org.kde.kcolorchooser"_s);
        // What the page asks every backend for includes the spelling of the metainfo file
        QVERIFY(ResourcesProxyModel::sameApplicationIds(u"org.kde.kcolorchooser"_s, shipped).contains(u"org.kde.kcolorchooser.desktop"_s));
    }

    // Lot 12, owner's rule: the source that is installed is offered first (PreferredDuplicate.h)
    void testInstalledSourceFirst_data()
    {
        QTest::addColumn<bool>("candidateInstalled");
        QTest::addColumn<bool>("shownInstalled");
        QTest::addColumn<bool>("candidatePreferred");
        QTest::addColumn<bool>("sameSource");
        QTest::addColumn<bool>("replaces");

        // kcolorchooser: the RPM is installed, the list shows the Flathub one (preferred source)
        QTest::newRow("installed RPM against Flathub shown") << true << false << false << false << true;
        // the other order of arrival: the RPM is shown, Flathub comes after
        QTest::newRow("Flathub against installed RPM shown") << false << true << true << false << false;
        // neither is installed: the preferred source, as before
        QTest::newRow("preferred, none installed") << false << false << true << false << true;
        QTest::newRow("not preferred, none installed") << false << false << false << false << false;
        // both installed: the preferred source
        QTest::newRow("preferred, both installed") << true << true << true << false << true;
        QTest::newRow("not preferred, both installed") << true << true << false << false << false;
        // the same source twice changes nothing
        QTest::newRow("same source") << false << false << true << true << false;
    }

    void testInstalledSourceFirst()
    {
        QFETCH(bool, candidateInstalled);
        QFETCH(bool, shownInstalled);
        QFETCH(bool, candidatePreferred);
        QFETCH(bool, sameSource);
        QFETCH(bool, replaces);
        QCOMPARE(PreferredDuplicate::replaces(candidateInstalled, shownInstalled, candidatePreferred, sameSource), replaces);
    }

    // Lot 14, point 3: when a list asks the preferred source about one of its rows
    void testAsksPreferredSource_data()
    {
        QTest::addColumn<bool>("everySource");
        QTest::addColumn<bool>("hasPreferred");
        QTest::addColumn<bool>("fromPreferred");
        QTest::addColumn<bool>("installed");
        QTest::addColumn<bool>("hasIdentifier");
        QTest::addColumn<bool>("asks");

        // 0 A.D. found by the word "jeu": the entry of Mageia, not installed, Flatpak preferred
        QTest::newRow("entry of the other source, not installed") << false << true << false << false << true << true;
        QTest::newRow("entry of the preferred source") << false << true << true << false << true << false;
        // lot 12: an installed source is shown first, whatever the preferred one
        QTest::newRow("installed entry of the other source") << false << true << false << true << true << false;
        // a plain package has no identifier to ask about
        QTest::newRow("no identifier") << false << true << false << false << false << false;
        // the list of every source of one application (its page) shows them all
        QTest::newRow("a list of every source") << true << true << false << false << true << false;
        QTest::newRow("no preferred source") << false << false << false << false << true << false;
    }

    void testAsksPreferredSource()
    {
        QFETCH(bool, everySource);
        QFETCH(bool, hasPreferred);
        QFETCH(bool, fromPreferred);
        QFETCH(bool, installed);
        QFETCH(bool, hasIdentifier);
        QFETCH(bool, asks);
        QCOMPARE(PreferredDuplicate::asksPreferredSource(everySource, hasPreferred, fromPreferred, installed, hasIdentifier), asks);
    }

    // Lot 14, point 3: the answer of the preferred source is only taken when it is the same
    // application. The identifiers are those of the catalogs of Mageia 10 and of Flathub
    // (mageia:10 container, 2026-12-16).
    // Lot 19: the page a link opens does not depend on which source answered first
    void testPreferredSourceFirstWhateverTheOrder()
    {
        const auto fromFlathub = [](const QString &answer) {
            return answer.startsWith("flathub"_L1);
        };
        const QStringList wanted{u"flathub user"_s, u"flathub system"_s, u"mageia"_s, u"firmware"_s};
        // Flatpak answers first (Discover 6.5), last, or between two others (Discover 6.6)
        QCOMPARE(PreferredDuplicate::firstWhere(QStringList{u"flathub user"_s, u"flathub system"_s, u"mageia"_s, u"firmware"_s}, fromFlathub), wanted);
        QCOMPARE(PreferredDuplicate::firstWhere(QStringList{u"mageia"_s, u"firmware"_s, u"flathub user"_s, u"flathub system"_s}, fromFlathub), wanted);
        QCOMPARE(PreferredDuplicate::firstWhere(QStringList{u"mageia"_s, u"flathub user"_s, u"firmware"_s, u"flathub system"_s}, fromFlathub), wanted);
        // The preferred source has no answer, or there is none at all: nothing moves
        QCOMPARE(PreferredDuplicate::firstWhere(QStringList{u"mageia"_s, u"firmware"_s}, fromFlathub), (QStringList{u"mageia"_s, u"firmware"_s}));
        QVERIFY(PreferredDuplicate::firstWhere(QStringList(), fromFlathub).isEmpty());
        QVERIFY(PreferredDuplicate::preferredFirst({}, nullptr).isEmpty());
    }

    void testSameApplicationWithRealIdentifiers()
    {
        QFile file(QStringLiteral(SAME_APPLICATIONS_FILE));
        QVERIFY(file.open(QIODevice::ReadOnly));
        const auto shipped = ResourcesProxyModel::parseSameApplications(file.readAll());
        const auto key = [&shipped](const QString &id) {
            return ResourcesProxyModel::duplicateKey(id, shipped);
        };
        const auto keys = [&key](const QStringList &ids) {
            QStringList all;
            for (const QString &id : ids) {
                all += key(id);
            }
            return all;
        };

        // 0 A.D.: one identifier for both
        QVERIFY(PreferredDuplicate::sameApplication(key(u"com.play0ad.zeroad"_s), {}, key(u"com.play0ad.zeroad"_s), {}));
        // Aisleriot: Flathub provides the identifier of Mageia; asked from either side
        QVERIFY(PreferredDuplicate::sameApplication(key(u"sol.desktop"_s), {}, key(u"org.gnome.Aisleriot"_s), keys({u"sol.desktop"_s})));
        QVERIFY(PreferredDuplicate::sameApplication(key(u"org.gnome.Aisleriot"_s), keys({u"sol.desktop"_s}), key(u"sol.desktop"_s), {}));
        // Solarus Launcher: Mageia provides its own identifier with ".desktop", Flathub both
        QVERIFY(PreferredDuplicate::sameApplication(key(u"org.solarus-games.solarus-launcher"_s),
                                                    keys({u"org.solarus-games.solarus-launcher.desktop"_s}),
                                                    key(u"org.solarus_games.solarus.Launcher"_s),
                                                    keys({u"org.solarus-games.solarus-launcher.desktop"_s, u"org.solarus-games.solarus-launcher"_s})));
        // Pinta: a pair of the shipped table, nothing provided
        QVERIFY(PreferredDuplicate::sameApplication(key(u"pinta.desktop"_s), {}, key(u"com.github.PintaProject.Pinta"_s), {}));
        // Not the same application: an answer about something else is left out
        QVERIFY(!PreferredDuplicate::sameApplication(key(u"com.play0ad.zeroad"_s), {}, key(u"org.gnome.Aisleriot"_s), keys({u"sol.desktop"_s})));
        QVERIFY(!PreferredDuplicate::sameApplication(key(u"org.nongnu.auralquiz"_s), {}, key(u"org.kde.kmines"_s), {}));
        // Bad input: no identifier on one side is never "the same"
        QVERIFY(!PreferredDuplicate::sameApplication(QString(), {}, QString(), {}));
        QVERIFY(!PreferredDuplicate::sameApplication(QString(), {QString()}, key(u"sol.desktop"_s), {QString()}));
    }

    // Lot 14, point 3: a row is asked about once, and a list asks a bounded number of times
    void testQuestionsAreBounded()
    {
        PreferredDuplicate::Questions questions;
        QList<int> rows(PreferredDuplicate::Questions::MaximumQuestions + 10);
        QVERIFY(questions.take(&rows[0]));
        QVERIFY(!questions.take(&rows[0]));
        QVERIFY(!questions.full());
        qsizetype taken = 1;
        for (qsizetype row = 1; row < rows.size(); ++row) {
            if (questions.take(&rows[row])) {
                ++taken;
            }
        }
        QCOMPARE(taken, PreferredDuplicate::Questions::MaximumQuestions);
        QVERIFY(questions.full());
        // The log says so once
        QVERIFY(questions.saysFull());
        QVERIFY(!questions.saysFull());
        // A new question of the list: the count starts again
        questions.reset();
        QVERIFY(!questions.full());
        QVERIFY(!questions.saysFull());
        QVERIFY(questions.take(&rows[0]));
    }

    // Lot 12: the icon of a package without AppStream metadata (the cards of the selection)
    void testPackageIcon()
    {
        const auto themeOfMageia = [](const QString &name) {
            // firefox installed: /usr/share/icons/hicolor/48x48/apps/firefox.png
            return name == u"firefox"_s;
        };
        QCOMPARE(PackageAliases::iconName(u"firefox"_s, themeOfMageia), u"firefox"_s);
        // thunderbird is not installed and no theme has its icon: the generic one
        QCOMPARE(PackageAliases::iconName(u"thunderbird"_s, themeOfMageia), u"applications-other"_s);
        // Never asked to the theme: a path, a blank, nothing
        const auto anything = [](const QString &) {
            return true;
        };
        QCOMPARE(PackageAliases::iconName(u"/usr/share/icons/x.png"_s, anything), u"applications-other"_s);
        QCOMPARE(PackageAliases::iconName(u"../x"_s, anything), u"applications-other"_s);
        QCOMPARE(PackageAliases::iconName(u"a b"_s, anything), u"applications-other"_s);
        QCOMPARE(PackageAliases::iconName(QString(), anything), u"applications-other"_s);
        QCOMPARE(PackageAliases::iconName(QString(PackageAliases::maxNameLength + 1, u'a'), anything), u"applications-other"_s);
    }

    // Lot 13 (owner's acceptance test of 2026-12-15): Firefox had two pages, "Firefox" from
    // Flathub and "firefox", the bare package of Mageia. Identifiers read in mageia:10 on
    // 2026-12-15: firefox-153.8.0-1.mga10 provides "application(firefox.desktop)" and no
    // metainfo; the catalog of Flathub has org.mozilla.firefox, a Flatpak bundle without a
    // package. See PackageAliases::adopt().
    void testFirefoxGetsThePackageOfMageia()
    {
        QFile file(QStringLiteral(SAME_APPLICATIONS_FILE));
        QVERIFY(file.open(QIODevice::ReadOnly));
        const auto shipped = ResourcesProxyModel::parseSameApplications(file.readAll());
        const auto sameIds = [&shipped](const QString &id) {
            return ResourcesProxyModel::sameApplicationIds(id, shipped);
        };
        // The pool of the PackageKit backend with Flathub added: the catalog of Mageia and the
        // one of Flathub
        const QList<FakeComponent> pool{
            {u"org.mozilla.firefox"_s, {}}, // Flathub only: the RPM has no metadata
            {u"org.kde.kcolorchooser"_s, {u"kcolorchooser"_s}}, // Mageia
            {u"org.kde.kcolorchooser"_s, {}}, // Flathub
            {u"com.github.PintaProject.Pinta"_s, {}}, // Flathub; Mageia has pinta.desktop
            {u"pinta.desktop"_s, {u"pinta"_s}},
            {u"org.gnome.Shotwell"_s, {}}, // Flathub, no line with a package in the table
        };
        // What lot 12 found for an installed metainfo file stays
        QHash<QString, QString> table{{u"org.example.installed"_s, u"example"_s}};
        QCOMPARE(PackageAliases::adopt(pool, table, sameIds), 1);
        QCOMPARE(table.value(u"org.mozilla.firefox"_s), u"firefox"_s);
        QCOMPARE(table.size(), 2);
        QCOMPARE(table.value(u"org.example.installed"_s), u"example"_s);
        // Asked again (the pool is loaded again): nothing new
        QCOMPARE(PackageAliases::adopt(pool, table, sameIds), 0);
        QCOMPARE(table.size(), 2);

        // Without Flathub nothing describes Firefox: nothing to adopt
        QHash<QString, QString> withoutFlathub;
        QCOMPARE(PackageAliases::adopt(QList<FakeComponent>{{u"org.kde.kcolorchooser"_s, {u"kcolorchooser"_s}}}, withoutFlathub, sameIds), 0);
        QVERIFY(withoutFlathub.isEmpty());

        // A distribution that does package it with metadata keeps its own description,
        // whatever the order of the two catalogs
        for (const auto &both : {QList<FakeComponent>{{u"org.mozilla.firefox"_s, {}}, {u"org.mozilla.firefox"_s, {u"firefox-esr"_s}}},
                                 QList<FakeComponent>{{u"org.mozilla.Firefox"_s, {u"firefox-esr"_s}}, {u"org.mozilla.firefox"_s, {}}}}) {
            QHash<QString, QString> own;
            QCOMPARE(PackageAliases::adopt(both, own, sameIds), 0);
            QVERIFY(own.isEmpty());
        }
    }

    void testAdoptBadInput()
    {
        // Two packages for one application: which one is the application is not known
        const auto two = ResourcesProxyModel::parseSameApplications("org.example.App = package:one\norg.example.App = package:two\n");
        const auto sameTwo = [&two](const QString &id) {
            return ResourcesProxyModel::sameApplicationIds(id, two);
        };
        if (PackageAliases::packageNames(sameTwo(u"org.example.App"_s)).size() > 1) {
            QHash<QString, QString> table;
            QCOMPARE(PackageAliases::adopt(QList<FakeComponent>{{u"org.example.App"_s, {}}}, table, sameTwo), 0);
            QVERIFY(table.isEmpty());
        }
        // Not a package name, no identifier, and more applications than the bound
        const auto always = [](const QString &id) {
            return QStringList{id, u"package:"_s + (id.startsWith(u"bad") ? u"a;rm -rf"_s : u"pkg-"_s + id)};
        };
        QList<FakeComponent> many{{u"bad.one"_s, {}}, {QString(), {}}};
        for (int i = 0; i < PackageAliases::maxAdopted * 2; ++i) {
            many += FakeComponent{u"app%1"_s.arg(i), {}};
        }
        QHash<QString, QString> table;
        QCOMPARE(PackageAliases::adopt(many, table, always), PackageAliases::maxAdopted);
        QCOMPARE(table.size(), PackageAliases::maxAdopted);
        QVERIFY(!table.contains(u"bad.one"_s));
        QVERIFY(!table.contains(QString()));
        QCOMPARE(table.value(u"app0"_s), u"pkg-app0"_s);
    }

    // The description borrowed from Flathub names the desktop file of Flathub; the RPM installs
    // firefox.desktop
    void testDesktopFileOfThePackage()
    {
        QCOMPARE(PackageAliases::desktopIds({u"org.mozilla.firefox.desktop"_s}, u"firefox"_s),
                 (QStringList{u"org.mozilla.firefox.desktop"_s, u"firefox.desktop"_s}));
        // KColorChooser: the two names are the same file, tried once
        QCOMPARE(PackageAliases::desktopIds({u"org.kde.kcolorchooser.desktop"_s}, u"org.kde.kcolorchooser"_s), QStringList{u"org.kde.kcolorchooser.desktop"_s});
        // Bad input: a path, something hidden, not a desktop file, not a package name
        QCOMPARE(PackageAliases::desktopIds({u"../../etc/passwd"_s, u".hidden.desktop"_s, u"notes.txt"_s, u"a b.desktop"_s}, u"../x"_s), QStringList{});
        QCOMPARE(PackageAliases::desktopIds({}, QString()), QStringList{});

        // The first one that is installed wins; nothing installed: nothing
        const auto installed = [](const QString &id) {
            return id == u"firefox.desktop" ? id : QString();
        };
        const auto asBool = [&installed](const QString &id) {
            return !installed(id).isEmpty();
        };
        QVERIFY(PackageAliases::firstService({u"org.mozilla.firefox.desktop"_s}, u"firefox"_s, asBool));
        QVERIFY(!PackageAliases::firstService({u"org.mozilla.firefox.desktop"_s}, u"thunderbird"_s, asBool));
    }

    // Lot 13, point 8 (owner, 2026-12-15): KColorChooser installed from Mageia showed the generic
    // icon of a package. Its metainfo file names no icon; its desktop file says
    // "Icon=kcolorchooser" (read in mageia:10). See InstalledDesktopIcon.h.
    void testDesktopFileIcon()
    {
        const auto themeHas = [](const QString &name) {
            return name == u"kcolorchooser";
        };
        QCOMPARE(PackageAliases::desktopFileIconName(u"kcolorchooser"_s, themeHas), u"kcolorchooser"_s);
        // An icon the theme does not have
        QCOMPARE(PackageAliases::desktopFileIconName(u"firefox"_s, themeHas), QString());
        // Bad input: a path (a desktop file may give one), nothing, blanks, shell characters,
        // too long. None is looked up in the theme.
        const auto anything = [](const QString &) {
            return true;
        };
        const QStringList bad{
            u"/usr/share/pixmaps/kcolorchooser.png"_s,
            u"../../etc/passwd"_s,
            QString(),
            u"two words"_s,
            u"$(id)"_s,
            QString(PackageAliases::maxNameLength + 1, u'a'),
        };
        for (const QString &icon : bad) {
            QCOMPARE(PackageAliases::desktopFileIconName(icon, anything), QString());
        }
    }

    void testPackageAliasesBadInput()
    {
        // Not package names: empty, a space, a shell character, a path, too long
        QVERIFY(PackageAliases::packageNames({u"package:"_s, u"package:two words"_s, u"package:a;rm"_s, u"package:../etc"_s, u"package:$(id)"_s}).isEmpty());
        QVERIFY(PackageAliases::packageNames({u"package:"_s + QString(PackageAliases::maxNameLength + 1, u'a')}).isEmpty());
        QCOMPARE(PackageAliases::packageNames({u"package:lib64qt6core6"_s, u"package:gtk+3.0"_s, u"package:lib64qt6core6"_s}),
                 (QStringList{u"lib64qt6core6"_s, u"gtk+3.0"_s}));
        // At most maxNames names
        QStringList many;
        for (int i = 0; i < 100; ++i) {
            many += u"package:name%1"_s.arg(i);
        }
        QCOMPARE(PackageAliases::packageNames(many).size(), PackageAliases::maxNames);
    }
};

QTEST_GUILESS_MAIN(DuplicateKeyTest)

#include "DuplicateKeyTest.moc"
