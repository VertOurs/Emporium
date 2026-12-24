pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels

QQC2.ToolButton {
    id: listItem

    // Emporium (lot 14): what the line shows. Properties, so that the keyboard paths and the
    // screenshots can show each state without a task that runs.
    property int tasks: Discover.TransactionModel.count
    property int progress: Discover.TransactionModel.progress
    // 0 is "not known" (ProgressPolicy.h): PackageKit gives no percentage while a transaction
    // waits, and the dnf5 backend gives none for a small update
    readonly property bool progressKnown: tasks > 0 && progress > 0

    padding: Kirigami.Units.largeSpacing
    contentItem: ColumnLayout {
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            // Emporium (lot 14, owner's acceptance test of 2026-12-16): while the percentage is
            // not known, a small sign that turns, and no bar. The bar of Breeze without a value
            // is drawn over the whole width, with stripes that move: it read as "full".
            QQC2.BusyIndicator {
                objectName: "tasksBusy"
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
                visible: listItem.tasks > 0 && !listItem.progressKnown
                running: visible
            }

            QQC2.Label {
                id: label
                Layout.fillWidth: true
                // Emporium (lot 13): no percentage while it is not known
                text: listItem.progressKnown ? i18n("Tasks (%1%)", listItem.progress) : i18n("Tasks")
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        // The place of the bar is kept while it is not drawn: the line does not change its
        // height, hence the pages above it do not move, when the first percentage comes
        Item {
            Layout.fillWidth: true
            implicitHeight: tasksBar.implicitHeight

            QQC2.ProgressBar {
                id: tasksBar

                objectName: "tasksBar"
                anchors.fill: parent
                visible: listItem.progressKnown
                value: listItem.progress / 100
            }
        }
    }

    property Kirigami.OverlaySheet sheetObject

    onClicked: {
        if (!sheetObject) {
            sheetObject = sheet.createObject()
        }

        if (!sheetObject.visible) {
            sheetObject.open()
        }
    }

    Component {
        id: sheet
        Kirigami.OverlaySheet {
            parent: listItem.QQC2.Overlay.overlay

            title: i18n("Tasks")

            onVisibleChanged: if (!visible) {
                sheetObject.destroy(100)
            }

            ListView {
                id: tasksView
                spacing: 0
                implicitWidth: Kirigami.Units.gridUnit * 30

                Component {
                    id: listenerComp
                    Discover.TransactionListener {}
                }
                model: KItemModels.KSortFilterProxyModel {
                    sourceModel: Discover.TransactionModel
                    filterRoleName: "visible"
                    filterRowCallback: (sourceRow, sourceParent) => {
                        const index = sourceModel.index(sourceRow, 0, sourceParent);
                        return sourceModel.data(index, Discover.TransactionModel.VisibleRole) === true;
                    }
                }

                Connections {
                    target: Discover.TransactionModel
                    function onRowsRemoved() {
                        if (Discover.TransactionModel.count === 0) {
                            sheetObject.close();
                        }
                    }
                }

                delegate: QQC2.ItemDelegate {
                    id: delegate

                    required property int index
                    required property var model

                    readonly property Discover.TransactionListener listener: listenerComp.createObject(this,
                        (model.transaction.resource
                            ? { resource: model.transaction.resource }
                            : { transaction: model.transaction }))

                    width: tasksView.width

                    // Don't need a highlight or hover effects as it can make the
                    // progress bar a bit hard to see
                    highlighted: false
                    hoverEnabled: false
                    down: false

                    contentItem: ColumnLayout {
                        spacing: Kirigami.Units.smallSpacing

                        RowLayout {
                            spacing: Kirigami.Units.smallSpacing
                            Layout.fillWidth: true

                            Kirigami.Icon {
                                Layout.fillHeight: true
                                Layout.minimumWidth: height
                                source: delegate.model.transaction.icon
                            }

                            // Emporium (lot 14): the same sign as on the line of the tasks, in
                            // place of a bar without a value
                            QQC2.BusyIndicator {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: Kirigami.Units.iconSizes.small
                                implicitHeight: Kirigami.Units.iconSizes.small
                                visible: delegate.listener.isActive && delegate.listener.progress <= 0
                                running: visible
                            }

                            QQC2.Label {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                text: {
                                    const tr = delegate.model.transaction;
                                    const li = delegate.listener;

                                    if (li.isActive && tr.remainingTime > 0) {
                                        return i18nc(
                                            "TransactioName - TransactionStatus: speed, remaining time", "%1 - %2: %3, %4 remaining",
                                            tr.name,
                                            li.statusText,
                                            tr.downloadSpeedString,
                                            tr.remainingTime
                                        );
                                    } else if (li.isActive && tr.downloadSpeed > 0) {
                                        return i18nc(
                                            "TransactioName - TransactionStatus: speed", "%1 - %2: %3",
                                            tr.name,
                                            li.statusText,
                                            tr.downloadSpeedString
                                        );
                                    } else if (li.isActive) {
                                        return i18nc(
                                            "TransactioName - TransactionStatus", "%1 - %2",
                                            tr.name,
                                            li.statusText
                                        );
                                    } else {
                                        return tr.name;
                                    }
                                }
                            }
                            QQC2.ToolButton {
                                icon.name: "dialog-cancel"
                                text: i18n("Cancel")
                                visible: delegate.listener.isCancellable
                                onClicked: delegate.listener.cancel()
                            }
                            QQC2.ToolButton {
                                icon.name: "system-run"
                                visible: delegate.model.application !== undefined && delegate.model.application.isInstalled && !delegate.listener.isActive && delegate.model.application.canExecute
                                onClicked: {
                                    delegate.model.application.invokeApplication()
                                    delegate.model.remove(index)
                                }
                            }
                        }
                        QQC2.ProgressBar {
                            Layout.fillWidth: true
                            // Emporium (lot 14): only once a percentage is known
                            visible: delegate.listener.isActive && delegate.listener.progress > 0
                            value: delegate.listener.progress / 100
                        }
                    }
                }
            }
        }
    }
}
