/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include "../backends/FlatpakBackend/FlatpakRemotesDiff.h"

using namespace Qt::StringLiterals;

/**
 * FlatpakRemotesDiff.h: what changed in the remotes of a Flatpak
 * installation since they were read (FlatpakRemotesSync.h acts on it).
 */
class FlatpakRemotesDiffTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testOwnerCase()
    {
        // 2026-12-12: no remote at the start, then "flatpak remote-add flathub …" in a terminal
        const auto diff = FlatpakRemotesDiff::compute({}, {}, {u"flathub"_s});
        QCOMPARE(diff.added, QStringList{u"flathub"_s});
        QVERIFY(diff.removed.isEmpty());
        QVERIFY(diff.kept.isEmpty());
    }

    void testRemovedElsewhere()
    {
        const auto diff = FlatpakRemotesDiff::compute({u"flathub"_s, u"kdeapps"_s}, {}, {u"kdeapps"_s});
        QVERIFY(diff.added.isEmpty());
        QCOMPARE(diff.removed, QStringList{u"flathub"_s});
        QCOMPARE(diff.kept, QStringList{u"kdeapps"_s});
    }

    void testNothingChanged()
    {
        const auto diff = FlatpakRemotesDiff::compute({u"flathub"_s}, {}, {u"flathub"_s});
        QVERIFY(diff.added.isEmpty());
        QVERIFY(diff.removed.isEmpty());
        QCOMPARE(diff.kept, QStringList{u"flathub"_s});
    }

    void testRemoteBeingLoadedIsNotNew()
    {
        // At the start the remotes are loaded in the background: no row yet
        const auto diff = FlatpakRemotesDiff::compute({}, {u"flathub"_s}, {u"flathub"_s, u"gnome-nightly"_s});
        QCOMPARE(diff.added, QStringList{u"gnome-nightly"_s});
        QVERIFY(diff.removed.isEmpty());
    }

    void testBadInput()
    {
        // Empty, repeated and oversized names are not remotes to add
        const QStringList listed{QString(), u"flathub"_s, u"flathub"_s, QString(FlatpakRemotesDiff::maxNameLength + 1, u'a'), u"x"_s};
        const auto diff = FlatpakRemotesDiff::compute({}, {}, listed);
        QCOMPARE(diff.added, (QStringList{u"flathub"_s, u"x"_s}));

        // Too many remotes: the first ones are looked at, and what is shown is
        // not dropped on the word of a list that was cut
        QStringList many;
        for (int i = 0; i < FlatpakRemotesDiff::maxRemotes * 4; ++i) {
            many += u"remote%1"_s.arg(i);
        }
        const auto cut = FlatpakRemotesDiff::compute({u"flathub"_s}, {}, many);
        QCOMPARE(cut.added.size(), FlatpakRemotesDiff::maxRemotes);
        QVERIFY(cut.removed.isEmpty());

        // A name shown twice (system and user rows are compared per installation) is reported once
        const auto twice = FlatpakRemotesDiff::compute({u"flathub"_s, u"flathub"_s}, {}, {});
        QCOMPARE(twice.removed, QStringList{u"flathub"_s});
    }
};

QTEST_GUILESS_MAIN(FlatpakRemotesDiffTest)

#include "FlatpakRemotesDiffTest.moc"
