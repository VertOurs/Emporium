/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include <AppStreamQt/metadata.h>

#include "../appstream/ProvidedIds.h"

using namespace Qt::StringLiterals;

/**
 * Lot 14, point 3: the identifiers an AppStream component provides are read
 * by the name of their kind (ProvidedIds.h). The components are those of
 * the catalog of Flathub, read in the mageia:10 container on 2026-12-16
 * (identifier, name, launchable and provides; the rest is left out).
 */
class ProvidedIdsTest : public QObject
{
    Q_OBJECT

    static AppStream::Component parsed(const QString &xml)
    {
        AppStream::Metadata metadata;
        metadata.setFormatStyle(AppStream::Metadata::FormatStyleCatalog);
        if (metadata.parse(xml, AppStream::Metadata::FormatKindXml) != AppStream::Metadata::MetadataErrorNoError) {
            return {};
        }
        return metadata.component();
    }

    static QString catalog(const QString &component)
    {
        return u"<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<components version=\"0.14\" origin=\"flathub\">\n"_s + component + u"\n</components>\n"_s;
    }

private Q_SLOTS:
    void testAisleriotOfFlathub()
    {
        const auto component =
            parsed(catalog(u"<component type=\"desktop-application\">"
                           "<id>org.gnome.Aisleriot</id>"
                           "<name>Aisleriot Solitaire</name>"
                           "<summary>Play many different solitaire games</summary>"
                           "<launchable type=\"desktop-id\">org.gnome.Aisleriot.desktop</launchable>"
                           "<provides><id>sol.desktop</id></provides>"
                           "</component>"_s));
        QCOMPARE(component.id(), u"org.gnome.Aisleriot"_s);
        // "sol.desktop" is the identifier of the package of Mageia 10
        QCOMPARE(ProvidedIds::of(component), QStringList{u"sol.desktop"_s});
    }

    void testSolarusLauncherOfFlathub()
    {
        const auto component =
            parsed(catalog(u"<component type=\"desktop-application\">"
                           "<id>org.solarus_games.solarus.Launcher</id>"
                           "<name>Solarus Launcher</name>"
                           "<summary>Game launcher for Solarus games</summary>"
                           "<launchable type=\"desktop-id\">org.solarus_games.solarus.Launcher.desktop</launchable>"
                           "<provides>"
                           "<id>org.solarus-games.solarus-launcher.desktop</id>"
                           "<id>org.solarus-games.solarus-launcher</id>"
                           "<binary>solarus-launcher</binary>"
                           "</provides>"
                           "</component>"_s));
        // The identifier of Mageia 10 is among them; a provided program is not an identifier
        QCOMPARE(ProvidedIds::of(component), (QStringList{u"org.solarus-games.solarus-launcher.desktop"_s, u"org.solarus-games.solarus-launcher"_s}));
    }

    void testTheNumberDiscoverAskedFor()
    {
        const auto component =
            parsed(catalog(u"<component type=\"desktop-application\">"
                           "<id>org.gnome.Aisleriot</id><name>Aisleriot Solitaire</name><summary>Solitaire</summary>"
                           "<provides><id>sol.desktop</id></provides>"
                           "</component>"_s));
        // Discover 6.5.6 asks for the kind 12 ("Should be AppStream::Provided::KindId when
        // released"): with the AppStream this is built against, that is not the kind of an
        // identifier, and the answer has none. clang-tidy says of this cast what the test is
        // about: 12 is not a value of Kind. It is made on purpose, as Discover made it.
        // NOLINTNEXTLINE(clang-analyzer-optin.core.EnumCastOutOfRange)
        const auto twelve = static_cast<AppStream::Provided::Kind>(12);
        if (twelve == AppStream::Provided::KindId) {
            QSKIP("12 is the kind of an identifier in this AppStream (0.x): nothing to compare");
        }
        QVERIFY(!component.provided(twelve).items().contains(u"sol.desktop"_s));
        QVERIFY(component.provided(AppStream::Provided::KindId).items().contains(u"sol.desktop"_s));
    }

    void testNoProvides()
    {
        // 0 A.D.: the same identifier in both catalogs, nothing provided
        const auto component =
            parsed(catalog(u"<component type=\"desktop-application\">"
                           "<id>com.play0ad.zeroad</id><name>0 A.D.</name><summary>Real-Time Strategy Game of Ancient Warfare</summary>"
                           "</component>"_s));
        QCOMPARE(component.id(), u"com.play0ad.zeroad"_s);
        QVERIFY(ProvidedIds::of(component).isEmpty());
        // A component that could not be read at all
        QVERIFY(ProvidedIds::of(AppStream::Component()).isEmpty());
        QVERIFY(ProvidedIds::of(parsed(u"not a catalog"_s)).isEmpty());
    }

    void testBadInput()
    {
        // More identifiers than anyone needs: the first ones are kept
        QStringList many;
        for (int index = 0; index < 500; ++index) {
            many += u"org.example.Application%1"_s.arg(index);
        }
        const QStringList kept = ProvidedIds::bounded(many);
        QCOMPARE(kept.size(), ProvidedIds::MaximumIds);
        QCOMPARE(kept.constFirst(), u"org.example.Application0"_s);

        // Empty, blank, far too long, and the same one twice
        const QString huge(10000, u'a');
        QCOMPARE(ProvidedIds::bounded({QString(), u"   "_s, huge, u" sol.desktop "_s, u"sol.desktop"_s, u"other.desktop"_s}),
                 (QStringList{u"sol.desktop"_s, u"other.desktop"_s}));
        QVERIFY(ProvidedIds::bounded({}).isEmpty());

        // The same through a component: 40 identifiers in the catalog
        QString ids;
        for (int index = 0; index < 40; ++index) {
            ids += u"<id>org.example.Old%1</id>"_s.arg(index);
        }
        const auto component =
            parsed(catalog(u"<component type=\"desktop-application\"><id>org.example.New</id><name>New</name><summary>New</summary><provides>"_s + ids
                           + u"</provides></component>"_s));
        QCOMPARE(ProvidedIds::of(component).size(), ProvidedIds::MaximumIds);
    }
};

QTEST_GUILESS_MAIN(ProvidedIdsTest)

#include "ProvidedIdsTest.moc"
