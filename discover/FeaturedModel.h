/*
 *   SPDX-FileCopyrightText: 2016 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "AbstractAppsModel.h"

class FeaturedModel : public AbstractAppsModel
{
    Q_OBJECT
    // Emporium (2026): the applications of the selection, as appstream: URLs, in the order of the
    // file. The Explore page looks each one up in every source (see SelectionParser.h).
    Q_PROPERTY(QStringList selection READ selection NOTIFY selectionChanged)
public:
    FeaturedModel();
    ~FeaturedModel() override
    {
    }

    void refresh() override;

    QStringList selection() const
    {
        return m_selection;
    }

Q_SIGNALS:
    void selectionChanged();

private:
    QStringList m_selection;
};
