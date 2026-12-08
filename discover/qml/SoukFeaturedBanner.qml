/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.kirigami as Kirigami

/*
 * Banner of featured applications: one large card at a time, changing on its
 * own every few seconds, with arrows and a page indicator.
 */
QQC2.Control {
    id: root

    // A model with an "application" role
    property alias model: repeater.model
    readonly property alias count: repeater.count

    visible: count > 0

    // Keyboard focus is on the banner or on something inside it
    readonly property bool hasFocusInside: activeFocus || (Window.activeFocusItem !== null && isInside(Window.activeFocusItem))
    function isInside(item: Item): bool {
        for (let ancestor = item; ancestor; ancestor = ancestor.parent) {
            if (ancestor === root) {
                return true;
            }
        }
        return false;
    }

    implicitHeight: Kirigami.Units.gridUnit * 11 + topPadding + bottomPadding
    // The desktop style sets a padding on each side: stay aligned with the page
    topPadding: 0
    leftPadding: 0
    rightPadding: 0
    bottomPadding: 0

    Accessible.role: Accessible.PageTabList
    Accessible.name: i18ndc("emporium", "@title:group", "Featured Applications")

    Timer {
        // Pause while the user is looking at or handling the banner
        running: root.visible && repeater.count > 1 && !hoverHandler.hovered && !root.hasFocusInside && !view.moving
        interval: Kirigami.Units.humanMoment * 3
        repeat: true
        onTriggered: view.currentIndex = (view.currentIndex + 1) % view.count
    }

    HoverHandler {
        id: hoverHandler
    }

    contentItem: Item {
        QQC2.SwipeView {
            id: view

            anchors.fill: parent
            clip: true

            readonly property bool moving: contentItem.moving ?? false

            Repeater {
                id: repeater

                delegate: Item {
                    id: slide

                    required property Discover.AbstractResource application
                    required property int index

                    Kirigami.ImageColors {
                        id: iconColors
                        source: slide.application.icon
                    }

                    Kirigami.AbstractCard {
                        id: card

                        anchors.fill: parent
                        hoverEnabled: true

                        showClickFeedback: true
                        // The attached property belongs to the slide, the child of the view
                        activeFocusOnTab: slide.QQC2.SwipeView.isCurrentItem
                        highlighted: activeFocus

                        Accessible.name: slide.application.name
                        Accessible.description: slide.application.comment
                        Accessible.role: Accessible.Link

                        Keys.onReturnPressed: clicked()
                        Keys.onEnterPressed: clicked()
                        Keys.onLeftPressed: view.decrementCurrentIndex()
                        Keys.onRightPressed: view.incrementCurrentIndex()

                        onClicked: Navigation.openApplication(slide.application)

                        // No outline: a surface tinted with the main colour of the icon,
                        // like the header of the application page in Discover
                        background: Rectangle {
                            radius: Kirigami.Units.cornerRadius * 2
                            color: Kirigami.ColorUtils.tintWithAlpha(Kirigami.Theme.backgroundColor, iconColors.dominant, card.hovered ? 0.3 : 0.22)
                            border.width: card.visualFocus ? 2 : 0
                            border.color: Kirigami.Theme.focusColor
                        }

                        contentItem: RowLayout {
                            spacing: Kirigami.Units.gridUnit

                            Item {
                                Layout.fillWidth: true
                            }

                            Kirigami.Icon {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: Kirigami.Units.iconSizes.enormous
                                implicitHeight: Kirigami.Units.iconSizes.enormous
                                source: slide.application.icon
                                animated: false
                            }

                            ColumnLayout {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.fillWidth: true
                                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                                spacing: Kirigami.Units.smallSpacing

                                Kirigami.Heading {
                                    Layout.fillWidth: true
                                    level: 1
                                    type: Kirigami.Heading.Type.Primary
                                    text: slide.application.name
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                QQC2.Label {
                                    Layout.fillWidth: true
                                    text: slide.application.comment
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }
        }

        QQC2.RoundButton {
            anchors {
                left: parent.left
                leftMargin: Kirigami.Units.largeSpacing
                verticalCenter: parent.verticalCenter
            }
            visible: repeater.count > 1 && (hoverHandler.hovered || root.hasFocusInside)
            enabled: view.currentIndex > 0
            icon.name: mirrored ? "go-next" : "go-previous"
            text: i18ndc("emporium", "@action:button", "Previous featured application")
            display: QQC2.AbstractButton.IconOnly
            onClicked: view.decrementCurrentIndex()

            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        }

        QQC2.RoundButton {
            anchors {
                right: parent.right
                rightMargin: Kirigami.Units.largeSpacing
                verticalCenter: parent.verticalCenter
            }
            visible: repeater.count > 1 && (hoverHandler.hovered || root.hasFocusInside)
            enabled: view.currentIndex < view.count - 1
            icon.name: mirrored ? "go-previous" : "go-next"
            text: i18ndc("emporium", "@action:button", "Next featured application")
            display: QQC2.AbstractButton.IconOnly
            onClicked: view.incrementCurrentIndex()

            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        }

        QQC2.PageIndicator {
            anchors {
                bottom: parent.bottom
                bottomMargin: Kirigami.Units.largeSpacing
                horizontalCenter: parent.horizontalCenter
            }
            visible: count > 1
            count: view.count
            currentIndex: view.currentIndex
            interactive: true
            onCurrentIndexChanged: view.currentIndex = currentIndex
        }
    }
}
