/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QDebug>
#include <resources/AbstractResource.h>
#include <resources/AbstractResourcesBackend.h>

/**
 * For the keyboard paths of tools/tests/interactions.qml only (lot 17, V1
 * audit, V1-TST-05): "Launch" on an application of the dummy backend is
 * written down, where a path can read it, instead of opening a web page as
 * Discover's dummy backend does. The backend then has the object name
 * "launched: <name of the application>".
 *
 * Only with the variable EMPORIUM_DUMMY_LAUNCHES set to a number other than
 * 0, which tools/check.sh does for that run; without it nothing changes. The
 * variable is read from the environment of the user who starts the program,
 * only as a number.
 */
namespace DummyLaunch
{
/// Returns true when it wrote the launch down: there is nothing to open
inline bool takesOver(const AbstractResource *resource)
{
    if (qEnvironmentVariableIntValue("EMPORIUM_DUMMY_LAUNCHES") == 0) {
        return false;
    }
    resource->backend()->setObjectName(QStringLiteral("launched: ") + resource->name());
    qInfo() << "DummyLaunch: the backend was asked to launch" << resource->name();
    return true;
}
}
