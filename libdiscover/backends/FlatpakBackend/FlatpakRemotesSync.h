/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

// Included at the end of FlatpakSourcesBackend.cpp (a file of KDE), which has
// the class of the rows (FlatpakSourceItem) and the headers used here.

#include "FlatpakRemotesDiff.h"
#include <QTimer>

/**
 * Emporium (lot 12): the remotes of Flatpak are read again.
 *
 * Owner's acceptance test of 2026-12-12: a Flathub added from a terminal
 * (flatpak remote-add) stayed invisible, even after "Refresh", until
 * Emporium was started again. Discover reads the remotes once, at its start.
 *
 * FlatpakSourcesBackend::syncRemotes() drops the caches of libflatpak
 * (flatpak_installation_drop_caches(): "this may be needed to pick up new or
 * changed remotes configured outside this installation instance",
 * common/flatpak-installation.c of Flatpak 1.16.6), lists the remotes of
 * every installation again and
 *   - loads those that are new (FlatpakBackend::loadRemote(), as at start),
 *   - drops the rows of those that are gone and unloads their applications,
 *   - follows a remote that was turned on or off elsewhere,
 *   - shows the "Add Flathub" action again when no remote is named flathub
 *     (Discover hid it for ever once Flathub had been there).
 * It is called at the start, at every refresh (F5, "Refresh"), and when an
 * installation changes on disk: libflatpak's monitor
 * (flatpak_installation_create_monitor()) watches the file that
 * flatpak_dir_modify_remote() and flatpak_dir_remove_remote() touch
 * (flatpak_dir_mark_changed(), common/flatpak-dir.c), whoever calls them.
 *
 * Who writes what is read here, and its bounds: FlatpakRemotesDiff.h.
 */
class FlatpakRemotesWatcher : public QObject
{
public:
    FlatpakRemotesWatcher(FlatpakSourcesBackend *sources, FlatpakBackend *backend, const QVector<FlatpakInstallation *> &installations)
        : QObject(sources)
    {
        setObjectName(name());
        // An installation or a removal touches the same file several times
        m_delay.setSingleShot(true);
        m_delay.setInterval(1500);
        connect(&m_delay, &QTimer::timeout, this, [sources, backend] {
            qCInfo(LIBDISCOVER_BACKEND_FLATPAK_LOG) << "FlatpakRemotesSync: an installation changed on disk - reading the remotes again";
            sources->syncRemotes(backend);
        });
        for (auto installation : installations) {
            g_autoptr(GError) error = nullptr;
            GFileMonitor *monitor = flatpak_installation_create_monitor(installation, nullptr, &error);
            if (!monitor) {
                qCWarning(LIBDISCOVER_BACKEND_FLATPAK_LOG) << "FlatpakRemotesSync: no monitor for" << FlatpakResource::installationPath(installation)
                                                           << (error ? error->message : "");
                continue;
            }
            g_signal_connect(monitor, "changed", G_CALLBACK(changed), this);
            m_monitors.append(monitor);
        }
        qCInfo(LIBDISCOVER_BACKEND_FLATPAK_LOG) << "FlatpakRemotesSync: watching" << m_monitors.size() << "of" << installations.size() << "installation(s)";
    }

    ~FlatpakRemotesWatcher() override
    {
        for (auto monitor : std::as_const(m_monitors)) {
            g_signal_handlers_disconnect_by_data(monitor, this);
            g_object_unref(monitor);
        }
    }

    static QString name()
    {
        return QStringLiteral("emporiumRemotesWatcher");
    }

private:
    static void changed(GFileMonitor *, GFile *, GFile *, GFileMonitorEvent, gpointer data)
    {
        static_cast<FlatpakRemotesWatcher *>(data)->m_delay.start();
    }

    QTimer m_delay;
    QVector<GFileMonitor *> m_monitors;
};

void FlatpakSourcesBackend::syncRemotes(FlatpakBackend *backend)
{
    const auto installations = backend->m_installations;
    if (!findChild<QObject *>(FlatpakRemotesWatcher::name(), Qt::FindDirectChildrenOnly)) {
        new FlatpakRemotesWatcher(this, backend, installations);
    }

    // The remotes being loaded: they have no row yet and are not new either
    QStringList pending;
    for (auto remote : std::as_const(backend->m_refreshAppstreamMetadataJobs)) {
        pending += QString::fromUtf8(flatpak_remote_get_name(remote));
    }

    bool changed = false;
    for (auto installation : installations) {
        g_autoptr(GError) error = nullptr;
        if (!flatpak_installation_drop_caches(installation, nullptr, &error)) {
            qCWarning(LIBDISCOVER_BACKEND_FLATPAK_LOG) << "FlatpakRemotesSync: could not drop the caches of" << FlatpakResource::installationPath(installation)
                                                       << error->message;
            continue;
        }
        g_autoptr(GPtrArray) remotes = flatpak_installation_list_remotes(installation, nullptr, &error);
        if (!remotes) {
            qCWarning(LIBDISCOVER_BACKEND_FLATPAK_LOG) << "FlatpakRemotesSync: could not list the remotes of" << FlatpakResource::installationPath(installation)
                                                       << error->message;
            continue;
        }

        QStringList listed;
        QHash<QString, FlatpakRemote *> remoteByName;
        for (uint i = 0; i < remotes->len; i++) {
            auto remote = FLATPAK_REMOTE(g_ptr_array_index(remotes, i));
            if (flatpak_remote_get_noenumerate(remote)) {
                // not shown by addRemote() either
                continue;
            }
            const QString name = QString::fromUtf8(flatpak_remote_get_name(remote));
            listed += name;
            remoteByName.insert(name, remote);
        }

        QStringList known;
        QHash<QString, FlatpakSourceItem *> itemByName;
        for (int row = 0, count = m_sources->rowCount(); row < count; ++row) {
            auto generic = m_sources->item(row);
            if (generic == m_noSourcesItem) {
                continue;
            }
            auto item = static_cast<FlatpakSourceItem *>(generic);
            if (item->flatpakInstallation() == installation) {
                const QString name = item->data(IdRole).toString();
                known += name;
                itemByName.insert(name, item);
            }
        }

        const auto diff = FlatpakRemotesDiff::compute(known, pending, listed);
        const QString where = FlatpakResource::installationPath(installation);
        if (!diff.added.isEmpty() || !diff.removed.isEmpty()) {
            qCInfo(LIBDISCOVER_BACKEND_FLATPAK_LOG) << "FlatpakRemotesSync:" << where << "- new remote(s):" << diff.added << "- gone:" << diff.removed;
        }
        for (const QString &name : diff.removed) {
            auto item = itemByName.value(name);
            item->setRemoteLoaded(false);
            m_sources->removeRow(item->row());
            changed = true;
        }
        for (const QString &name : diff.added) {
            // The row comes when the remote is integrated, as at the start
            backend->loadRemote(installation, remoteByName.value(name));
        }
        for (const QString &name : diff.kept) {
            auto item = itemByName.value(name);
            const bool disabled = flatpak_remote_get_disabled(remoteByName.value(name));
            if ((item->checkState() == Qt::Unchecked) != disabled) {
                qCInfo(LIBDISCOVER_BACKEND_FLATPAK_LOG) << "FlatpakRemotesSync:" << where << "- the remote" << name << "was turned" << (disabled ? "off" : "on")
                                                        << "elsewhere";
                // Only what is shown and what is loaded: nothing to write, the configuration already says so
                flatpak_remote_set_disabled(item->remote(), disabled);
                item->QStandardItem::setData(disabled ? Qt::Unchecked : Qt::Checked, Qt::CheckStateRole);
                item->setRemoteLoaded(!disabled);
            }
        }
    }

    if (m_sources->rowCount() == 0) {
        m_sources->appendRow(m_noSourcesItem);
    }
    if (changed) {
        Q_EMIT firstSourceIdChanged();
        Q_EMIT lastSourceIdChanged();
    }

    // "Add Flathub" can be used whenever no remote has that name, also after Flathub was removed
    const auto theActions = actions();
    for (const auto &variant : theActions) {
        auto action = variant.value<DiscoverAction *>();
        if (!action || action->objectName().isEmpty()) {
            continue;
        }
        const bool present = sourceById(action->objectName()) != nullptr || pending.contains(action->objectName());
        action->setEnabled(!present);
        action->setVisible(!present);
    }
}
