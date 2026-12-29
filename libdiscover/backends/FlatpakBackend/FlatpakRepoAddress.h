/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QFileInfo>
#include <QLoggingCategory>
#include <QString>
#include <QUrl>

#include <cstdint>

/**
 * Emporium (lot 22, part A4; V1 audit, UI-17): which addresses
 * FlatpakSourcesBackend::addSource() takes.
 *
 * Discover takes every text that QUrl can read. "abc" was accepted, searched
 * for as an address, and an error window ("Could not add the source abc")
 * opened later; the address of a file that does not exist was accepted, the
 * file was never read, and the page said "Adding…" for three minutes. The
 * dialog had closed long before, so that nothing said what to type again.
 *
 * An address is usable when it is one of:
 *   - a web address, http or https, with a host;
 *   - the address of a local file (file:) that exists, is a file and can be
 *     read.
 * Nothing is read from the file here, and nothing is asked from the network:
 * an address that is well written and cannot be reached is refused later, by
 * the message of the backend, as before.
 *
 * The address is typed by the user in "Add Source…"
 * (SoukAddFlatpakRepoDialog.qml), chosen there in a file chooser, or is the
 * one of Flathub, written in the program. It is at most MaximumLength
 * characters long, and each verdict is logged at info level with at most
 * LoggedLength characters of it.
 */
namespace FlatpakRepoAddress
{
/// Flatpak has no limit of its own; nobody types a longer address
constexpr qsizetype MaximumLength = 2048;
constexpr qsizetype LoggedLength = 200;

enum class Verdict : std::uint8_t {
    Usable,
    Empty,
    TooLong,
    /// Not a web address nor the address of a file: no scheme, another scheme, no host
    NotAnAddress,
    FileMissing,
    /// A directory, a device…
    NotAFile,
    FileUnreadable,
};

inline Verdict check(const QString &address)
{
    if (address.trimmed().isEmpty()) {
        return Verdict::Empty;
    }
    if (address.size() > MaximumLength) {
        return Verdict::TooLong;
    }
    // As addSource() reads it
    const QUrl url(address);
    if (!url.isValid()) {
        return Verdict::NotAnAddress;
    }
    // QUrl gives the scheme in lower case
    const QString scheme = url.scheme();
    if (scheme == QLatin1StringView("http") || scheme == QLatin1StringView("https")) {
        return url.host().isEmpty() ? Verdict::NotAnAddress : Verdict::Usable;
    }
    if (!url.isLocalFile()) {
        return Verdict::NotAnAddress;
    }
    const QFileInfo file(url.toLocalFile());
    if (!file.exists()) {
        return Verdict::FileMissing;
    }
    if (!file.isFile()) {
        return Verdict::NotAFile;
    }
    return file.isReadable() ? Verdict::Usable : Verdict::FileUnreadable;
}

inline const char *describe(Verdict verdict)
{
    switch (verdict) {
    case Verdict::Usable:
        return "usable";
    case Verdict::Empty:
        return "refused: empty";
    case Verdict::TooLong:
        return "refused: too long";
    case Verdict::NotAnAddress:
        return "refused: neither a web address (http, https, with a host) nor the address of a file";
    case Verdict::FileMissing:
        return "refused: the file does not exist";
    case Verdict::NotAFile:
        return "refused: not a file";
    case Verdict::FileUnreadable:
        return "refused: the file cannot be read";
    }
    return "refused";
}

/// Whether addSource() goes on with @p address; says why in the log
inline bool usable(const QString &address)
{
    const Verdict verdict = check(address);
    static const QLoggingCategory category("org.kde.plasma.libdiscover.backend.flatpak", QtInfoMsg);
    qCInfo(category).noquote().nospace() << "FlatpakRepoAddress: \"" << address.left(LoggedLength) << (address.size() > LoggedLength ? "…" : "") << "\" ("
                                         << address.size() << " characters): " << describe(verdict);
    return verdict == Verdict::Usable;
}
}
