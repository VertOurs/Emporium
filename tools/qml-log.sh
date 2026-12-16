#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Raphaël Perrin
# SPDX-License-Identifier: BSD-3-Clause
#
# What tools/check.sh and tools/check-real.sh take for a QML error in the log
# of a run of Emporium, and the warnings they accept. Sourced, not run.

# Anything Qt reports about a QML file, or a failure to create the window.
QML_ERROR_PATTERN='\.qml:[0-9]+|is not a type|is not installed|Failed to create main window|Failed to import|QQmlComponent|Component is not ready'

# Accepted warnings. Each pattern names the file the message is located in, so
# that the same message somewhere else is still an error.
#
# The ones located in upstream or Kirigami files are also printed by an
# unmodified Discover 6.5.5 on Plasma 6.5 / KF 6.22 (checked by running a
# pristine v6.5.5 build the same way). The ones located in Souk*.qml files
# are the same Kirigami defects, raised by the same components where the
# pages of Emporium use them; each line says which upstream location it
# mirrors.
KNOWN_WARNINGS=(
    # Kirigami.Dialog and Kirigami.OverlaySheet position and size themselves
    # with bindings that Qt reports as loops. The first line of the message is
    # the place where the component is used, the second one a line of Kirigami.
    #   upstream pages
    'qml/(DiscoverWindow|UpdatesPage|ApplicationPage)\.qml:[0-9]+:[0-9]+: QML (Dialog|OverlaySheet|ReviewsPage|AddonsView): Binding loop detected for property "(y|implicitHeight)"'
    #   SoukWindow.qml: the messages dialog, as in DiscoverWindow.qml
    'qml/SoukWindow\.qml:[0-9]+:[0-9]+: QML Dialog: Binding loop detected for property "(y|implicitHeight)"'
    #   SoukApplicationPage.qml: the reviews and add-ons sheets, as in
    #   ApplicationPage.qml, and the license and content rating dialogs
    'qml/SoukApplicationPage\.qml:[0-9]+:[0-9]+: QML (ReviewsPage|AddonsView|Dialog|PromptDialog): Binding loop detected for property "(y|implicitHeight)"'
    #   SoukUpdatesPage.qml: the sheet of an update that failed, as in UpdatesPage.qml
    'qml/SoukUpdatesPage\.qml:[0-9]+:[0-9]+: QML OverlaySheet: Binding loop detected for property "(y|implicitHeight)"'
    #   SoukAboutPage.qml: the dialog that shows the text of the license
    'qml/SoukAboutPage\.qml:[0-9]+:[0-9]+: QML Dialog: Binding loop detected for property "(y|implicitHeight)"'
    'kirigami/private/PrivateActionToolButton\.qml:[0-9]+:[0-9]+: QML Binding: Binding loop detected for property "value"'
    '^qrc:/qt/qml/org/kde/kirigami/(dialogs/Dialog|templates/OverlaySheet|private/PrivateActionToolButton)\.qml:[0-9]+(:[0-9]+)?$'
    # Kirigami.PageRow says this about the root item (column 1) of a page that
    # is replaced right after being pushed; Discover gets it for its pages too.
    'qml/[A-Za-z]+Page\.qml:[0-9]+:1: QML [A-Za-z]+Page: Created graphical object was not placed in the graphics scene'
    # Screenshots of the dummy applications are downloaded; there may be no network.
    'qml/CarouselDelegate\.qml:[0-9]+:[0-9]+: QML QQuickImage'
)

# unknown_qml_errors <log file>: print the lines of the log that are QML
# errors and are not known warnings. Status 0 when there is at least one.
unknown_qml_errors() {
    local known
    known=$(printf '%s\n' "${KNOWN_WARNINGS[@]}")
    grep -a -E "$QML_ERROR_PATTERN" "$1" | grep -v -E -f <(echo "$known")
}

# sanitizer_reports <log file>: print the reports of the address and
# undefined behaviour sanitizers found in the log (tools/check.sh
# --sanitizers), with the lines that follow each one. Status 0 when there is
# at least one.
sanitizer_reports() {
    grep -a -A 12 -E 'ERROR: (Address|Leak)Sanitizer|runtime error: |SUMMARY: (Address|UndefinedBehavior|Leak)Sanitizer' "$1"
}

# The program and the session bus of a run must not write to the same file:
# the bus (and the services it starts) once wrote a line into the middle of
# a message of the program, and the message was no longer recognised. Use:
#   dbus-run-session -- bash -c "$SESSION_SHELL" LOG COMMAND... > LOG.session 2>&1
# The output of the command goes to LOG, the one of the bus to LOG.session.
# shellcheck disable=SC2016,SC2034  # expanded by the inner bash; used by the scripts that source this file
SESSION_SHELL='exec "$@" > "$0" 2>&1'
