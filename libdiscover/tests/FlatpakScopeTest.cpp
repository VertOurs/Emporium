/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include <QTest>

#include "../backends/FlatpakBackend/FlatpakScope.h"

/**
 * FlatpakScope.h: which Flatpak installation gets a new remote.
 */
class FlatpakScopeTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testMageia()
    {
        // Mageia 10: the installation of the system first, then the user's
        // (FlatpakBackend::setupFlatpakInstallations())
        const QList<bool> isUser{false, true};
        QCOMPARE(FlatpakScope::preferredIndex(isUser, false), 1); // for me only: the default
        QCOMPARE(FlatpakScope::preferredIndex(isUser, true), 0); // for the whole computer
    }

    void testMissingKinds()
    {
        // No installation of the user (it could not be opened): the system's, as Discover did
        QCOMPARE(FlatpakScope::preferredIndex({false}, false), 0);
        QCOMPARE(FlatpakScope::preferredIndex({false, false}, false), 0);
        // Only the user's
        QCOMPARE(FlatpakScope::preferredIndex({true}, true), 0);
        // Several installations of the system: the first one
        QCOMPARE(FlatpakScope::preferredIndex({false, false, true}, true), 0);
        QCOMPARE(FlatpakScope::preferredIndex({false, false, true}, false), 2);
        // None at all
        QCOMPARE(FlatpakScope::preferredIndex({}, false), -1);
        QCOMPARE(FlatpakScope::preferredIndex({}, true), -1);
    }
};

QTEST_GUILESS_MAIN(FlatpakScopeTest)

#include "FlatpakScopeTest.moc"
