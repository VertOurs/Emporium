/*
 *   SPDX-FileCopyrightText: 2016 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2026 VertOurs (changes for Emporium, see CHANGELOG.md)
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include "FeaturedModel.h"

#include "SelectionParser.h"
#include "discover_debug.h"
#include <EmporiumPrefix.h>
#include <KConfigGroup>
#include <KIO/StoredTransferJob>
#include <KSharedConfig>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QStandardPaths>
#include <QtGlobal>

#include <resources/ResourcesModel.h>
#include <resources/StoredResultsStream.h>
#include <utils.h>

using namespace Qt::StringLiterals;

Q_GLOBAL_STATIC(QString, featuredCache)

// Emporium (2026): the featured applications are the "selection" shipped with Emporium,
// <data dir>/emporium/selection.txt (discover/data/selection-mageia.txt in the sources), a local file:
// nothing is asked to autoconfig.kde.org any more. A distribution changes the list by editing that
// file, or points to another list, local or remote, with <data dir>/emporium/featuredurlrc
// ([Software] FeaturedListingURL=…), which replaces /usr/share/discover/featuredurlrc of Discover.
static QUrl featuredURL()
{
    const QString config = QStandardPaths::locate(QStandardPaths::AppDataLocation, QStringLiteral("featuredurlrc"));
    if (!config.isEmpty()) {
        KConfigGroup grp(KSharedConfig::openConfig(config, KConfig::SimpleConfig), u"Software"_s);
        if (grp.hasKey("FeaturedListingURL")) {
            return grp.readEntry("FeaturedListingURL", QUrl());
        }
    }
    // Emporium (lot 15): the file of this build, wherever it is installed (the data directory of
    // the application is <data dir>/emporium)
    const QString selection = EmporiumPrefix::locateData(QStringLiteral("emporium/selection.txt"));
    if (selection.isEmpty()) {
        qCInfo(DISCOVER_LOG) << "No selection.txt in the data directories: the Explore page has no selection";
        return {};
    }
    return QUrl::fromLocalFile(selection);
}

FeaturedModel::FeaturedModel()
{
    const static QUrl url = featuredURL();
    if (url.isEmpty() || url.isLocalFile()) {
        // Read in place: no copy, no network
        *featuredCache = url.toLocalFile();
        refresh();
        return;
    }

    const QString dir = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    QDir().mkpath(dir);

    const QString fileName = url.fileName();
    *featuredCache = dir + QLatin1Char('/') + fileName;
    const bool shouldBlock = !QFileInfo::exists(*featuredCache);
    auto *fetchJob = KIO::storedGet(url, KIO::NoReload, KIO::HideProgressInfo);
    if (shouldBlock) {
        acquireFetching(true);
    }
    connect(fetchJob, &KIO::StoredTransferJob::result, this, [this, fetchJob, shouldBlock]() {
        const auto dest = qScopeGuard([this, shouldBlock] {
            if (shouldBlock) {
                acquireFetching(false);
            }
            refresh();
        });
        if (fetchJob->error() != 0)
            return;

        QFile f(*featuredCache);
        if (!f.open(QIODevice::WriteOnly))
            qCWarning(DISCOVER_LOG) << "could not open" << *featuredCache << f.errorString();
        f.write(fetchJob->data());
        f.close();
    });
    if (!shouldBlock) {
        refresh();
    }
}

void FeaturedModel::refresh()
{
    if (featuredCache->isEmpty()) {
        return;
    }
    QFile f(*featuredCache);
    if (!f.open(QIODevice::ReadOnly)) {
        qCWarning(DISCOVER_LOG) << "couldn't open file" << *featuredCache << f.errorString();
        return;
    }
    // The file shipped is 2 kB; nobody needs more than 64 kB
    const QStringList selection = parseSelection(f.read(64 * 1024));
    if (selection != m_selection) {
        qCInfo(DISCOVER_LOG) << "Selection:" << selection.size() << "applications from" << *featuredCache;
        m_selection = selection;
        Q_EMIT selectionChanged();
    }

    // usually only useful if launching just fwupd or kns backends
    if (!currentApplicationBackend())
        return;

    // The rows of this model, as in Discover: the same applications looked up in the preferred source only
    acquireFetching(true);
    const auto dest = qScopeGuard([this] {
        acquireFetching(false);
    });
    setUris(kTransform<QVector<QUrl>>(selection, [](const QString &uri) {
        return QUrl(uri);
    }));
}

#include "moc_FeaturedModel.cpp"
