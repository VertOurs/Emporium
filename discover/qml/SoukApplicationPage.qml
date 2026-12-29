/*
 *   SPDX-FileCopyrightText: 2012 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2022 Nate Graham <nate@kde.org>
 *   SPDX-FileCopyrightText: 2023 ivan tkachenko <me@ratijas.tk>
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

// Souk application page. Derived from ApplicationPage.qml (Discover v6.6.7):
// the header changes (a banner with the icon in the middle and, at its right,
// the install button and the source selector; then information tiles),
// the content is in the middle with a maximal width, and the description is
// formatted by SoukDescription.qml (lot 14), and "What's New" is
// SoukWhatsNew.qml (lot 21). The other sections and all the
// dialogs are kept identical so that upstream changes to ApplicationPage.qml
// can be ported with a plain diff.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.discover as Discover
import org.kde.discover.app as DiscoverApp
import org.kde.kirigami as Kirigami
import org.kde.purpose as Purpose

DiscoverPage {
    id: appInfo

    title: "" // It would duplicate the text in the header right below it
    clip: true

    required property Discover.AbstractResource application

    // Reviews and ratings come from odrs.gnome.org: nothing is asked for,
    // and nothing is shown, unless "Show Reviews" is on (menu of the window)
    readonly property bool showReviews: DiscoverApp.DiscoverSettings.showReviews

    readonly property int visibleReviews: 3
    readonly property int internalSpacings: padding * 2
    readonly property bool availableFromOnlySingleSource: !originsMenuAction.visible

    // Usually this page is not the top level page, but when we are, isHome being
    // true will ensure that the search field suggests we are searching in the list
    // of available apps, not inside the app page itself. This will happen when
    // Discover is launched e.g. from krunner or otherwise requested to show a
    // specific application on launch.
    readonly property bool isHome: true

    readonly property bool isOfflineUpgrade: application.packageName === "discover-offline-upgrade"

    readonly property bool isTechnicalPackage: application.type == Discover.AbstractResource.ApplicationSupport
                                            || application.type == Discover.AbstractResource.System


    function colorForLicenseType(licenseType: string): color {
        switch(licenseType) {
            case "free":
                return Kirigami.Theme.positiveTextColor;
            case "non-free":
                return Kirigami.Theme.neutralTextColor;
            case "proprietary":
                return Kirigami.Theme.negativeTextColor
            case "unknown":
            default:
                return Kirigami.Theme.neutralTextColor;
        }
    }

    // Lot 22 (V1 audit, UI-19): the kind of a license is said by an icon as well as by its
    // colour: a sheet with a seal for free software, a warning sign for anything else. The
    // names of the licenses, and the text of the dialog, are in the colour of the text.
    function iconForLicenseType(licenseType: string): string {
        return licenseType === "free" ? "license" : "data-warning";
    }

    function explanationForLicenseType(licenseType: string): string {
        let freeSoftwareUrl = "https://www.gnu.org/philosophy/free-sw.html"
        let fsfUrl = "https://www.fsf.org/"
        let osiUrl = "https://opensource.org/"
        let proprietarySoftwareUrl = "https://www.gnu.org/proprietary"
        let hasHomepageUrl = application.homepage.toString().length > 0

        switch(licenseType) {
            case "proprietary":
                if (hasHomepageUrl) {
                    return xi18nc("@info", "Only install %1 if you fully trust its authors because it is <emphasis strong='true'>proprietary</emphasis>: Your freedom to use, modify, and redistribute this application is restricted, and its source code is partially or entirely closed to public inspection and improvement. This means third parties and users like you cannot verify its operation, security, and trustworthiness.<nl/><nl/>The application may be perfectly safe to use, or it may be acting against you in various ways — such as harvesting your personal information, tracking your location, or transmitting the contents of your data to someone else. Only use it if you fully trust its authors. More information may be available on <link url='%2'>the application's website</link>.<nl/><nl/>Learn more at <link url='%3'>%3</link>.",
                                appInfo.application.name,
                                appInfo.application.homepage.toString(),
                                proprietarySoftwareUrl)
                } else {
                    return xi18nc("@info", "Only install %1 if you fully trust its authors because it is <emphasis strong='true'>proprietary</emphasis>: Your freedom to use, modify, and redistribute this application is restricted, and its source code is partially or entirely closed to public inspection and improvement. This means third parties and users like you cannot verify its operation, security, and trustworthiness.<nl/><nl/>The application may be perfectly safe to use, or it may be acting against you in various ways — such as harvesting your personal information, tracking your location, or transmitting the contents of your data to someone else. Only use it if you fully trust its authors. Learn more at <link url='%2'>%2</link>.",
                                  appInfo.application.name,
                                  proprietarySoftwareUrl)
                }

            case "non-free":
                if (hasHomepageUrl) {
                    return xi18nc("@info", "%1 uses one or more licenses not certified as “Free Software” by either the <link url='%2'>Free Software Foundation</link> or the <link url='%3'>Open Source Initiative</link>. This means your freedom to use, study, modify, and share it may be restricted in some ways.<nl/><nl/>Make sure to read the license text and understand any restrictions before using the software.<nl/><nl/>If the license does not even grant access to read the source code, make sure you fully trust the authors, as no one else can verify the trustworthiness and security of its code to ensure that it is not acting against you in hidden ways. More information may be available on <link url='%4'>the application's website</link>.<nl/><nl/>Learn more at <link url='%5'>%5</link>.",
                                appInfo.application.name,
                                fsfUrl,
                                osiUrl,
                                appInfo.application.homepage.toString(),
                                freeSoftwareUrl);
                } else {
                    return xi18nc("@info", "%1 uses one or more licenses not certified as “Free Software” by either the <link url='%2'>Free Software Foundation</link> or the <link url='%3'>Open Source Initiative</link>. This means your freedom to use, study, modify, and share it may be restricted in some ways.<nl/><nl/>Make sure to read the license text and understand any restrictions before using the software.<nl/><nl/>If the license does not even grant access to read the source code, make sure you fully trust the authors, as no one else can verify the trustworthiness and security of its code to ensure that it is not acting against you in hidden ways.<nl/><nl/>Learn more at <link url='%4'>%4</link>.",
                                  appInfo.application.name,
                                  fsfUrl,
                                  osiUrl,
                                  freeSoftwareUrl);
                }

            case "unknown":
                if (hasHomepageUrl) {
                    return xi18nc("@info", "%1 does not indicate under which license it is distributed. You may be able to determine this on <link url='%2'>the application's website</link>. Find it there or contact the author if you want to use this application for anything other than private personal use.",
                                 appInfo.application.name,
                                 appInfo.application.homepage.toString());
                } else {
                    // Not xi18nc as the texts above, which escapes what it is given: the name
                    // is escaped here (the text is shown as rich text, SoukText.qml)
                    return i18nc("@info", "%1 does not indicate under which license it is distributed. Contact the application's author if you want to use it for anything other than private personal use.",
                                 SoukText.escaped(appInfo.application.name));
                }

            case "free":
            default:
                return "";
        }
    }

    Discover.TransactionListener {
        id: transactionListener
        resource: appInfo.application
    }

    // The sheet with all the reviews, and their model. Loaded only while
    // reviews are shown: giving the model its application is what asks
    // odrs.gnome.org for the reviews (ReviewsModel::setResource).
    Loader {
        id: reviewsLoader

        active: appInfo.showReviews
        sourceComponent: ReviewsPage {
            id: reviewsSheet
            parent: appInfo.QQC2.Overlay.overlay
            // The title of ReviewsPage.qml with the name made safe for its label, which guesses
            // its format (lot 16, SoukText.qml)
            title: i18n("Reviews for %1", SoukText.inAutoText(appInfo.application.name))
            model: Discover.ReviewsModel {
                id: reviewsModel
                resource: appInfo.application
                preferredSortRole: reviewsSheet.sortRole
            }
            Component.onCompleted: reviewsSheet.sortRole = reviewsModel.preferredSortRole
        }
    }

    // Install, launch and source selection are in the page header
    actions: [
        addonsAction,
        shareAction
    ]

    // The kinds of the licenses of the application. A backend that does not
    // say what a license is (fwupd for firmware) gives no kind: that is not
    // "free", and not "unknown" either, which means that the application
    // names no license. It is shown in the neutral colour, without a text.
    readonly property list<string> licenseTypes: appInfo.application.licenses.map(license => license.licenseType ?? "unclassified")
    // Most restrictive kind among them: it gives the tile its colour
    readonly property string licenseType: {
        for (const type of ["proprietary", "non-free", "unknown", "unclassified"]) {
            if (licenseTypes.includes(type)) {
                return type;
            }
        }
        return licenseTypes.length > 0 ? "free" : "unknown";
    }
    // The kind the license dialog explains. "unknown" is only explained when
    // no license is known at all: its text says the application does not
    // indicate any license, which is false for "GPL or something else".
    readonly property string explainedLicenseType: {
        if (licenseTypes.includes("proprietary")) {
            return "proprietary";
        } else if (licenseTypes.includes("non-free")) {
            return "non-free";
        } else if (licenseTypes.every(type => type === "unknown")) {
            return "unknown";
        }
        return "free";
    }

    // The progress and the Cancel button of an installation are in the header
    // of this page; once it is scrolled away the window footer shows them
    readonly property bool showsProgressInline: flickable.contentY < headerBackground.height

    // For the dialogs opened from the tiles (and tools/tests/interactions.qml)
    readonly property alias licensesDialog: licensesDialog
    readonly property alias contentRatingDialog: contentRatingDialog

    // Emporium (lot 13): a source names its icon in the theme ("flatpak-discover") or gives the
    // address of a picture (Flathub: "https://dl.flathub.org/repo/logo.svg", which Flatpak reads
    // in the description of the remote). Given as a name, an address was looked for as a file
    // of the current directory (owner's log of 2026-12-15, dozens of lines).
    function iconIsAddress(icon: string): bool {
        return icon.includes("/");
    }
    function iconName(icon: string): string {
        return iconIsAddress(icon) ? "" : icon;
    }
    function iconAddress(icon: string): string {
        return iconIsAddress(icon) ? icon : "";
    }
    // Emporium (lot 14): the icon of a button drawn by the desktop style. That style hands the
    // icon to QIcon as soon as its text has a "/" (Button.qml and
    // KQuickStyleItem::iconFromIconProperty() of qqc2-desktop-style 6.22), name or address
    // alike: the address of the logo of Flathub was then opened as a file of the current
    // directory (owner's log of 2026-12-16: "qt.svg: Cannot open file
    // '…/https:/dl.flathub.org/repo/logo.svg'", 24 times). So such a button only gets a name of
    // the theme. Only a Flatpak remote that has a logo gives an address
    // (FlatpakResource::sourceIcon()): it gets the icon the same function gives a remote
    // without a logo. The entries of the menu keep the address: a menu entry is drawn by
    // Kirigami.Icon (MenuItem.qml of the same style), which downloads it.
    function buttonIconName(icon: string): string {
        return iconIsAddress(icon) ? "flatpak-discover" : icon;
    }

    // --- The banner (lot 14, point 9) ----------------------------------------------

    // The content of the page is in the middle, at most this wide (as the other pages)
    readonly property real maximumContentWidth: Kirigami.Units.gridUnit * 50

    // Contrast of two colours, as the accessibility guidelines for the web define it (WCAG 2:
    // relative luminance of each, then (lighter + 0.05) / (darker + 0.05)); 21 for black on white
    function luminance(colour: color): real {
        const linear = value => value <= 0.03928 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4);
        return 0.2126 * linear(colour.r) + 0.7152 * linear(colour.g) + 0.0722 * linear(colour.b);
    }
    function contrast(first: color, second: color): real {
        const one = luminance(first);
        const two = luminance(second);
        return (Math.max(one, two) + 0.05) / (Math.min(one, two) + 0.05);
    }

    // The colour of the banner: the background of the page tinted with a colour that belongs
    // to the application, as much as the text allows. Owner's request of 2026-12-10: "a
    // harmonious banner that stands out" (Discover tinted it by a tenth, which hardly shows).
    // The text of the banner must keep a contrast of at least 4.5 to 1, in light and in dark:
    // the strongest tint that does is taken.
    function bannerTint(background: color, accent: color, text: color): color {
        for (const strength of [0.3, 0.24, 0.18, 0.12, 0.06]) {
            const tinted = Kirigami.ColorUtils.tintWithAlpha(background, accent, strength);
            if (contrast(tinted, text) >= 4.5) {
                return tinted;
            }
        }
        return background;
    }
    // The main colour of the icon; the highlight colour of the theme when the icon has none to
    // give (not loaded yet, or grey)
    readonly property color accentColor: appImageColorExtractor.dominant.a > 0 && appImageColorExtractor.dominant.hsvSaturation >= 0.15
        ? appImageColorExtractor.dominant : Kirigami.Theme.highlightColor
    readonly property color bannerColor: bannerTint(Kirigami.Theme.backgroundColor, accentColor, Kirigami.Theme.textColor)

    // A caption of Emporium when it is translated (French), otherwise the
    // label of Discover without its colon
    function caption(own: string, english: string, upstream: string): string {
        return own !== english ? own : upstream.replace(/\s*[:：]\s*$/, "");
    }

    QQC2.ActionGroup {
        id: sourcesGroup
        exclusive: true
    }

    Kirigami.Action {
        id: shareAction
        text: i18nc("@action:button share a link to this app", "Share")
        icon.name: "document-share"
        visible: application.url.toString().length > 0 && !appInfo.isTechnicalPackage
        onTriggered: shareSheet.open()
    }

    Kirigami.Action {
        id: addonsAction
        text: i18nc("@action:button", "Add-ons")
        icon.name: "extension-symbolic"
        visible: addonsView.containsAddons
        onTriggered: {
            if (addonsView.addonsCount === 0) {
                Navigation.openExtends(application.appstreamId, appInfo.application.name)
            } else {
                addonsView.visible = true
            }
        }
    }

    // Multi-source origin display and switcher
    Kirigami.Action {
        id: originsMenuAction

        // The name of a source comes from the source itself (the title of a Flatpak
        // repository): SoukText.qml
        text: i18nc("@item:inlistbox %1 is the name of an app source e.g. \"Flathub\" or \"Ubuntu\"", "From %1", SoukText.inAutoText(appInfo.application.displayOrigin))
        visible: children.length > 1 && !transactionListener.isActive
        children: sourcesGroup.actions
    }

    Instantiator {
        // alternativeResourcesModel
        model: Discover.ResourcesProxyModel {
            allBackends: true
            resourcesUrl: appInfo.application.url
        }
        delegate: QQC2.Action {
            id: sourceAction

            required property var model

            // Emporium (lot 12): the resource of this row, or null. A row that goes away (the Flatpak
            // source after an installation is cancelled, owner's test of 2026-12-12) leaves this
            // object alive for a moment with roles that are undefined: every reading goes through here.
            readonly property Discover.AbstractResource resource: model.application ?? null

            // Emporium (2026): a package of the distribution that has no AppStream metadata
            // (PackageAliases.h): its own page has no icon, screenshots or description
            readonly property bool plainPackage: resource !== null
                                              && (resource.type === Discover.AbstractResource.System
                                                  || resource.type === Discover.AbstractResource.ApplicationSupport)
            // Installed from this source while the page shows a source that is not
            readonly property bool installedElsewhere: resource !== null && appInfo.application !== null
                                                    && resource !== appInfo.application
                                                    && resource.isInstalled && !appInfo.application.isInstalled

            onInstalledElsewhereChanged: Qt.callLater(appInfo.preferInstalledSource)
            Component.onCompleted: Qt.callLater(appInfo.preferInstalledSource)

            QQC2.ActionGroup.group: sourcesGroup
            text: model.availableVersion
                ? i18n("%1 - %2", SoukText.inAutoText(model.displayOrigin ?? ""), SoukText.inAutoText(model.availableVersion))
                : SoukText.inAutoText(model.displayOrigin ?? "")
            icon.name: appInfo.iconName(model.sourceIcon ?? "")
            icon.source: appInfo.iconAddress(model.sourceIcon ?? "")
            checkable: true
            checked: resource !== null && appInfo.application === resource
            onTriggered: {
                if (resource === null) {
                    return;
                }
                appInfo.sourceChosenByUser = true;
                if (plainPackage && !appInfo.isTechnicalPackage) {
                    // On a page of its own: from there, the "back" button returns to this page
                    checked = Qt.binding(() => sourceAction.resource !== null && appInfo.application === sourceAction.resource);
                    Navigation.openApplication(resource);
                } else {
                    appInfo.application = resource;
                }
            }
        }
    }

    // Emporium (2026), owner's rule of 2026-12-10: when a source has the application installed, the
    // page says so and shows that source first. The page opened on the preferred source (Flathub by
    // default) even when the RPM was the installed one.
    // - An installed source that has its own metadata takes the place of the one shown, unless the
    //   user picked a source in the menu.
    // - An installed plain package (Firefox on Mageia 10) is named in a message that leads to it:
    //   showing it in place would replace the page by the bare page of a package.
    property bool sourceChosenByUser: false
    property Discover.AbstractResource installedPackage

    function preferInstalledSource(): void {
        let installedPlainPackage = null;
        for (const action of sourcesGroup.actions) {
            // "resource" is null for a row that is going away (see the delegate)
            if (!action.installedElsewhere || !action.resource) {
                continue;
            }
            if (!action.plainPackage) {
                if (!appInfo.sourceChosenByUser) {
                    console.info("SoukApplicationPage:", appInfo.application.name, "is installed from", action.resource.displayOrigin,
                                 "- showing that source instead of", appInfo.application.displayOrigin);
                    appInfo.application = action.resource;
                    return;
                }
            } else if (!appInfo.isTechnicalPackage) {
                installedPlainPackage = action.resource;
            }
        }
        if (installedPlainPackage && installedPlainPackage !== appInfo.installedPackage) {
            console.info("SoukApplicationPage:", appInfo.application.name, "is installed as the package", installedPlainPackage.packageName,
                         "of", installedPlainPackage.displayOrigin, "- the page says so");
        }
        appInfo.installedPackage = installedPlainPackage;
    }

    Kirigami.Action {
        id: invokeAction
        visible: application.isInstalled && application.canExecute && !transactionListener.isActive
        text: application.executeLabel
        icon.name: "media-playback-start-symbolic"
        onTriggered: application.invokeApplication()
    }

    Kirigami.ImageColors {
        id: appImageColorExtractor
        source: appInfo.application.icon
    }

    Kirigami.PromptDialog {
        id: shareSheet
        parent: applicationWindow().overlay
        implicitWidth: Kirigami.Units.gridUnit * 20
        title: i18nc("@title:window", "Share Link to Application")
        standardButtons: QQC2.Dialog.NoButton

        Purpose.AlternativesView {
            id: alts
            Layout.fillWidth: true
            pluginType: "ShareUrl"
            // qmllint disable incompatible-type
            inputData: {
                "urls": [ application.url.toString() ],
                "title": i18nc("The subject line for an email. %1 is the name of an application", "Check out the %1 app!", application.name)
            }
            // qmllint enable incompatible-type
            onFinished: {
                shareSheet.close()
                if (error !== 0) {
                    console.error("job finished with error", error, message)
                }
                alts.reset()
            }
        }
    }

    // Scrollable page content
    ColumnLayout {
        id: pageLayout

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        spacing: appInfo.internalSpacings

        // The banner: icon, name, author and rating in the middle, and the main actions at the
        // right, one under the other, as in Discover and in Emporium before lot 14. Lot 14 put
        // the icon in the middle and the actions at the bottom left (owner's request of
        // 2026-12-10); after the acceptance test of 2026-12-17 the owner chose the actions at
        // the right again, and kept the rest.
        Rectangle {
            id: headerBackground

            objectName: "applicationBanner"
            Layout.fillWidth: true

            // Undo page paddings so that the header touches the edges. We don't
            // want it to actually be in the header: area since then it wouldn't
            // scroll away, which we do want.
            Layout.topMargin: -appInfo.topPadding
            Layout.leftMargin: -appInfo.leftPadding
            Layout.rightMargin: -appInfo.rightPadding

            implicitHeight: headerLayout.implicitHeight + (headerLayout.anchors.topMargin * 2)
            color: appInfo.bannerColor

            GridLayout {
                id: headerLayout

                // The buttons are as wide as the largest one, 14 grid units at least
                readonly property real actionsWidth: Math.max(appMetadataLayout.implicitWidth, Kirigami.Units.gridUnit * 14)
                // Side by side, the banner is the column of the content of the page: the buttons
                // end where the information tiles end
                readonly property real sideBySideWidth: Math.min(parent.width - appInfo.leftPadding - appInfo.rightPadding, appInfo.maximumContentWidth)
                // The width needed side by side: the buttons, as much room at the other side
                // (the icon and the name stay in the middle), and a name of at least 10 grid
                // units. The implicit width of the name cannot be used: it shrinks once the
                // name wraps, and the buttons were then cut off on a narrow window.
                readonly property real minimumBasicInfoWidth: Math.max(Kirigami.Units.iconSizes.enormous, Kirigami.Units.gridUnit * 10)
                readonly property bool stackedMode: (actionsWidth + columnSpacing) * 2 + minimumBasicInfoWidth > sideBySideWidth

                // In the middle of the banner. Narrow window: the buttons go under the name
                // and take the width, with the margins the banner always had.
                width: stackedMode ? Math.min(parent.width - appInfo.padding * 4, appInfo.maximumContentWidth) : sideBySideWidth
                anchors {
                    top: parent.top
                    topMargin: appInfo.padding * 2
                    horizontalCenter: parent.horizontalCenter
                }
                columns: stackedMode ? 1 : 3
                columnSpacing: appInfo.padding
                rowSpacing: appInfo.padding

                // As much room at the left as the buttons take at the right
                Item {
                    visible: !headerLayout.stackedMode
                    Layout.preferredWidth: headerLayout.actionsWidth
                }

                // App icon, name, author, and rating
                ColumnLayout {
                    id: appBasicInfoLayout

                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    // App icon
                    Kirigami.Icon {
                        objectName: "applicationIcon"
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: Kirigami.Units.iconSizes.enormous
                        implicitHeight: Kirigami.Units.iconSizes.enormous
                        source: appInfo.application.icon

                        // Lot 22: the icon of a font, black on nothing, in a dark scheme
                        SoukIconPlate {
                            application: appInfo.application
                        }
                    }

                    // App name
                    Kirigami.Heading {
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.largeSpacing
                        horizontalAlignment: Text.AlignHCenter
                        // The name, the author and the summary come from a catalogue, written by
                        // whoever publishes there: shown as they are written (SoukText.qml)
                        text: appInfo.application.name
                        textFormat: Text.PlainText
                        level: 1
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.8
                        type: Kirigami.Heading.Type.Primary
                        wrapMode: Text.Wrap
                        maximumLineCount: 5
                        elide: Text.ElideRight
                    }

                    // Author (for apps) or upgrade info (for offline upgrades). Verification check
                    RowLayout {
                        objectName: "applicationAuthor"
                        // As wide as its content, in the middle (a layout inside a layout
                        // takes the width unless told otherwise)
                        Layout.fillWidth: false
                        Layout.alignment: Qt.AlignHCenter
                        Layout.maximumWidth: appBasicInfoLayout.width

                        QQC2.Label {
                            id: author

                            // As wide as its text, so that the sign "verified" is right after the name
                            Layout.maximumWidth: appBasicInfoLayout.width - Kirigami.Units.gridUnit * 2
                            visible: text.length > 0
                            horizontalAlignment: Text.AlignHCenter
                            textFormat: Text.PlainText

                            text: {
                                if (appInfo.isOfflineUpgrade) {
                                    return appInfo.application.upgradeText.length > 0 ? appInfo.application.upgradeText : "";
                                } else if (appInfo.application.author.length > 0) {
                                    return appInfo.application.author;
                                } else {
                                    return i18n("Unknown author");
                                }
                            }
                            wrapMode: Text.Wrap
                            maximumLineCount: 5
                            elide: Text.ElideRight
                        }

                        Kirigami.Icon {
                            visible: verifiedTooltip.QQC2.ToolTip.text.length > 0
                            source: appInfo.application.verifiedIconName
                            Layout.maximumHeight: author.contentHeight
                            Layout.fillHeight: true

                            QQC2.Control {
                                id: verifiedTooltip
                                anchors.fill: parent

                                QQC2.ToolTip.text: appInfo.application.verifiedMessage
                                QQC2.ToolTip.visible: (Kirigami.Settings.tabletMode ? pressed : hovered) && QQC2.ToolTip.text !== ""
                                QQC2.ToolTip.delay: Kirigami.Settings.tabletMode ? Qt.styleHints.mousePressAndHoldInterval : Kirigami.Units.toolTipDelay
                            }
                        }
                    }

                    // Rating
                    RowLayout {
                        Layout.fillWidth: false
                        Layout.alignment: Qt.AlignHCenter
                        visible: !appInfo.isTechnicalPackage && appInfo.showReviews

                        Rating {
                            value: appInfo.application.rating.rating
                            starSize: author.font.pointSize
                            precision: Rating.Precision.HalfStar
                        }

                        QQC2.Label {
                            text: appInfo.application.rating ? i18np("%1 rating", "%1 ratings", appInfo.application.rating.ratingCount) : i18n("No ratings yet")
                        }
                    }
                }

                // Install or remove, launch, and choice of the source: at the right, one under
                // the other; under the name, over the width, on a narrow window
                ColumnLayout {
                    id: appMetadataLayout

                    objectName: "bannerActions"
                    Layout.alignment: headerLayout.stackedMode ? Qt.AlignHCenter : Qt.AlignRight | Qt.AlignVCenter
                    // As wide as its largest button, not as the window; under
                    // the name, the buttons take the width of the page
                    Layout.fillWidth: headerLayout.stackedMode
                    Layout.minimumWidth: Kirigami.Units.gridUnit * 14
                    Layout.preferredWidth: headerLayout.actionsWidth

                    spacing: Kirigami.Units.smallSpacing

                    InstallApplicationButton {
                        Layout.fillWidth: true
                        // The main action of the page: larger than the other buttons
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 2.2

                        application: appInfo.application
                        buttonActiveFocusOnTab: true
                        availableFromOnlySingleSource: appInfo.availableFromOnlySingleSource
                    }

                    QQC2.Button {
                        Layout.fillWidth: true

                        visible: invokeAction.visible
                        action: invokeAction
                    }

                    QQC2.Button {
                        id: originsButton

                        Layout.fillWidth: true

                        objectName: "sourceButton"
                        visible: originsMenuAction.visible
                        text: originsMenuAction.text
                        icon.name: appInfo.buttonIconName(appInfo.application.sourceIcon)
                        Accessible.role: Accessible.ButtonMenu

                        onClicked: originsMenu.popup(originsButton, 0, originsButton.height)

                        QQC2.Menu {
                            id: originsMenu

                            Repeater {
                                model: sourcesGroup.actions

                                delegate: QQC2.MenuItem {
                                    required property QQC2.Action modelData

                                    action: modelData
                                }
                            }
                        }
                    }
                }
            }

            Kirigami.Separator {
                width: parent.width
                anchors.top: parent.bottom
            }
        }

        // Emporium (2026): the application is installed from a package of the distribution that the
        // catalog does not know (see preferInstalledSource()). Right under the header: lower, under the
        // screenshots, nobody would see it.
        Kirigami.InlineMessage {
            objectName: "installedPackageMessage"

            Layout.fillWidth: true
            Layout.maximumWidth: appInfo.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter
            visible: appInfo.installedPackage !== null
            type: Kirigami.MessageType.Information
            text: appInfo.installedPackage
                ? i18ndc("emporium", "@info %1 is the name of an application, %2 a source such as Mageia 10, %3 the name of a package",
                         "%1 is already installed from %2 (package %3).",
                         SoukText.inAutoText(appInfo.application.name), SoukText.inAutoText(appInfo.installedPackage.displayOrigin),
                         SoukText.inAutoText(appInfo.installedPackage.packageName))
                : ""
            actions: Kirigami.Action {
                icon.name: "go-next-symbolic"
                text: i18ndc("emporium", "@action:button", "Show the Installed Version")
                onTriggered: Navigation.openApplication(appInfo.installedPackage)
            }
        }

        // Emporium (lot 13): the messages of the source of the application ("… is no longer
        // installed, but its settings and data are still on this computer" for a removed Flatpak).
        // Right under the header, like the message above: under the screenshots, where Discover
        // has them, they were out of sight (owner, 2026-12-15).
        ColumnLayout {
            id: topObjectsLayout

            objectName: "backendMessages"

            // InlineMessage components are supposed to manage their spacing
            // internally. However, at least for now they require some
            // assistance from outside to stack them one after another.
            spacing: 0

            Layout.fillWidth: true
            Layout.maximumWidth: appInfo.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            // Cancel out parent layout's spacing, making this component effectively zero-sized when empty.
            // When non-empty, the very first top margin is provided by this layout, but bottom margins
            // are implemented by Loaders that have visible loaded items.
            Layout.topMargin: hasActiveObjects ? 0 : -pageLayout.spacing
            Layout.bottomMargin: -pageLayout.spacing

            property bool hasActiveObjects: false
            visible: hasActiveObjects

            function bindVisibility() {
                hasActiveObjects = Qt.binding(() => {
                    for (let i = 0; i < topObjectsRepeater.count; i++) {
                        const loader = topObjectsRepeater.itemAt(i);
                        const item = loader.item;
                        if (item?.Discover.Activatable.active) {
                            return true;
                        }
                    }
                    return false;
                });
            }

            Timer {
                id: bindActiveTimer

                running: false
                repeat: false
                interval: 0

                onTriggered: topObjectsLayout.bindVisibility()
            }

            Repeater {
                id: topObjectsRepeater

                model: appInfo.application.topObjects

                delegate: Loader {
                    id: topObject
                    required property string modelData

                    Layout.fillWidth: (item as Item)?.Layout.fillWidth ?? false
                    Layout.topMargin: 0
                    Layout.bottomMargin: item?.Discover.Activatable.active ? appInfo.padding : 0
                    Layout.preferredHeight: item?.Discover.Activatable.active ? item.implicitHeight : 0

                    onModelDataChanged: {
                        setSource(modelData, { resource: Qt.binding(() => appInfo.application) });
                    }
                    Connections {
                        target: topObject.item?.Discover.Activatable
                        function onActiveChanged() {
                            bindActiveTimer.start();
                        }
                    }
                }
                onItemAdded: (index, item) => {
                    bindActiveTimer.start();
                }
                onItemRemoved: (index, item) => {
                    bindActiveTimer.start();
                }
            }
        }

        // Information tiles
        GridLayout {
            objectName: "informationTiles"
            Layout.fillWidth: true
            Layout.maximumWidth: appInfo.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            // Not relevant to offline updates
            visible: !appInfo.isOfflineUpgrade

            // One column per visible tile, two per row when the page is narrow
            columns: appInfo.compact ? 2 : (appInfo.isTechnicalPackage ? 3 : 4)
            uniformCellWidths: true
            uniformCellHeights: true
            rowSpacing: Kirigami.Units.largeSpacing
            columnSpacing: Kirigami.Units.largeSpacing

            SoukInfoTile {
                iconName: "package-x-generic"
                label: appInfo.caption(i18ndc("emporium", "@label caption of an information tile", "Version"), "Version", i18n("Version:"))
                value: appInfo.application.versionString
            }

            SoukInfoTile {
                iconName: "download"
                label: i18n("Size")
                value: appInfo.application.sizeDescription
            }

            SoukInfoTile {
                objectName: "licenseTile"
                iconName: appInfo.iconForLicenseType(appInfo.licenseType)
                iconColor: appInfo.colorForLicenseType(appInfo.licenseType)
                label: appInfo.caption(i18ndcp("emporium", "@label caption of an information tile", "License", "Licenses", Math.max(1, appInfo.application.licenses.length)),
                                       appInfo.application.licenses.length > 1 ? "Licenses" : "License",
                                       i18np("License:", "Licenses:", Math.max(1, appInfo.application.licenses.length)))
                value: appInfo.application.licenses.length === 0
                    ? i18nc("The app does not provide any licenses", "Unknown")
                    : appInfo.application.licenses.map(license => license.name).join(i18ndc("emporium", "Separator between license names e.g. 'GPL-3.0, Proprietary'", ", "))
                // The dialog has something to say: a link to a license text, or an explanation
                hasDetails: appInfo.explainedLicenseType !== "free" || appInfo.application.licenses.some(license => (license.url ?? "") !== "")
                onActivated: licensesDialog.open()
            }

            SoukInfoTile {
                visible: !appInfo.isTechnicalPackage
                iconName: "user-identity"
                label: i18ndc("emporium", "@label caption of an information tile: minimum age to use the app", "Age Rating")
                value: appInfo.application.contentRatingMinimumAge === 0
                    ? i18nc("@item As in, the app is suitable for everyone", "Everyone")
                    : i18nc("@item %1 is a person's age in number of years",
                            "%1+", appInfo.application.contentRatingMinimumAge)
                hasDetails: appInfo.application.contentRatingDescription.length > 0
                onActivated: contentRatingDialog.open()
            }
        }

        // Screenshots
        Kirigami.PlaceholderMessage {
            Layout.fillWidth: true

            visible: carousel.hasFailed
            icon.name: "image-missing"
            text: i18nc("@info placeholder message", "Screenshots not available for %1", SoukText.inAutoText(appInfo.application.name))
        }

        CarouselInlineView {
            id: carousel

            Layout.fillWidth: true
            // Undo page paddings so that the header touches the edges. We don't
            // want it to actually be in the header: area since then it wouldn't
            // scroll away, which we do want.
            Layout.leftMargin: -appInfo.leftPadding
            Layout.rightMargin: -appInfo.rightPadding
            // This roughly replicates scaling formula for the screenshots
            // gallery on FlatHub website, adjusted to scale with gridUnit
            Layout.minimumHeight: Math.round((16 + 1/9) * Kirigami.Units.gridUnit)
            Layout.maximumHeight: 30 * Kirigami.Units.gridUnit
            Layout.preferredHeight: Math.round(width / 2) + Math.round((2 + 7/9) * Kirigami.Units.gridUnit)

            edgeMargin: appInfo.padding
            visible: carouselModel.count > 0 && !hasFailed && !appInfo.isTechnicalPackage

            carouselModel: Discover.ScreenshotsModel {
                application: appInfo.application
            }
        }

        // App description section
        ColumnLayout {
            objectName: "descriptionSection"
            Layout.fillWidth: true
            Layout.maximumWidth: appInfo.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.largeSpacing

            // Emporium (lot 14, point 11): an installed application whose publisher wrote no
            // description in the language of the session (Firefox: English only on Flathub, and
            // no metadata in the RPM of Mageia). The desktop file it installed often has a comment
            // in that language ("Comment[fr]=Navigue sur Internet"): it is shown first, and the
            // text of the publisher stays under it, as it is. Nothing is translated here.
            readonly property string translatedComment: {
                const application = appInfo.application;
                const language = Qt.locale().name;
                if (!application.isInstalled || language === "C" || language.startsWith("en") || !descriptionText.looksEnglish(application.longDescription)) {
                    return "";
                }
                // The desktop file the metadata names, then the one named like the package
                const ids = [];
                if (application.appstreamId.length > 0) {
                    ids.push(application.appstreamId.endsWith(".desktop") ? application.appstreamId : application.appstreamId + ".desktop");
                }
                if (application.packageName.length > 0) {
                    ids.push(application.packageName + ".desktop");
                }
                const comment = app.installedDesktopComment(ids);
                if (comment.length > 0 && comment !== application.comment) {
                    console.info("SoukApplicationPage:", application.name, "has no description in the language of the session (" + language
                                 + ") - showing the comment of its desktop file above it:", comment);
                    return comment;
                }
                return "";
            }

            Kirigami.SelectableLabel {
                objectName: "translatedComment"
                Layout.fillWidth: true
                visible: text.length > 0
                text: parent.translatedComment
                textFormat: TextEdit.PlainText
                wrapMode: Text.Wrap

                // Match `level: 1` in Kirigami.Heading
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.35
                font.weight: Font.DemiBold

                Accessible.role: Accessible.Heading
            }

            // Short description
            // Not using Kirigami.Heading here because that component doesn't
            // support selectable text, and we want this to be selectable because
            // it's also used to show the path for local packages, and that makes
            // sense to be selectable
            Kirigami.SelectableLabel {
                Layout.fillWidth: true
                // Not relevant to the offline upgrade use case because we
                // display the info in the header instead
                visible: !appInfo.isOfflineUpgrade && text.length > 0
                text: appInfo.application.comment
                textFormat: TextEdit.PlainText
                wrapMode: Text.Wrap

                // Match `level: 1` in Kirigami.Heading; a plain line when the comment in the
                // language of the session is the heading (Emporium, lot 14)
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * (parent.translatedComment.length > 0 ? 1.1 : 1.35)
                font.weight: Font.DemiBold

                Accessible.role: Accessible.Heading
            }

            // Long app description. Emporium (lot 14): formatted by SoukDescription.qml
            // (paragraphs, lists, the plain text of a package), in a column that is not as wide
            // as the window: lines of 100 characters and more are hard to read
            SoukDescription {
                id: descriptionText

                objectName: "applicationDescription" // for appium tests
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 44
                description: appInfo.application.longDescription
            }
        }

        // Changelog section. Emporium (lot 21): SoukWhatsNew.qml, because the one of Discover never
        // shows
        SoukWhatsNew {
            objectName: "whatsNew"

            Layout.fillWidth: true
            Layout.maximumWidth: appInfo.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter
            application: appInfo.application
        }

        // Reviews section, only while reviews are shown
        Loader {
            Layout.fillWidth: true
            Layout.maximumWidth: appInfo.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            active: appInfo.showReviews && !appInfo.isTechnicalPackage && reviewsLoader.item !== null
            visible: active

            sourceComponent: ColumnLayout {
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Heading {
                    Layout.fillWidth: true
                    text: i18n("Reviews")
                    level: 2
                    type: Kirigami.Heading.Type.Primary
                    wrapMode: Text.Wrap
                }

                Kirigami.LoadingPlaceholder {
                    id: reviewsLoadingPlaceholder
                    Layout.alignment: Qt.AlignHCenter
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 15
                    visible: reviewsLoader.item.model.fetching
                    text: i18n("Loading reviews for %1", SoukText.inAutoText(appInfo.application.name))
                }

                Kirigami.PlaceholderMessage {
                    id: reviewsError
                    Layout.fillWidth: true
                    readonly property bool hasError: reviewsLoader.item.model.backend && reviewsLoader.item.model.backend.errorMessage.length > 0 && text.length > 0 && reviewsLoader.item.model.count === 0 && !reviewsLoadingPlaceholder.visible
                    visible: hasError
                    icon.name: "text-unflow"
                    text: i18nc("@info placeholder message", "Reviews for %1 are temporarily unavailable", SoukText.inAutoText(appInfo.application.name))
                    explanation: reviewsLoader.item.model.backend ? reviewsLoader.item.model.backend.errorMessage : ""
                }

                Kirigami.PlaceholderMessage {
                    Layout.fillWidth: true
                    visible: !reviewsStats.visible && !reviewsLoadingPlaceholder.visible
                    text: i18nc("@Info placeholder message", "No reviews posted yet")
                    explanation: appInfo.application.isInstalled ? "" : i18nc("@info placeholder explanation", "Install to write a review")
                    helpfulAction: Kirigami.Action {
                        enabled: appInfo.application.isInstalled

                        text: appInfo.application.isInstalled ? i18n("Write a Review") : i18n("Install to Write a Review")
                        icon.name: "document-edit"

                        onTriggered: {
                            reviewsLoader.item.openReviewDialog()
                        }
                    }
                }

                ReviewsStats {
                    id: reviewsStats
                    visible: reviewsLoader.item.model.count > 0
                    Layout.fillWidth: true
                    application: appInfo.application
                    reviewsModel: reviewsLoader.item.model
                    model: reviewsLoader.item.model
                    visibleReviews: Math.min(reviewsLoader.item.model.count, appInfo.visibleReviews)
                    compact: appInfo.compact
                }

                // Review-related buttons
                Flow {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    QQC2.Button {
                        visible: reviewsLoader.item.model.count > visibleReviews

                        text: i18nc("@action:button", "Show All Reviews")
                        icon.name: "view-visible"

                        onClicked: {
                            reviewsLoader.item.open()
                        }
                    }

                    QQC2.Button {
                        visible: transactionListener.resource.state !== Discover.AbstractResource.Broken
                              && reviewsLoader.item.model.backend
                              && !reviewsError.visible
                              && reviewsStats.visible
                              && reviewsLoader.item.model.backend.isResourceSupported(appInfo.application)
                        enabled: appInfo.application.isInstalled

                        text: appInfo.application.isInstalled ? i18n("Write a Review") : i18n("Install to Write a Review")
                        icon.name: "document-edit"

                        onClicked: {
                            reviewsLoader.item.openReviewDialog()
                        }
                    }
                }
            }
        }

        // "External Links" section
        ColumnLayout {
            objectName: "externalLinks"

            // Emporium (lot 13): counted from the addresses, not from "visible" of the buttons as
            // in Discover. A button is not visible while this section is hidden, so the section
            // depended on itself: "Binding loop detected for property "visible"" on the page of
            // a plain package (owner's log of 2026-12-15).
            readonly property int visibleButtons: (helpButton.website.length > 0 ? 1 : 0)
                                                + (homepageButton.website.length > 0 ? 1 : 0)
                                                + (donateButton.website.length > 0 ? 1 : 0)
                                                + (bugButton.website.length > 0 ? 1 : 0)
                                                + (contributeButton.website.length > 0 ? 1 : 0)
            visible: visibleButtons > 0 && !appInfo.isTechnicalPackage

            Layout.fillWidth: true
            Layout.maximumWidth: appInfo.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Heading {
                text: i18nc("@title", "External Links")
                level: 2
                type: Kirigami.Heading.Type.Primary
                wrapMode: Text.Wrap
            }

            ColumnLayout {
                Layout.fillWidth: true

                spacing: Kirigami.Units.largeSpacing

                ApplicationResourceButton {
                    id: helpButton

                    visible: website.length > 0

                    icon: "documentation-symbolic"
                    website: application.helpURL.toString()
                    linkText: i18nc("@info text of a web URL", "Read the documentation")
                }

                ApplicationResourceButton {
                    id: homepageButton


                    visible: website.length > 0

                    icon: "internet-services-symbolic"
                    website: application.homepage.toString()
                    linkText: i18nc("@info text of a web URL", "Visit the project's website")
                }

                ApplicationResourceButton {
                    id: donateButton

                    visible: website.length > 0

                    icon: "help-donate-symbolic"
                    website: application.donationURL.toString()
                    linkText: i18nc("@info text of a web URL", "Donate to the project")
                }

                ApplicationResourceButton {
                    id: bugButton

                    visible: website.length > 0

                    icon: "tools-report-bug-symbolic"
                    website: application.bugURL.toString()
                    linkText: i18nc("@info text of a web URL", "Report a bug")
                }

                ApplicationResourceButton {
                    id: contributeButton

                    visible: website.length > 0

                    icon: "applications-development-symbolic"
                    website: application.contributeURL.toString()
                    linkText: i18nc("@info text of a web URL", "Start contributing")
                }
            }
        }

        Repeater {
            model: appInfo.application.bottomObjects

            delegate: Loader {
                required property string modelData

                Layout.fillWidth: true
                Layout.maximumWidth: appInfo.maximumContentWidth
                Layout.alignment: Qt.AlignHCenter

                onModelDataChanged: {
                    setSource(modelData, { resource: Qt.binding(() => appInfo.application) });
                }
            }
        }
    }

    AddonsView {
        id: addonsView

        application: appInfo.application
        parent: appInfo.QQC2.Overlay.overlay
    }

    // Every license of the application with a link to its text, then what
    // the most restrictive kind among them means. Discover showed the links
    // in the page header and one explanation per license; one of the two
    // became unreachable when they moved into the License tile.
    Kirigami.Dialog {
        id: licensesDialog

        parent: appInfo.QQC2.Overlay.overlay
        title: i18nc("@title:window", "License Information")
        standardButtons: Kirigami.Dialog.NoButton
        preferredWidth: Kirigami.Units.gridUnit * 25
        maximumHeight: Kirigami.Units.gridUnit * 30

        ColumnLayout {
            spacing: 0

            Repeater {
                model: appInfo.application.licenses

                delegate: QQC2.ItemDelegate {
                    id: delegate

                    required property var modelData
                    readonly property bool hasUrl: (modelData.url ?? "") !== ""

                    Layout.fillWidth: true
                    background: null
                    // A license without a link is text, not a stop for the Tab key
                    activeFocusOnTab: hasUrl

                    Keys.onReturnPressed: if (hasUrl) { Qt.openUrlExternally(modelData.url); }
                    Keys.onEnterPressed: if (hasUrl) { Qt.openUrlExternally(modelData.url); }
                    Keys.onSpacePressed: if (hasUrl) { Qt.openUrlExternally(modelData.url); }

                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing

                        // Lot 22 (V1 audit, UI-19): the kind of the license is on an icon, by
                        // its shape and its colour; the name is in the colour of the text,
                        // underlined when it leads to the text of the license
                        Kirigami.Icon {
                            objectName: "licenseKind"
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: Kirigami.Units.iconSizes.small
                            source: appInfo.iconForLicenseType(delegate.modelData.licenseType ?? "unclassified")
                            isMask: true
                            color: appInfo.colorForLicenseType(delegate.modelData.licenseType ?? "unclassified")
                            animated: false
                        }

                        Kirigami.UrlButton {
                            objectName: "licenseName"
                            Layout.fillWidth: true
                            // Override some things to keep the right appearance for non-free licenses with no URL.
                            enabled: true
                            font.underline: delegate.hasUrl
                            acceptedButtons: delegate.hasUrl ? Qt.LeftButton : Qt.NoButton
                            mouseArea.cursorShape: delegate.hasUrl ? Qt.PointingHandCursor : undefined

                            // The name of a license comes from the catalogue too
                            text: delegate.modelData.name
                            textFormat: Text.PlainText
                            url: delegate.modelData.url ?? ""
                            horizontalAlignment: Text.AlignLeft
                            normalColor: Kirigami.Theme.textColor
                        }
                    }
                }
            }

            Kirigami.Separator {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                Layout.bottomMargin: Kirigami.Units.largeSpacing
                visible: licenseExplanation.visible && appInfo.application.licenses.length > 0
            }

            TextEdit {
                id: licenseExplanation

                Layout.fillWidth: true
                leftPadding: Kirigami.Units.largeSpacing
                rightPadding: Kirigami.Units.largeSpacing
                bottomPadding: Kirigami.Units.largeSpacing

                visible: text.length > 0
                text: appInfo.explanationForLicenseType(appInfo.explainedLicenseType)
                wrapMode: Text.Wrap
                textFormat: TextEdit.RichText
                readOnly: true

                color: Kirigami.Theme.textColor
                selectedTextColor: Kirigami.Theme.highlightedTextColor
                selectionColor: Kirigami.Theme.highlightColor

                onLinkActivated: url => Qt.openUrlExternally(url)

                HoverHandler {
                    acceptedButtons: Qt.NoButton
                    cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
            }
        }
    }

    Kirigami.PromptDialog {
        id: contentRatingDialog
        parent: appInfo.QQC2.Overlay.overlay
        title: i18n("Content Rating")
        preferredWidth: Kirigami.Units.gridUnit * 25
        standardButtons: Kirigami.Dialog.NoButton

        QQC2.Label {
            text: appInfo.application.contentRatingDescription
            textFormat: Text.MarkdownText
            wrapMode: Text.Wrap
        }
    }
}
