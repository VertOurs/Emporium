/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QString>
#include <cstdint>

/**
 * The part of OfflineResults.h that does not talk to PackageKit, so that a
 * unit test can run it (OfflineResultsTest.cpp): what to do with the report
 * of the last offline update.
 */
namespace OfflineResultsPolicy
{
enum Answer : std::uint8_t {
    /// The report of an update that succeeded: kept, the notifier of the desktop shows it
    Keep,
    /// The report of an update that failed, or no report: cleared, as Discover does
    Clear,
    /// packagekitd did not say: nothing is cleared
    Unknown,
};

/**
 * @p error is the name of the D-Bus error of GetResults, empty when there was
 * none; @p success is then what the report says.
 *
 * Without a report packagekitd 1.3.5 answers with an error of its own ("no
 * update results available", PK_ENGINE_ERROR of src/pk-engine.c), which GDBus
 * names "org.gtk.GDBus.UnmappedGError.Quark._pk_2dengine_2derror_2dquark.Code1".
 * The errors of the bus, of libdbus and of QtDBus (no answer in time,
 * packagekitd not there or gone, access denied) have the names of D-Bus or
 * Qt: they say nothing about the report. The name comes from packagekitd or
 * from the bus, both of root, and is only compared.
 */
inline Answer read(const QString &error, bool success)
{
    if (error.isEmpty()) {
        return success ? Keep : Clear;
    }
    if (error.startsWith(QLatin1String("org.freedesktop.DBus.")) || error.startsWith(QLatin1String("org.qtproject.QtDBus."))) {
        return Unknown;
    }
    return Clear;
}
}
