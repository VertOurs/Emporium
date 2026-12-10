/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QByteArray>
#include <QList>
#include <QRegularExpression>
#include <QString>

/**
 * Which Tainted and Nonfree repositories urpmi uses, named as dnf names them.
 *
 * Mageia has two package tools with separate lists of repositories: urpmi
 * (Mageia's update applet, /etc/urpmi/urpmi.cfg) and dnf (PackageKit, hence
 * Emporium, /etc/yum.repos.d). On the owner's machine (2026-12-08) Tainted and
 * Nonfree were on for urpmi and off for dnf, and the updates installed from
 * Emporium replaced the .tainted builds of mesa by the Core ones.
 *
 * /etc/urpmi/urpmi.cfg is written by root (urpmi.addmedia, drakrpm-edit-media)
 * and readable by everyone. One block per medium:
 *
 *     Tainted\ Updates\ (distrib23)  {
 *       key-ids: 80420f66
 *       mirrorlist: $MIRRORLIST
 *       with-dir: media/tainted/updates
 *     }
 *
 * A medium is on unless its block holds "ignore". Only the four media whose
 * with-dir is exactly media/{tainted,nonfree}/{release,updates} count: the
 * debug, testing, backports and 32-bit media are left alone. Their dnf
 * names are mageia-<arch>-<section> and updates-<arch>-<section>
 * (/etc/yum.repos.d/mageia-tainted-x86_64.repo on Mageia 10).
 */
namespace UrpmiMedia
{
// urpmi.cfg of Mageia 10 is about 7 KB with 50 media
constexpr qsizetype maxFileSize = 1024 * 1024;
constexpr int maxMedia = 2000;

struct Repository {
    QString dnfId; // e.g. updates-x86_64-tainted
    QString section; // tainted or nonfree
    bool operator==(const Repository &other) const = default;
};

inline QList<Repository> activeRepositories(const QByteArray &config, const QString &arch)
{
    QList<Repository> found;
    static const QRegularExpression archPattern(QStringLiteral("^[A-Za-z0-9_]{1,32}$"));
    if (config.size() > maxFileSize || !archPattern.match(arch).hasMatch()) {
        return found;
    }
    static const QRegularExpression withDirPattern(QStringLiteral("^media/(tainted|nonfree)/(release|updates)$"));

    bool inBlock = false;
    bool ignored = false;
    QString withDir;
    int media = 0;
    for (const QByteArray &rawLine : config.split('\n')) {
        const QString line = QString::fromUtf8(rawLine).trimmed();
        if (!inBlock) {
            if (line.endsWith(QLatin1Char('{'))) {
                inBlock = true;
                ignored = false;
                withDir.clear();
                if (++media > maxMedia) {
                    break;
                }
            }
            continue;
        }
        if (line == QLatin1String("}")) {
            inBlock = false;
            const auto match = withDirPattern.match(withDir);
            if (!ignored && match.hasMatch()) {
                const QString section = match.captured(1);
                const QString prefix = match.captured(2) == QLatin1String("release") ? QStringLiteral("mageia") : QStringLiteral("updates");
                const Repository repository{QStringLiteral("%1-%2-%3").arg(prefix, arch, section), section};
                if (!found.contains(repository)) {
                    found << repository;
                }
            }
        } else if (line == QLatin1String("ignore")) {
            ignored = true;
        } else if (line.startsWith(QLatin1String("with-dir:"))) {
            withDir = line.mid(9).trimmed();
        }
    }
    return found;
}
}
