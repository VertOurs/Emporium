/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QList>

/**
 * Emporium (lot 12): Flatpak applications "for me only" or "for the whole
 * computer".
 *
 * How Discover's Flatpak backend chooses, read on 2026-12-14:
 *   - FlatpakBackend::setupFlatpakInstallations() lists the installations of
 *     the system first (flatpak_get_system_installations(), /var/lib/flatpak
 *     on Mageia), then the one of the user (~/.local/share/flatpak);
 *   - an application is installed where the remote it comes from is
 *     configured: its resource is made for the installation of its source
 *     (FlatpakBackend::getAppForInstalledRef() and resourceForComponent():
 *     "new FlatpakResource(component, source->installation(), …)"), and the
 *     transaction runs on that installation (FlatpakTransactionThread:
 *     flatpak_transaction_new_for_installation()). Nothing asks the user;
 *   - a remote that Emporium adds (Flathub, a .flatpakrepo file) goes to
 *     preferredInstallation(), which was the first of the list: the system.
 *     Hence the administrator password for every Flatpak installed from a
 *     Flathub added by Discover or Emporium.
 *
 * So the choice is made where the remote is added: preferredInstallation()
 * now follows a setting, "for me only" by default (no password: the user's
 * installation belongs to the user), "for the whole computer" on demand.
 * Remotes that exist stay where they are.
 *
 * The setting is [Emporium] flatpakForAllUsers in emporiumrc, written by the
 * program itself for its user (discoversettings.kcfg); FlatpakBackend.h
 * reads it. This file only holds the choice, for FlatpakScopeTest.
 */
namespace FlatpakScope
{
/**
 * Which installation gets a new remote.
 *
 * @p isUser       for each installation of the backend, in its order, whether
 *                 it is the user's
 * @p forAllUsers  the setting
 * @returns an index into @p isUser, or -1 when there is no installation
 *
 * Without an installation of the kind asked for, the first one is used, as
 * Discover did.
 */
inline int preferredIndex(const QList<bool> &isUser, bool forAllUsers)
{
    if (isUser.isEmpty()) {
        return -1;
    }
    // A machine has a handful of installations: the index fits an int
    const qsizetype index = isUser.indexOf(!forAllUsers);
    return index >= 0 ? static_cast<int>(index) : 0;
}
}
