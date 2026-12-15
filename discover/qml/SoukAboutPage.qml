/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.coreaddons as Core
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

/*
 * The About page of Emporium. It replaces AboutPage.qml, which shows the page
 * of Kirigami Addons (FormCard.AboutPage): that one always lists the libraries
 * in use and downloads avatars of the contributors, with no way to turn
 * either off. This page shows the same KAboutData (set in main.cpp) with the
 * same components, without those two parts.
 *
 * The strings are those of Kirigami Addons, requested from its catalogue so
 * that they stay translated.
 */
FormCard.FormCardPage {
    id: page

    readonly property bool isHome: true
    readonly property var aboutData: Core.AboutData

    title: i18nd("kirigami-addons6", "About %1", aboutData.displayName)

    FormCard.FormCard {
        Layout.topMargin: Kirigami.Units.largeSpacing * 4

        FormCard.AbstractFormDelegate {
            background: null
            contentItem: RowLayout {
                spacing: Kirigami.Units.largeSpacing * 2

                Kirigami.Icon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.huge
                    Layout.preferredHeight: Kirigami.Units.iconSizes.huge
                    source: page.aboutData.desktopFileName
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Heading {
                        Layout.fillWidth: true
                        text: page.aboutData.displayName + " " + page.aboutData.version
                        wrapMode: Text.WordWrap
                    }

                    Kirigami.Heading {
                        Layout.fillWidth: true
                        level: 3
                        type: Kirigami.Heading.Type.Secondary
                        text: page.aboutData.shortDescription
                        wrapMode: Text.WordWrap
                    }

                    // "Based on KDE Discover 6.5.6" (KAboutData::otherText, set in main.cpp): here,
                    // at the top of the page, and not only in the credits at its bottom, where the
                    // owner did not see it (2026-12-12)
                    QQC2.Label {
                        objectName: "basedOn"
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: page.aboutData.otherText
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }

        FormCard.FormDelegateSeparator {}

        FormCard.FormTextDelegate {
            text: i18nd("kirigami-addons6", "Copyright")
            descriptionItem.textFormat: Text.PlainText
            description: page.aboutData.copyrightStatement
        }
    }

    FormCard.FormCard {
        Layout.topMargin: Kirigami.Units.gridUnit

        FormCard.FormLinkDelegate {
            id: homepageDelegate
            icon.name: "globe-symbolic"
            text: i18nd("kirigami-addons6", "Homepage")
            url: page.aboutData.homepage
        }

        FormCard.FormDelegateSeparator {
            above: homepageDelegate
            below: bugDelegate
        }

        FormCard.FormLinkDelegate {
            id: bugDelegate
            icon.name: "tools-report-bug-symbolic"
            text: i18nd("kirigami-addons6", "Report a Bug")
            url: page.aboutData.bugAddress
        }

        Repeater {
            model: page.aboutData.licenses

            delegate: FormCard.FormButtonDelegate {
                id: licenseDelegate

                required property var modelData

                icon.name: "license"
                text: i18ndp("kirigami-addons6", "License", "Licenses", 1)
                description: modelData.name
                onClicked: {
                    licenseDialog.title = licenseDelegate.modelData.name;
                    licenseText.text = licenseDelegate.modelData.text;
                    licenseDialog.open();
                }
            }
        }
    }

    FormCard.FormHeader {
        title: i18nd("kirigami-addons6", "Authors")
    }

    FormCard.FormCard {
        Repeater {
            model: page.aboutData.authors
            delegate: personDelegate
        }
    }

    FormCard.FormHeader {
        title: i18nd("kirigami-addons6", "Credits")
    }

    FormCard.FormCard {
        Repeater {
            model: page.aboutData.credits
            delegate: personDelegate
        }
    }

    Component {
        id: personDelegate

        FormCard.FormTextDelegate {
            required property var modelData

            text: modelData.name
            description: modelData.task
            trailing: QQC2.ToolButton {
                visible: (modelData.webAddress ?? "").length > 0
                icon.name: "globe-symbolic"
                text: modelData.webAddress ?? ""
                display: QQC2.AbstractButton.IconOnly
                onClicked: Qt.openUrlExternally(modelData.webAddress)

                QQC2.ToolTip.text: text
                QQC2.ToolTip.visible: hovered || visualFocus
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }
    }

    Kirigami.Dialog {
        id: licenseDialog

        parent: page.QQC2.Overlay.overlay
        preferredWidth: Kirigami.Units.gridUnit * 34
        preferredHeight: Kirigami.Units.gridUnit * 30
        standardButtons: Kirigami.Dialog.Close

        Kirigami.SelectableLabel {
            id: licenseText
            padding: Kirigami.Units.largeSpacing
            wrapMode: Text.WordWrap
        }
    }
}
