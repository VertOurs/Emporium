/*
 *   SPDX-FileCopyrightText: 2016 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <PackageKit/Transaction>
#include <resources/AbstractSourcesBackend.h>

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
    void showAlignmentMessage(const QStringList &missingIds, const QStringList &sections);
    void enableRepositories(QStringList ids);
    void showWorkingMessage(const QString &text);
    void refreshAfterEnabling();
    bool m_alignmentMessageShown = false;
    // From the click on "Enable" to the end of the refresh that follows: the
    // warning is not shown again in between (each enabled repository makes
    // PackageKit announce a new list, and the comparison ran again)
    bool m_enablingRepositories = false;
    int m_repositoriesToEnable = 0;

    PKSourcesModel *m_sources;
    QVariantList m_actions;
};
