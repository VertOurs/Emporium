/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.discover as Discover

/*
 * Every error message Emporium shows, for the scripts of this directory:
 * what feeds the window "Update Issue", the messages of the sources and of
 * the tasks, the error page. seen() is emitted for each one, with the place
 * and the text, without markup and cut to 300 characters.
 */
Item {
    id: root

    signal seen(where: string, message: string)

    function report(where: string, text: var): void {
        root.seen(where, String(text ?? "").replace(/<[^>]*>/g, " ").replace(/\s+/g, " ").trim().slice(0, 300));
    }

    Connections {
        target: Discover.ResourcesModel
        function onPassiveMessage(message: string): void {
            root.report("Update Issue", message);
        }
    }

    Instantiator {
        model: Discover.TransactionModel

        delegate: Connections {
            required property Discover.Transaction transaction

            target: transaction
            function onPassiveMessage(message: string): void {
                root.report("Task", message);
            }
            function onDistroErrorMessage(message: string): void {
                root.report("Error dialog", message);
            }
        }
    }

    Instantiator {
        model: Discover.SourcesModel.sources

        delegate: Connections {
            required property Discover.AbstractSourcesBackend modelData

            target: modelData
            function onPassiveMessage(message: string): void {
                root.report("Sources", message);
            }
        }
    }

    Connections {
        target: app
        ignoreUnknownSignals: true
        function onUnableToFind(resid: string): void {
            root.report("Update Issue", `Unable to find resource: ${resid}`);
        }
        function onOpenErrorPage(errorMessage, errorExplanation, buttonText, buttonIcon, buttonUrl): void {
            root.report("Error page", `${errorMessage} ${errorExplanation}`);
        }
    }
}
