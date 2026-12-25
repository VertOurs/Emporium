/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QByteArray>
#include <QEvent>
#include <QObject>
#include <algorithm>
#include <functional>
#include <resources/AbstractResourcesBackend.h>
#include <resources/ResourcesModel.h>

/**
 * Emporium (lot 16, V1 audit, V1-UI-05): tells the interface when a backend
 * says that its last check for updates could not be made, or could again,
 * and whether it still searches.
 *
 * The PackageKit backend keeps that as a property of its object,
 * "emporiumUpdatesCheckFailed" (RefreshOutcome.h in its directory): a
 * plugin has no other way to tell the program something Discover has no
 * signal for. Qt sends an event to an object when one of its dynamic
 * properties changes; this object listens to the backends for it and calls
 * @p changed. DiscoverObject makes one and turns the call into the signal
 * of its property "updatesCheckFailed", which the Updates page reads
 * (SoukUpdatesPage.qml).
 *
 * Lot 20: the same for "emporiumUpdatesSearching", which a backend sets while
 * a list of its updates is still to come (RefreshOutcome.h; for Flatpak,
 * FlatpakFirstLoad.h). The page then says that it searches, instead of "Up to
 * date". A backend that says nothing has nothing to wait for.
 *
 * The properties are written by the backend plugins of this program only, in
 * this process.
 */
class UpdatesCheckWatch : public QObject
{
public:
    static constexpr char failedProperty[] = "emporiumUpdatesCheckFailed";
    static constexpr char searchingProperty[] = "emporiumUpdatesSearching";

    UpdatesCheckWatch(QObject *parent, std::function<void()> changed)
        : QObject(parent)
        , m_changed(std::move(changed))
    {
        connect(ResourcesModel::global(), &ResourcesModel::backendsChanged, this, &UpdatesCheckWatch::watch);
        watch();
    }

    /// Whether a backend says that its last check for updates could not be made
    static bool failed()
    {
        return anyBackendSays(failedProperty);
    }

    /// Whether a list of the updates is still to come from a backend
    static bool searching()
    {
        return anyBackendSays(searchingProperty);
    }

    bool eventFilter(QObject *watched, QEvent *event) override
    {
        if (event->type() == QEvent::DynamicPropertyChange) {
            const QByteArray name = static_cast<QDynamicPropertyChangeEvent *>(event)->propertyName();
            if (name == failedProperty || name == searchingProperty) {
                m_changed();
            }
        }
        return QObject::eventFilter(watched, event);
    }

private:
    static bool anyBackendSays(const char *property)
    {
        const auto backends = ResourcesModel::global()->backends();
        return std::any_of(backends.cbegin(), backends.cend(), [property](AbstractResourcesBackend *backend) {
            return backend->property(property).toBool();
        });
    }

    void watch()
    {
        const auto backends = ResourcesModel::global()->backends();
        for (AbstractResourcesBackend *backend : backends) {
            // Not twice: Qt moves a filter that is installed again to the front
            backend->installEventFilter(this);
        }
        m_changed();
    }

    const std::function<void()> m_changed;
};
