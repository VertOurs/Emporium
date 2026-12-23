/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include "DummyResource.h"
#include <QHash>
#include <resources/AbstractResourcesBackend.h>

/**
 * For the keyboard paths of tools/tests/interactions.qml only: one more
 * application of the dummy backend, whose name is the text of the variable
 * EMPORIUM_DUMMY_MARKUP, for example a name that holds an HTML tag. Its
 * summary holds the same text (DummyResource::comment() ends with the name).
 *
 * The name and the summary of an application come from a catalogue (Flathub,
 * a Flatpak repository someone added, a mirror of the distribution): whoever
 * publishes there writes them. The interface must show them as they are
 * written and never read them as rich text: a tag in a name would otherwise
 * be obeyed, and an image it names fetched from the network without a click
 * (lot 16, point 2). The keyboard path that looks at this application checks
 * it.
 *
 * The list of changes of its update holds the same tag, with "changelog" in
 * place of "markup" (the address of the image then says which text asked for
 * it), under a heading, and a sentence after it (lot 17, point 7).
 *
 * Without the variable nothing changes. The variable is read from the
 * environment of the user who starts the program; its text is cut to
 * maxLength characters. The application is installed and has an update, so
 * that the Installed and the Updates pages list it too; its address is
 * dummy://dummy.markup.
 */
namespace DummyMarkup
{
constexpr int maxLength = 200;

inline QString markupName()
{
    return qEnvironmentVariable("EMPORIUM_DUMMY_MARKUP").left(maxLength);
}

inline void addToChangelog(QString &changelog, const QString &name)
{
    if (name.isEmpty() || name != markupName()) {
        return;
    }
    changelog.prepend(QLatin1String("<h3>3.0</h3><p>") + QString(name).replace(QLatin1String("markup"), QLatin1String("changelog"))
                      + QLatin1String("</p><p>What the publisher says of this version.</p>"));
}

inline void addTo(QHash<QString, DummyResource *> &resources, AbstractResourcesBackend *backend)
{
    const QString name = markupName();
    if (name.isEmpty()) {
        return;
    }
    auto resource = new DummyResource(name, AbstractResource::Application, backend);
    resource->setSize(123);
    resource->setState(AbstractResource::Upgradeable);
    resources.insert(QStringLiteral("dummy markup"), resource);
    QObject::connect(resource, &DummyResource::stateChanged, backend, &AbstractResourcesBackend::updatesCountChanged);
    qInfo() << "DummyMarkup: one more application, named by EMPORIUM_DUMMY_MARKUP (" << name.size() << "characters )";
}
}
