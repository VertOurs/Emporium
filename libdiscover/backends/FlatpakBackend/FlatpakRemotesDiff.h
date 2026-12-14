/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QString>
#include <QStringList>

/**
 * What changed in the remotes of one Flatpak installation since Emporium
 * read them: FlatpakRemotesSync.h compares the remotes it shows with those
 * libflatpak lists now.
 *
 * The names come from the configuration of Flatpak: of the system
 * (/var/lib/flatpak/repo/config, written by root or through Flatpak's
 * system helper, that is by an administrator) and of the user
 * (~/.local/share/flatpak/repo/config, written by the user or any of their
 * programs). libflatpak already refuses names that are not remote names;
 * here they are only compared, bounded in length and count, and never used
 * to build a path or a command.
 *
 * Nothing here needs libflatpak: FlatpakRemotesDiffTest checks it.
 */
namespace FlatpakRemotesDiff
{
/// More remotes than this in one installation are not looked at
constexpr int maxRemotes = 64;
constexpr int maxNameLength = 255;

struct Result {
    /// listed now, not shown yet
    QStringList added;
    /// shown, no longer listed
    QStringList removed;
    /// shown and still listed
    QStringList kept;
};

/// The names worth comparing: not empty, not too long, each once, at most maxRemotes
inline QStringList bounded(const QStringList &names)
{
    QStringList ret;
    for (const QString &name : names) {
        if (ret.size() >= maxRemotes) {
            break;
        }
        if (name.isEmpty() || name.size() > maxNameLength || ret.contains(name)) {
            continue;
        }
        ret.append(name);
    }
    return ret;
}

/**
 * @p known    the remotes of the installation that Emporium shows
 * @p pending  remotes it is loading at the moment (not shown yet, not new either)
 * @p listed   the remotes libflatpak lists now
 *
 * A list that was cut by maxRemotes proves nothing about what is missing
 * from it: nothing is reported as removed then.
 */
inline Result compute(const QStringList &known, const QStringList &pending, const QStringList &listed)
{
    Result result;
    const QStringList now = bounded(listed);
    const bool cut = listed.size() > now.size() && now.size() >= maxRemotes;
    for (const QString &name : now) {
        if (known.contains(name)) {
            result.kept.append(name);
        } else if (!pending.contains(name)) {
            result.added.append(name);
        }
    }
    if (!cut) {
        for (const QString &name : known) {
            if (!now.contains(name) && !result.removed.contains(name)) {
                result.removed.append(name);
            }
        }
    }
    return result;
}
}
