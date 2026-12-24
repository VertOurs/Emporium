/*
 *   SPDX-FileCopyrightText: 2016 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#include "PackageKitSourcesBackend.h"
#include "PackageKitBackend.h"
#include "PackageKitBusy.h"
#include "UrpmiMedia.h"
#include "libdiscover_backend_packagekit_debug.h"
#include "config-paths.h"
#include <KDesktopFile>
#include <KIO/ApplicationLauncherJob>
#include <KLocalizedString>
#include <PackageKit/Daemon>
#include <QDebug>
#include <QFile>
#include <QSysInfo>
#include <QTimer>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardItemModel>
#include <resources/AbstractResourcesBackend.h>
#include <resources/DiscoverAction.h>
#include <resources/SourcesModel.h>

class PKSourcesModel : public QStandardItemModel
{
public:
    explicit PKSourcesModel(PackageKitSourcesBackend *backend)
        : QStandardItemModel(backend)
        , m_backend(backend)
    {
    }

    bool setData(const QModelIndex &index, const QVariant &value, int role) override
    {
        auto item = itemFromIndex(index);
        if (!item) {
            return false;
        }

        switch (role) {
        case Qt::CheckStateRole: {
            PackageKitBusy::repoEnable(m_backend, item->data(AbstractSourcesBackend::IdRole).toString(), value.toInt() == Qt::Checked); // Emporium: see PackageKitBusy.h
            return true;
        }
        }
        item->setData(value, role);
        return true;
    }

private:
    PackageKitSourcesBackend *m_backend;
};

static DiscoverAction *createActionForService(const QString &servicePath, PackageKitSourcesBackend *backend)
{
    DiscoverAction *action = new DiscoverAction(backend);
    KDesktopFile parser(servicePath);
    action->setIconName(parser.readIcon());
    action->setText(parser.readName());
    action->setToolTip(parser.readComment());
    QObject::connect(action, &DiscoverAction::triggered, action, [backend, servicePath]() {
        KService::Ptr service = KService::serviceByStorageId(servicePath);
        if (!service) {
            qWarning() << "Failed to find service" << servicePath;
            return;
        }

        auto *job = new KIO::ApplicationLauncherJob(service);
        QObject::connect(job, &KJob::finished, backend, [backend, service](KJob *job) {
            if (job->error()) {
                Q_EMIT backend->passiveMessage(i18n("Failed to start '%1': %2", service->name(), job->errorString()));
            }
        });
        job->start();
    });
    return action;
}

PackageKitSourcesBackend::PackageKitSourcesBackend(AbstractResourcesBackend *parent)
    : AbstractSourcesBackend(parent)
    , m_sources(new PKSourcesModel(this))
{
    connect(PackageKit::Daemon::global(), &PackageKit::Daemon::repoListChanged, this, &PackageKitSourcesBackend::resetSources);
    connect(SourcesModel::global(), &SourcesModel::showingNow, this, &PackageKitSourcesBackend::resetSources);

    // Kubuntu-based
    auto addNativeSourcesManager = [this](const QString &file) {
        auto service = PackageKitBackend::locateService(file);
        if (!service.isEmpty()) {
            m_actions += QVariant::fromValue<QObject *>(createActionForService(service, this));
        }
    };

    // New Ubuntu
    addNativeSourcesManager(QStringLiteral("software-properties-qt.desktop"));

    // Old Ubuntu
    addNativeSourcesManager(QStringLiteral("software-properties-kde.desktop"));

    // OpenSuse
    addNativeSourcesManager(QStringLiteral("YaST2/sw_source.desktop"));

    // Emporium: compare with urpmi once the backend is up, and again whenever
    // the repositories of PackageKit change (for instance after "Enable")
    QTimer::singleShot(0, this, &PackageKitSourcesBackend::checkUrpmiAlignment);
    connect(PackageKit::Daemon::global(), &PackageKit::Daemon::repoListChanged, this, &PackageKitSourcesBackend::checkUrpmiAlignment);
}

void PackageKitSourcesBackend::checkUrpmiAlignment()
{
    if (PackageKitBusy::later(this, "urpmiAlignment", [this] { checkUrpmiAlignment(); })) return; // Emporium: see PackageKitBusy.h
    // Written by root, readable by everyone; see UrpmiMedia.h
    QFile file(QStringLiteral("/etc/urpmi/urpmi.cfg"));
    if (!file.exists()) {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: no" << file.fileName() << "- nothing to compare";
        return;
    }
    if (file.size() > UrpmiMedia::maxFileSize || !file.open(QIODevice::ReadOnly)) {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: cannot read" << file.fileName() << "or larger than" << UrpmiMedia::maxFileSize << "bytes, skipped";
        return;
    }
    const auto scanned = UrpmiMedia::scan(file.read(UrpmiMedia::maxFileSize), QSysInfo::currentCpuArchitecture());
    const auto wanted = scanned.repositories;
    if (wanted.isEmpty()) {
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG).noquote() << "urpmi alignment:" << UrpmiMedia::nothingToAlign(scanned);
        showAlignmentMessage({}, {});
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
    connect(transaction, &PackageKit::Transaction::finished, this, [this, wanted, states] {
        QStringList missing;
        QStringList sections;
        for (const auto &repository : wanted) {
            // A repository dnf does not know is left alone: nothing to enable
            if (states->contains(repository.dnfId) && !states->value(repository.dnfId)) {
                missing << repository.dnfId;
                if (!sections.contains(repository.section)) {
                    sections << repository.section;
                }
            }
        }
        QStringList wantedIds;
        for (const auto &repository : wanted) {
            wantedIds << repository.dnfId;
        }
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: on for urpmi" << wantedIds << "- off for dnf" << missing;
        showAlignmentMessage(missing, sections);
    });
}

void PackageKitSourcesBackend::showAlignmentMessage(const QStringList &missingIds, const QStringList &sections)
{
    if (m_enablingRepositories) {
        // the message of the work in progress stays until the end
        return;
    }
    if (missingIds.isEmpty()) {
        if (m_alignmentMessageShown) {
            m_alignmentMessageShown = false;
            Q_EMIT resourcesBackend()->inlineMessageChanged({});
        }
        return;
    }

    QStringList names;
    for (const QString &section : sections) {
        // The names of the media in Mageia's tools, the same in every language
        names << (section == QLatin1String("tainted") ? QStringLiteral("Tainted") : QStringLiteral("Nonfree"));
    }
    auto enable = new DiscoverAction(QStringLiteral("emblem-checked"), i18ndc("emporium", "@action:button", "Enable for Emporium"), this);
    connect(enable, &DiscoverAction::triggered, this, [this, missingIds] {
        // a second click while the first one runs does nothing
        if (!m_enablingRepositories) {
            m_enablingRepositories = true;
            m_repositoriesToEnable = missingIds.size();
            enableRepositories(missingIds);
        }
    });
    const QString text = i18ndc("emporium",
                                "@info %1 is a list of repository names such as Tainted, Nonfree",
                                "Repositories used by urpmi, the tool of Mageia's update applet, are off for Emporium: %1. Updates installed from Emporium can then replace their packages with other builds.",
                                names.join(QStringLiteral(", ")));
    m_alignmentMessageShown = true;
    Q_EMIT resourcesBackend()->inlineMessageChanged(QSharedPointer<InlineMessage>::create(InlineMessage::Warning, QStringLiteral("dialog-warning"), text, enable));
}

void PackageKitSourcesBackend::showWorkingMessage(const QString &text)
{
    m_alignmentMessageShown = true;
    Q_EMIT resourcesBackend()->inlineMessageChanged(QSharedPointer<InlineMessage>::create(InlineMessage::Information, QStringLiteral("view-refresh"), text));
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
        m_enablingRepositories = false;
        qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: refresh over, comparing again";
        checkUrpmiAlignment();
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
    if (PackageKitBusy::later(this, "enableRepositories", [this, ids] { enableRepositories(ids); })) return; // Emporium: see PackageKitBusy.h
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
            m_enablingRepositories = false;
            qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "urpmi alignment: stopped, exit" << exit;
            // back to the warning, with its button, for another try
            checkUrpmiAlignment();
            return;
        }
        enableRepositories(ids);
    });
}

QString PackageKitSourcesBackend::idDescription()
{
    return i18n("Repository URL:");
}

QStandardItem *PackageKitSourcesBackend::findItemForId(const QString &id) const
{
    for (int i = 0, c = m_sources->rowCount(); i < c; ++i) {
        auto it = m_sources->item(i);
        if (it->data(AbstractSourcesBackend::IdRole).toString() == id) {
            return it;
        }
    }
    return nullptr;
}

void PackageKitSourcesBackend::addRepositoryDetails(const QString &id, const QString &description, bool enabled)
{
    bool add = false;
    QStandardItem *item = findItemForId(id);

    if (!item) {
        item = new QStandardItem(description);
        if (PackageKit::Daemon::backendName() == QLatin1String("aptcc")) {
            QRegularExpression exp(QStringLiteral("^/etc/apt/sources.list.d/(.+?).list:.*"));

            auto matchIt = exp.globalMatch(id);
            if (matchIt.hasNext()) {
                auto match = matchIt.next();
                item->setData(match.captured(1), Qt::ToolTipRole);
            }
        }
        item->setCheckable(PackageKit::Daemon::roles() & PackageKit::Transaction::RoleRepoEnable);
        add = true;
    }
    item->setData(id, IdRole);
    item->setCheckState(enabled ? Qt::Checked : Qt::Unchecked);
    item->setEnabled(true);

    if (add) {
        m_sources->appendRow(item);
    }
}

QAbstractItemModel *PackageKitSourcesBackend::sources()
{
    return m_sources;
}

bool PackageKitSourcesBackend::addSource(const QString & /*id*/)
{
    return false;
}

bool PackageKitSourcesBackend::removeSource(const QString &id)
{
    if (PackageKitBusy::later(this, nullptr, [this, id] { removeSource(id); })) return false; // Emporium: see PackageKitBusy.h
    auto transaction = PackageKit::Daemon::global()->repoRemove(id, false);
    connect(transaction, &PackageKit::Transaction::errorCode, this, &PackageKitSourcesBackend::transactionError);
    return false;
}

QVariantList PackageKitSourcesBackend::actions() const
{
    return m_actions;
}

void PackageKitSourcesBackend::resetSources()
{
    if (PackageKitBusy::later(this, "getRepoList", [this] { resetSources(); })) return; // Emporium: see PackageKitBusy.h
    disconnect(SourcesModel::global(), &SourcesModel::showingNow, this, &PackageKitSourcesBackend::resetSources);
    for (int i = 0, count = m_sources->rowCount(); i < count; ++i) {
        m_sources->item(i, 0)->setEnabled(false);
    }
    auto transaction = PackageKit::Daemon::global()->getRepoList();
    connect(transaction, &PackageKit::Transaction::repoDetail, this, &PackageKitSourcesBackend::addRepositoryDetails);
    connect(transaction, &PackageKit::Transaction::errorCode, this, &PackageKitSourcesBackend::transactionError);
    connect(transaction, &PackageKit::Transaction::finished, this, [this] {
        for (int i = 0; i < m_sources->rowCount();) {
            if (!m_sources->item(i, 0)->isEnabled()) {
                m_sources->removeRow(i);
            } else {
                ++i;
            }
        }
    });
}

void PackageKitSourcesBackend::transactionError(PackageKit::Transaction::Error error, const QString &message)
{
    Q_EMIT passiveMessage(message);
    qWarning() << "Transaction error: " << error << message << sender();
}

#include "moc_PackageKitSourcesBackend.cpp"
