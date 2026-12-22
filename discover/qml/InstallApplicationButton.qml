import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.discover as Discover

pragma ComponentBehavior: Bound

ConditionalLoader {
    id: root

    property alias application: listener.resource
    property bool availableFromOnlySingleSource: false
    property bool flat: false
    property bool buttonActiveFocusOnTab: false
    // Emporium (lot 16): where Shift+Tab goes from the button; null leaves the usual order.
    // A row of a list gives itself, so that Shift+Tab goes back to the row (V1-UI-01).
    property Item buttonBacktabTarget: null
    property var installOrRemoveButtonDisplayStyle: QQC2.AbstractButton.TextBesideIcon

    readonly property alias isActive: listener.isActive
    readonly property bool isStateAvailable: application.state !== Discover.AbstractResource.Broken
    readonly property alias listener: listener

    Discover.TransactionListener {
        id: listener
    }

    readonly property Kirigami.Action action: Kirigami.Action {
        text: {
            if (!root.isStateAvailable) {
                return i18nc("State being fetched", "Loading…")
            }
            if (!root.application.isInstalled) {
                if (root.availableFromOnlySingleSource) {
                    return i18nc("@action:button %1 is the name of a software repository", "Install from %1", root.application.displayOrigin);
                }
                return i18nc("@action:button", "Install");
            }
            return i18n("Remove");
        }
        icon {
            name: root.application.isInstalled ? "edit-delete" : "download"
            color: !root.isActive && enabled
                ? (root.application.isInstalled ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.positiveTextColor)
                : Kirigami.Theme.backgroundColor
        }
        visible: !root.isActive && (!root.application.isInstalled || root.application.isRemovable)
        enabled: !root.isActive && root.isStateAvailable
        onTriggered: root.click()
    }

    readonly property Kirigami.Action cancelAction: Kirigami.Action {
        // Emporium (lot 12): the button follows the transaction. Discover wrote
        // "enabled = true" each time the action showed and "enabled = false"
        // after a click: the first of these assignments removed the binding
        // below, and Cancel stayed clickable when the transaction said it
        // could no longer be cancelled (owner's test, 2026-12-12).
        property bool asked: false

        text: i18n("Cancel")
        icon.name: "dialog-cancel"
        enabled: listener.isCancellable && !asked
        tooltip: listener.statusText
        onTriggered: {
            asked = true
            listener.cancel()
        }
        visible: root.isActive
        onVisibleChanged: asked = false
    }

    function click() {
        if (!isActive) {
            if (root.application.isInstalled) {
                Discover.ResourcesModel.removeApplication(root.application);
            } else {
                Discover.ResourcesModel.installApplication(root.application);
            }
        } else {
            console.warn("trying to un/install but resource still active", root.application.name);
        }
    }

    condition: root.isActive
    componentTrue: RowLayout {
        spacing: Kirigami.Units.smallSpacing
        TransactionProgressIndicator {
            Layout.fillWidth: true
            text: listener.statusText
            progress: listener.progress / 100
            // Emporium: the bar always shows a sign of life while the task runs
            busy: true
        }

        // Cancel button
        QQC2.ToolButton {
            objectName: "cancelTransactionButton"
            Layout.fillHeight: true
            action: root.cancelAction
            // Emporium (lot 12): reachable with Tab like the button it replaces,
            // and it takes over the keyboard focus that button had (the
            // loader is a focus scope: see "focus" on the other button)
            activeFocusOnTab: root.buttonActiveFocusOnTab
            focus: true
            KeyNavigation.backtab: root.buttonBacktabTarget

            flat: root.flat
            display: QQC2.AbstractButton.IconOnly

            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        }
    }

    // Install/Remove button
    componentFalse: QQC2.ToolButton {
        id: installOrRemoveButton
        readonly property int iconSize: flat ? Kirigami.Units.iconSizes.smallMedium : Kirigami.Units.iconSizes.small

        visible: !root.application.isInstalled || root.application.isRemovable
        enabled: root.application.state !== Discover.AbstractResource.Broken
        activeFocusOnTab: root.buttonActiveFocusOnTab
        // Emporium (lot 12): the item of this loader that has the focus
        // when the loader has it, so that the focus stays here when the
        // button is replaced by the progress and Cancel, and back
        focus: true
        KeyNavigation.backtab: root.buttonBacktabTarget
        objectName: "installOrRemoveButton"

        display: root.installOrRemoveButtonDisplayStyle
        flat: root.flat
        text: root.action.text
        icon.name: root.action.icon.name
        icon.color: root.action.icon.color

        QQC2.ToolTip.text: text
        QQC2.ToolTip.visible: hovered
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay

        onClicked: root.click()
    }
}
