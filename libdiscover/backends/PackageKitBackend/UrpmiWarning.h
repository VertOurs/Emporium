/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

// Included at the end of PackageKitSourcesBackend.cpp (a file of KDE), which has
// the other headers used here.
#include "InlineMessages.h"
#include "UrpmiAlignment.h"
#include "UrpmiMedia.h"

/**
 * Emporium: the warning about the Tainted and Nonfree repositories that are on
 * for urpmi and off for dnf, hence for Emporium, and its button "Enable for
 * Emporium" (lot 9; UrpmiMedia.h says why and reads urpmi.cfg). These methods of
 * PackageKitSourcesBackend were in the file of KDE until lot 21.
 *
 * Lot 21 (docs/internal/STATE.md; V1 audit, CPP-08): the warning stays until a
 * comparison that was really made says that nothing is off (UrpmiAlignment.h),
 * whatever the refreshes do meanwhile (InlineMessages.h). It has one button,
 * made once, which enables what the last comparison found.
 *
 * Who writes what is read here: urpmi.cfg is written by root and readable by
 * everyone (at most UrpmiMedia::maxFileSize bytes); the list of the repositories
 * comes from packagekitd, a daemon of root on the system bus (at most 10000).
 */
void PackageKitSourcesBackend::checkUrpmiAlignment()
{
    if (PackageKitBusy::later(this, "urpmiAlignment", [this] {
            checkUrpmiAlignment();
        }))
        return;
    // Written by root, readable by everyone; see UrpmiMedia.h
    QFile file(QStringLiteral("/etc/urpmi/urpmi.cfg"));
    if (!file.exists()) {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: no" << file.fileName() << "- nothing to compare";
        showAlignment({}, {});
        return;
    }
    if (file.size() > UrpmiMedia::maxFileSize || !file.open(QIODevice::ReadOnly)) {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: cannot read" << file.fileName() << "or larger than" << UrpmiMedia::maxFileSize
                                                   << "bytes, skipped";
        workingIsOver();
        return;
    }
    const auto scanned = UrpmiMedia::scan(file.read(UrpmiMedia::maxFileSize), QSysInfo::currentCpuArchitecture());
    const auto wanted = scanned.repositories;
    if (wanted.isEmpty()) {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG).noquote() << "urpmi alignment:" << UrpmiMedia::nothingToAlign(scanned);
        showAlignment({}, {});
        return;
    }

    auto states = QSharedPointer<QHash<QString, bool>>::create();
    auto transaction = PackageKit::Daemon::global()->getRepoList();
    connect(transaction, &PackageKit::Transaction::repoDetail, this, [states](const QString &id, const QString &, bool enabled) {
        // a few hundred at most on Mageia (debug, source, 32-bit variants)
        if (states->size() < 10000) {
            states->insert(id, enabled);
        }
    });
    connect(transaction, &PackageKit::Transaction::finished, this, [this, wanted, states](PackageKit::Transaction::Exit exit) {
        const auto comparison = UrpmiAlignment::compare(wanted, *states, exit == PackageKit::Transaction::ExitSuccess);
        if (!comparison.made) {
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG)
                << "urpmi alignment: the list of the repositories did not come (" << exit << "), what the page says does not change";
            workingIsOver();
            return;
        }
        QStringList wantedIds;
        for (const auto &repository : wanted) {
            wantedIds << repository.dnfId;
        }
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: on for urpmi" << wantedIds << "- off for dnf" << comparison.missing;
        showAlignment(comparison.missing, comparison.sections);
    });
}

// What a comparison that was made says. The warning stays until one says that
// nothing is off; the message of the work in progress goes after it, so that the warning
// does not show in between.
void PackageKitSourcesBackend::showAlignment(const QStringList &missingIds, const QStringList &sections)
{
    m_missingRepositories = missingIds;
    if (missingIds.isEmpty()) {
        InlineMessages::withdraw(resourcesBackend(), InlineMessages::Name::UrpmiAlignment);
        workingIsOver();
        return;
    }

    QStringList names;
    for (const QString &section : sections) {
        // The names of the media in Mageia's tools, the same in every language
        names << (section == QLatin1String("tainted") ? QStringLiteral("Tainted") : QStringLiteral("Nonfree"));
    }
    if (!m_enableAction) {
        m_enableAction = new DiscoverAction(QStringLiteral("emblem-checked"), i18ndc("emporium", "@action:button", "Enable for Emporium"), this);
        connect(m_enableAction, &DiscoverAction::triggered, this, [this] {
            // a second click while the first one runs does nothing
            if (!m_enablingRepositories && !m_missingRepositories.isEmpty()) {
                m_enablingRepositories = true;
                m_repositoriesToEnable = m_missingRepositories.size();
                enableRepositories(m_missingRepositories);
            }
        });
    }
    // In one piece, for tools/check-po.py
    // clang-format off
    const QString text = i18ndc("emporium",
                                "@info %1 is a list of repository names such as Tainted, Nonfree",
                                "Repositories used by urpmi, the tool of Mageia's update applet, are off for Emporium: %1. Updates installed from Emporium can then replace their packages with other builds.",
                                names.join(QStringLiteral(", ")));
    // clang-format on
    InlineMessages::show(resourcesBackend(),
                         InlineMessages::Name::UrpmiAlignment,
                         QSharedPointer<InlineMessage>::create(InlineMessage::Warning, QStringLiteral("dialog-warning"), text, m_enableAction));
    workingIsOver();
}

void PackageKitSourcesBackend::showWorkingMessage(const QString &text)
{
    InlineMessages::show(resourcesBackend(),
                         InlineMessages::Name::Working,
                         QSharedPointer<InlineMessage>::create(InlineMessage::Information, QStringLiteral("view-refresh"), text));
}

void PackageKitSourcesBackend::workingIsOver()
{
    if (!m_enablingRepositories) {
        InlineMessages::withdraw(resourcesBackend(), InlineMessages::Name::Working);
    }
}

// The work is over, done or not. Its message goes with the comparison that
// follows, or after 30 s if packagekitd does not answer: the warning is then back.
void PackageKitSourcesBackend::enablingEnded()
{
    m_enablingRepositories = false;
    QTimer::singleShot(30 * 1000, this, &PackageKitSourcesBackend::workingIsOver);
    checkUrpmiAlignment();
}

void PackageKitSourcesBackend::refreshAfterEnabling()
{
    qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: repositories enabled, refreshing the package lists";
    showWorkingMessage(i18n("Refreshing Cache…"));
    auto backend = resourcesBackend();
    auto done = QSharedPointer<bool>::create(false);
    auto finish = [this, done] {
        if (*done) {
            return;
        }
        *done = true;
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: refresh over, comparing again";
        enablingEnded();
    };
    // The refresh is over when the progress of the backend is back to 100
    // (PackageKitBackend::fetchingUpdatesProgress); ten minutes at most, in
    // case that signal never comes
    auto connection = QSharedPointer<QMetaObject::Connection>::create();
    *connection = connect(backend, &AbstractResourcesBackend::fetchingUpdatesProgressChanged, this, [backend, finish, connection] {
        if (backend->fetchingUpdatesProgress() >= 100) {
            disconnect(*connection);
            finish();
        }
    });
    QTimer::singleShot(10 * 60 * 1000, this, finish);
    backend->checkForUpdates();
}

void PackageKitSourcesBackend::enableRepositories(QStringList ids)
{
    // One after the other: polkit asks for the password once and keeps it
    // for the next ones (auth_admin_keep), instead of several dialogs at once
    if (ids.isEmpty()) {
        refreshAfterEnabling();
        return;
    }
    if (PackageKitBusy::later(this, "enableRepositories", [this, ids] {
            enableRepositories(ids);
        }))
        return;
    showWorkingMessage(i18ndc("emporium",
                              "@info %1 and %2 are numbers",
                              "Enabling the repositories for Emporium (%1 of %2)…",
                              m_repositoriesToEnable - ids.size() + 1,
                              m_repositoriesToEnable));
    const QString id = ids.takeFirst();
    qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: enabling" << id;
    auto transaction = PackageKit::Daemon::global()->repoEnable(id, true);
    connect(transaction, &PackageKit::Transaction::errorCode, this, &PackageKitSourcesBackend::transactionError);
    connect(transaction, &PackageKit::Transaction::finished, this, [this, ids](PackageKit::Transaction::Exit exit) {
        if (exit != PackageKit::Transaction::ExitSuccess) {
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: stopped, exit" << exit;
            // back to the warning, with its button, for another try
            enablingEnded();
            return;
        }
        enableRepositories(ids);
    });
}
