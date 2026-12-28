/*
 *   SPDX-FileCopyrightText: 2016 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <PackageKit/Transaction>
#include <resources/AbstractSourcesBackend.h>

class DiscoverAction;
class QStandardItem;
class PKSourcesModel;

class PackageKitSourcesBackend : public AbstractSourcesBackend
{
    Q_OBJECT
public:
    PackageKitSourcesBackend(AbstractResourcesBackend *parent);

    QString idDescription() override;

    bool supportsAdding() const override
    {
        return false;
    }
    bool addSource(const QString &id) override;
    bool removeSource(const QString &id) override;

    QAbstractItemModel *sources() override;
    QVariantList actions() const override;

    void transactionError(PackageKit::Transaction::Error, const QString &message);

private:
    void resetSources();
    void addRepositoryDetails(const QString &id, const QString &description, bool enabled);
    QStandardItem *findItemForId(const QString &id) const;

    // Emporium: repositories on for urpmi and off for dnf (UrpmiMedia.h)
    void checkUrpmiAlignment();
    void showAlignment(const QStringList &missingIds, const QStringList &sections);
    void enableRepositories(QStringList ids);
    void showWorkingMessage(const QString &text);
    void workingIsOver();
    void refreshAfterEnabling();
    void enablingEnded();
    // The button of the warning, made once, and what it enables (lot 21)
    DiscoverAction *m_enableAction = nullptr;
    QStringList m_missingRepositories;
    // From the click on "Enable" to the end of the refresh that follows: the message of the
    // work shows (each enabled repository makes PackageKit announce a new list, and the
    // comparison runs again)
    bool m_enablingRepositories = false;
    qsizetype m_repositoriesToEnable = 0;

    PKSourcesModel *m_sources;
    QVariantList m_actions;
};
