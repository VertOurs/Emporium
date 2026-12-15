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
 *
 * Lot 12 (owner's VM, 2026-12-12: "urpmi uses no Tainted or Nonfree medium"
 * was logged although a medium "Nonfree Release (Installer)" existed). Read
 * in urpmi 8.137 (urpmi-8.137-1.1.mga10.src.rpm):
 *   - urpm/cfg.pm, load_config_raw(): a medium starts with "NAME [URL] {"
 *     (blanks of the name escaped with a backslash). A medium added with a
 *     mirror list has no URL and a with-dir line; one added with an address
 *     has the URL and no with-dir (the urpmi.cfg of the mageia:10 image is
 *     written that way: "Nonfree\ Release\ (mageia-1011) https://…/x86_64/media/nonfree/release {").
 *     The second form was not read at all here: it is now, when the address
 *     ends with <arch>/media/{tainted,nonfree}/{release,updates}.
 *   - urpm/media.pm, all_media_to_update(): urpmi.update leaves out the
 *     media that are "static", on a cdrom (cdrom: URL) or an ISO image. The
 *     media the installer adds for the installation disc are of that kind:
 *     they hold the packages of the disc and never receive an update.
 * So the media of the installer do not count: nothing that urpmi updates
 * comes from them, and turning dnf's online Nonfree repositories on in their
 * name would not align anything (the Sources page has a switch for that
 * choice). They are named in the log, so that the line no longer reads as
 * if they did not exist.
 */
namespace UrpmiMedia
{
// urpmi.cfg of Mageia 10 is about 7 KB with 50 media
constexpr qsizetype maxFileSize = qsizetype(1024) * 1024;
constexpr int maxMedia = 2000;

struct Repository {
    QString dnfId; // e.g. updates-x86_64-tainted
    QString section; // tainted or nonfree
    bool operator==(const Repository &other) const = default;
};

constexpr int maxNameLength = 120;
constexpr int maxNamesKept = 8;

struct Scan {
    /// The online Tainted and Nonfree media urpmi uses, as dnf names them
    QList<Repository> repositories;
    /// Names of the Tainted and Nonfree media that are on and never updated (installation disc)
    QStringList installerMedia;
};

inline Scan scan(const QByteArray &config, const QString &arch)
{
    Scan found;
    static const QRegularExpression archPattern(QStringLiteral("^[A-Za-z0-9_]{1,32}$"));
    if (config.size() > maxFileSize || !archPattern.match(arch).hasMatch()) {
        return found;
    }
    static const QRegularExpression withDirPattern(QStringLiteral("^media/(tainted|nonfree)/(release|updates)$"));
    // "NAME [URL] {", as urpm/cfg.pm reads it
    static const QRegularExpression headerPattern(QStringLiteral(R"(^(.*?[^\\])\s+(?:(.*?[^\\])\s+)?\{$)"));
    const QRegularExpression urlPattern(QStringLiteral("/%1/media/(tainted|nonfree)/(release|updates)/?$").arg(QRegularExpression::escape(arch)));
    static const QRegularExpression sectionInUrl(QStringLiteral("/media/(tainted|nonfree)(/|$)"));

    auto add = [&found, &arch](const QString &section, const QString &kind) {
        const QString prefix = kind == QLatin1String("release") ? QStringLiteral("mageia") : QStringLiteral("updates");
        const Repository repository{QStringLiteral("%1-%2-%3").arg(prefix, arch, section), section};
        if (!found.repositories.contains(repository)) {
            found.repositories << repository;
        }
    };

    bool inBlock = false;
    bool ignored = false;
    bool neverUpdated = false;
    QString withDir;
    QString name;
    QString url;
    int media = 0;
    for (const QByteArray &rawLine : config.split('\n')) {
        const QString line = QString::fromUtf8(rawLine).trimmed();
        if (!inBlock) {
            if (line.endsWith(QLatin1Char('{'))) {
                inBlock = true;
                ignored = false;
                neverUpdated = false;
                withDir.clear();
                const auto header = headerPattern.match(line);
                name = header.captured(1).replace(QLatin1String("\\ "), QLatin1String(" ")).left(maxNameLength);
                url = header.captured(2);
                if (++media > maxMedia) {
                    break;
                }
            }
            continue;
        }
        if (line == QLatin1String("}")) {
            inBlock = false;
            if (ignored) {
                continue;
            }
            const QString scheme = url.section(QLatin1Char(':'), 0, 0).toLower();
            const bool onDisc = neverUpdated || scheme == QLatin1String("cdrom") || scheme.startsWith(QLatin1String("removable"));
            const auto byDir = withDirPattern.match(withDir);
            const auto byUrl = urlPattern.match(url);
            if (onDisc) {
                if ((byDir.hasMatch() || sectionInUrl.match(url).hasMatch()) && found.installerMedia.size() < maxNamesKept
                    && !found.installerMedia.contains(name)) {
                    found.installerMedia << name;
                }
            } else if (byDir.hasMatch()) {
                add(byDir.captured(1), byDir.captured(2));
            } else if (withDir.isEmpty() && byUrl.hasMatch()) {
                add(byUrl.captured(1), byUrl.captured(2));
            }
        } else if (line == QLatin1String("ignore")) {
            ignored = true;
        } else if (line == QLatin1String("static") || line.startsWith(QLatin1String("removable:")) || line.startsWith(QLatin1String("iso:"))) {
            neverUpdated = true;
        } else if (line.startsWith(QLatin1String("with-dir:"))) {
            withDir = line.mid(9).trimmed();
        }
    }
    return found;
}

inline QList<Repository> activeRepositories(const QByteArray &config, const QString &arch)
{
    return scan(config, arch).repositories;
}

/// One line for the log when urpmi uses no online Tainted or Nonfree medium
inline QString nothingToAlign(const Scan &scanned)
{
    QString text = QStringLiteral("urpmi uses no online Tainted or Nonfree medium");
    if (!scanned.installerMedia.isEmpty()) {
        text += QStringLiteral(" (left out: %1 medium/media of the installation disc, which urpmi never updates: %2)")
                    .arg(scanned.installerMedia.size())
                    .arg(scanned.installerMedia.join(QLatin1String(", ")));
    }
    return text;
}
}
