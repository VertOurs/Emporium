/*
 *   SPDX-FileCopyrightText: 2018 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2021 Carl Schwan <carl@carlschwan.eu>
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

// Adapted from src/formcard/AboutPage.qml of Kirigami Addons 1.11.0 (the
// version of Mageia 10, kirigami-addons-1.11.0-1.mga10), whose licence and
// copyright lines are the ones above: the structure of the page, its
// delegates and its strings come from that file.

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
 * either off. This page is that page without those two parts: it shows the
 * same KAboutData (set in main.cpp) with the same components.
 *
 * The strings are those of Kirigami Addons, requested from its catalogue so
 * that they stay translated.
 */
FormCard.FormCardPage {
    id: page

    readonly property bool isHome: true
    readonly property var aboutData: Core.AboutData

    // Lot 16 (V1 audit, V1-UI-11): a string of Emporium. The one of Kirigami Addons gives "À
    // propos de Emporium" in French; French wants "À propos d'Emporium".
    title: i18ndc("emporium", "@title:window %1 is the name of the program, Emporium", "About %1", aboutData.displayName)

    FormCard.FormCard {
        Layout.topMargin: Kirigami.Units.largeSpacing * 4

        FormCard.AbstractFormDelegate {
            background: null
            // Lot 16: a text, not a button: no stop for the Tab key (it had neither a name nor
            // a role for a screen reader)
            focusPolicy: Qt.NoFocus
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

                    // "Based on KDE Discover" and its version (KAboutData::otherText, set in main.cpp): here,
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
            // Lot 22: the description as the other texts that come second (SoukStyle.qml)
            descriptionItem.color: Kirigami.Theme.textColor
            descriptionItem.opacity: SoukStyle.secondaryTextOpacity
            // Lot 16: a string of Emporium. The French catalogue of Kirigami Addons 1.11.0
            // translates "Copyright" as "Licence": the page had two labels "Licence".
            text: i18ndc("emporium", "@label above the copyright lines of the program", "Copyright")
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
                // Lot 22: the description as the other texts that come second (SoukStyle.qml)
                descriptionItem.color: Kirigami.Theme.textColor
                descriptionItem.opacity: SoukStyle.secondaryTextOpacity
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

    // Lot 16 (V1 audit, V1-UI-11): the translators, as the page of Kirigami Addons lists them.
    // They are those of the catalogue of Discover in the language of the session (main.cpp,
    // setTranslator()): none in English, the French team of KDE in French.
    FormCard.FormHeader {
        objectName: "translatorsHeader"
        visible: page.aboutData.translators.length > 0
        title: i18nd("kirigami-addons6", "Translators")
    }

    FormCard.FormCard {
        visible: page.aboutData.translators.length > 0

        Repeater {
            model: page.aboutData.translators
            delegate: personDelegate
        }
    }

    Component {
        id: personDelegate

        FormCard.FormTextDelegate {
            // Lot 22: the description as the other texts that come second (SoukStyle.qml)
            descriptionItem.color: Kirigami.Theme.textColor
            descriptionItem.opacity: SoukStyle.secondaryTextOpacity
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
