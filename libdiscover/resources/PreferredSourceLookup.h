/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

// Included at the end of ResourcesProxyModel.cpp (a file of KDE), which has
// installedKey() and the headers used here.

#include <QPointer>

/**
 * Emporium (lot 14): one rule for every application. An application that
 * is not installed and that two sources have is shown from the preferred
 * source, also when only the other source answered the search.
 *
 * A list keeps one entry per application among the entries its question
 * found (removeDuplicates()). The sources answer a search each from its own
 * text: for the French word "jeu", Mageia finds 0 A.D. (its summary is
 * translated) and Flathub does not. The list then showed "0 A.D." from
 * Mageia, with the label of the source, while the same application typed by
 * its name was shown from Flathub (owner's acceptance test of 2026-12-16,
 * Mageia 10, Flatpak the preferred source).
 *
 * addResources() calls lookForPreferredSource() with the rows it has just
 * added. For each row PreferredDuplicate::asksPreferredSource() accepts, the
 * preferred source is asked for that application by its address
 * (AbstractResource::url(): the identifier and those it provides), as the
 * page of an application asks for its other sources. An answer that is the
 * same application (PreferredDuplicate::sameApplication()) and that the
 * list may show (its origin and state filters) takes the place of the row.
 *
 * Bounded: a row is asked about once, and a list asks at most
 * PreferredDuplicate::Questions::MaximumQuestions times until its question
 * changes; the rows are sorted, so the first ones are asked first. Each
 * replacement is logged at info level.
 */
class PreferredSourceQuestions : public QObject
{
public:
    explicit PreferredSourceQuestions(ResourcesProxyModel *model)
        : QObject(model)
    {
        setObjectName(name());
        // A new question of the list: what was asked no longer counts
        connect(model, &ResourcesProxyModel::busyChanged, this, [this, model] {
            if (model->isBusy()) {
                asked.reset();
            }
        });
    }

    static QString name()
    {
        return QStringLiteral("emporiumPreferredSourceQuestions");
    }

    PreferredDuplicate::Questions asked;
};

void ResourcesProxyModel::lookForPreferredSource(const QVector<StreamResult> &added)
{
    AbstractResourcesBackend *preferred = ResourcesModel::global()->currentApplicationBackend();
    if (m_filters.allBackends || !preferred) {
        return;
    }
    auto keysOf = [](const QSet<QString> &ids) {
        QStringList keys;
        for (const QString &id : ids) {
            keys += installedKey(id);
        }
        return keys;
    };

    // The preferred source is asked for the application of this row; its answer, if it is the
    // same application and the list may show it, takes the place of the row
    auto ask = [this, preferred, keysOf](AbstractResource *row) {
        AbstractResourcesBackend::Filters question;
        question.resourceUrl = row->url();
        ResultsStream *stream = preferred->search(question);
        const QPointer<AbstractResource> shown(row);
        connect(stream, &ResultsStream::resourcesFound, this, [this, shown, keysOf](const QVector<StreamResult> &answers) {
            // The row may be gone, or taken by its installed source meanwhile
            const auto at = shown ? indexOf(shown) : -1;
            if (at < 0 || shown->isInstalled()) {
                return;
            }
            AbstractResourcesBackend *preferredNow = ResourcesModel::global()->currentApplicationBackend();
            const QString key = installedKey(shown->appstreamId());
            const QStringList providedKeys = keysOf(shown->alternativeAppstreamIds());
            // What the list may show of another source: its origin and its state. The words of
            // the search and the category are those of the row that is there.
            AbstractResourcesBackend::Filters ofTheList = m_filters;
            ofTheList.category = nullptr;
            ofTheList.mimetype.clear();
            ofTheList.extends.clear();
            for (const StreamResult &answer : answers) {
                AbstractResource *candidate = answer.resource;
                // From the preferred source, the same application, not listed already (there
                // would be nothing to put in its place), and wanted by the list
                const bool takesThePlace = candidate != shown && candidate->backend() == preferredNow && !candidate->appstreamId().isEmpty()
                    && PreferredDuplicate::sameApplication(key,
                                                           providedKeys,
                                                           installedKey(candidate->appstreamId()),
                                                           keysOf(candidate->alternativeAppstreamIds()))
                    && indexOf(candidate) < 0 && ofTheList.shouldFilter(candidate) && PreferredDuplicate::replaces(candidate, shown, preferredNow);
                if (takesThePlace) {
                    qCInfo(LIBDISCOVER_LOG) << "ResourcesProxyModel:" << shown->name() << "is also in" << candidate->displayOrigin()
                                            << ", the preferred source - shown instead of the entry from" << shown->displayOrigin();
                    m_displayedResources[at].resource = candidate;
                    const QModelIndex position = index(at, 0);
                    Q_EMIT dataChanged(position, position);
                    return;
                }
            }
        });
    };

    // The only child with that name is the one made here (no Q_OBJECT: found as a QObject)
    auto questions = static_cast<PreferredSourceQuestions *>(findChild<QObject *>(PreferredSourceQuestions::name(), Qt::FindDirectChildrenOnly));
    if (!questions) {
        questions = new PreferredSourceQuestions(this);
    }
    for (const StreamResult &result : added) {
        AbstractResource *row = result.resource;
        // Not listed: another source of the same application took its place
        const bool worthAsking =
            PreferredDuplicate::asksPreferredSource(m_filters.allBackends, true, row->backend() == preferred, row->isInstalled(), !row->appstreamId().isEmpty())
            && indexOf(row) >= 0;
        if (worthAsking && questions->asked.take(row)) {
            ask(row);
        }
    }
    if (questions->asked.saysFull()) {
        qCInfo(LIBDISCOVER_LOG) << "ResourcesProxyModel: the preferred source was asked about" << PreferredDuplicate::Questions::MaximumQuestions
                                << "rows of this list - the other rows stay as they are";
    }
}
