/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QObject>

/**
 * Emporium (lot 20, docs/internal/STATE.md): the Updates page says that it
 * searches until the Flatpak backend has read its remotes once.
 *
 * The backend searches for its updates when it is no longer loading
 * (AbstractResourcesBackend::contentsChanged(), then initialized()). Before
 * that the page had no list from it and could say "Up to date". Without a
 * remote nothing is loaded: there is nothing to wait for, and the page says so
 * at once. The progress of the backend is not used: without a remote it stays
 * at 0 in ResourcesModel (measured, docs/internal/STATE.md, lot 19).
 *
 * The property is read by UpdatesCheckWatch.h; it is the one RefreshOutcome.h
 * writes for PackageKit.
 */
namespace FlatpakFirstLoad
{
constexpr char searchingProperty[] = "emporiumUpdatesSearching";

/// Called once, when the backend has started to load its remotes
template<typename Backend>
inline void watch(Backend *backend)
{
    if (!backend->isFetching()) {
        return;
    }
    backend->setProperty(searchingProperty, true);
    // The updater has already started its own search at that moment (contentsChanged() comes first), which the page sees
    QObject::connect(
        backend,
        &Backend::initialized,
        backend,
        [backend] {
            backend->setProperty(searchingProperty, false);
        },
        Qt::SingleShotConnection);
}
}
