/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

/**
 * Emporium (lot 14, point 5): when the list of the Updates page must be read
 * again although the number of updates did not change. The decision alone
 * (UpdatesRecheckTest); what it is for is in UpdatesRecheck.h.
 */
namespace UpdatesRecheckPolicy
{
/**
 * Whether the list misses the updates of a backend: the backend says it has
 * some and no row of the list is one of its own. Never while an update
 * runs: the list is then the one being installed.
 */
inline bool missesBackend(int updatesOfBackend, int rowsOfBackend, bool updateRunning)
{
    return !updateRunning && updatesOfBackend > 0 && rowsOfBackend <= 0;
}
}
