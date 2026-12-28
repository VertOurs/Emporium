/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

// Included at the end of PackageKitBackend.cpp (a file of KDE), which has
// the headers used here.

/**
 * Emporium (lot 21, V1 audit, CPP-01): a refresh of the lists, and the list of
 * the updates, end after 15 minutes at the latest.
 *
 * PackageKit-Qt ends a transaction when packagekitd says so, or stops. Nothing
 * ends it when packagekitd is still there and says nothing more: the Updates
 * page stayed on "Fetching updates…", every other call waited for the end of
 * the refresh, and "Refresh" could not be pressed (measured with a
 * packagekitd stopped by a signal). PackageKit gives no percentage during a
 * refresh, so there is no sign of life to listen to: only the time counts.
 *
 * Only these two, which read. An installation, a removal, an update or a
 * change of a repository can last, and is never given up.
 *
 * At the limit, the search ends as one that failed: "Could not check for
 * updates", the list that was known stays, the calls that waited are made
 * (PackageKitBusy::giveUp()), a window only if the user asked for that check.
 * The transaction is not cancelled, only no longer listened to: neither its
 * errors nor its packages count, and its end cannot be taken for the end of
 * the one that came after it. It may still end well, on a very slow network:
 * the updates are then listed, once, and the failure is no longer said; if
 * another search runs, that one says what there is.
 *
 * EMPORIUM_SEARCH_LIMIT_S shortens the limit on a test bench
 * (PackageKitBusyPolicy::searchLimitMs()).
 */
void PackageKitBackend::limitSearch(PackageKit::Transaction *search, bool isRefresh)
{
    static const qint64 limitMs = [] {
        const QString variable = qEnvironmentVariable("EMPORIUM_SEARCH_LIMIT_S");
        const qint64 ms = PackageKitBusyPolicy::searchLimitMs(variable);
        if (!variable.isEmpty()) {
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG)
                << "SearchLimit: EMPORIUM_SEARCH_LIMIT_S is set, for a test bench: a search is given up after" << ms / 1000 << "s";
        }
        return ms;
    }();

    // Dies with the transaction, which PackageKit-Qt deletes once it has ended
    auto timer = new QTimer(search);
    timer->setSingleShot(true);
    connect(search, &PackageKit::Transaction::finished, timer, &QTimer::stop);
    connect(timer, &QTimer::timeout, this, [this, search, isRefresh, known = m_updatesPackageId, knownSecurity = m_hasSecurityUpdates] {
        qCWarning(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "SearchLimit:" << (isRefresh ? "the refresh of the lists" : "the list of the updates")
                                                      << "has not ended after" << limitMs / 1000 << "s: given up";
        disconnect(search, nullptr, this, nullptr);
        QDateTime startedAt;
        if (isRefresh) {
            startedAt = ForcedRefresh::failed();
        } else {
            // Emptied when the list started
            m_updatesPackageId = known;
            m_hasSecurityUpdates = knownSecurity;
            includePackagesToAdd();
        }
        const QString text =
            i18ndc("emporium", "@info the page of the updates, when the check could not be made, for instance without network", "Could not check for updates");
        if (RefreshOutcome::shows(this, isRefresh, text)) {
            transactionError(PackageKit::Transaction::ErrorInternalError, text);
        }
        // What setRefresher() does at the end of a transaction
        m_refresher = nullptr;
        m_updater->setProgressing(false);
        Q_EMIT fetchingUpdatesProgressChanged();
        PackageKitBusy::giveUp(search);
        if (isRefresh) {
            RefreshOutcome::refreshEnded(this, false);
            acquireFetching(false);
        } else {
            if (!m_isFetching) {
                Q_EMIT updatesCountChanged();
            }
            RefreshOutcome::listGivenUp(this);
        }
        connect(search, &PackageKit::Transaction::finished, this, [this, isRefresh, startedAt](PackageKit::Transaction::Exit exit) {
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "SearchLimit: what was given up has ended:" << exit;
            if (exit != PackageKit::Transaction::ExitSuccess) {
                return;
            }
            if (isRefresh) {
                ForcedRefresh::lateSuccess(startedAt);
                reloadCatalogIfChanged();
            }
            if (!m_refresher) {
                RefreshOutcome::lateSuccess(this);
                fetchUpdates();
            }
        });
    });
    timer->start(std::chrono::milliseconds(limitMs));
}
