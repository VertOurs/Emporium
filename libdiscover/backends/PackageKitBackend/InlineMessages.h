/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "InlineMessagesPolicy.h"
#include "libdiscover_backend_packagekit_debug.h"
#include <QHash>
#include <QSharedPointer>
#include <resources/AbstractResourcesBackend.h>

/**
 * Emporium (lot 21, docs/internal/STATE.md): the messages above the pages
 * that come from the PackageKit backend, each under its own name.
 *
 * Discover has one message, the last one a backend emitted
 * (ResourcesModel::setInlineMessage()), and an empty one takes away whatever
 * is there. Every refresh emitted an empty one (it takes back the offer of a
 * new version of the system): the warning about the repositories of urpmi
 * left the screen 4 s after the start, and the end of the support of the
 * system would have as well.
 *
 * So every inlineMessageChanged() of this backend goes through show() and
 * withdraw(): a message only takes itself away, and what is still to be said
 * shows again. A message that is already there is not emitted again, so that
 * it does not blink. The order is the one of InlineMessagesPolicy::Name.
 *
 * Nothing here is read from outside the program: the texts are made by the
 * callers.
 */
namespace InlineMessages
{
using InlineMessagesPolicy::Name;

inline InlineMessagesPolicy::Table<QSharedPointer<InlineMessage>> &table(AbstractResourcesBackend *backend)
{
    static QHash<const QObject *, InlineMessagesPolicy::Table<QSharedPointer<InlineMessage>>> s_tables;
    if (!s_tables.contains(backend)) {
        QObject::connect(backend, &QObject::destroyed, [backend] {
            s_tables.remove(backend);
        });
    }
    return s_tables[backend];
}

inline void emitTop(AbstractResourcesBackend *backend)
{
    const auto top = table(backend).top();
    qCInfo(LIBDISCOVER_BACKEND_PACKAGEKIT_LOG) << "InlineMessages: now shown:" << (top ? top->message : QStringLiteral("nothing"));
    Q_EMIT backend->inlineMessageChanged(top);
}

inline void show(AbstractResourcesBackend *backend, Name name, const QSharedPointer<InlineMessage> &message)
{
    const QString identity = QStringLiteral("%1 %2 %3 %4").arg(int(message->type)).arg(message->actions.size()).arg(message->iconName, message->message);
    // Kept until the page has the next one: a message that goes away first leaves the page empty
    const auto before = table(backend).top();
    if (table(backend).show(name, identity, message)) {
        emitTop(backend);
    }
}

inline void withdraw(AbstractResourcesBackend *backend, Name name)
{
    const auto before = table(backend).top();
    if (table(backend).withdraw(name)) {
        emitTop(backend);
    }
}
}
