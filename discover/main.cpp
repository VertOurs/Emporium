/*
 *   SPDX-FileCopyrightText: 2012 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
 *   SPDX-FileCopyrightText: 2026 VertOurs (changes for Emporium, see CHANGELOG.md)
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

// #define QT_QML_DEBUG

#include "DiscoverObject.h"
#include "DiscoverVersion.h"
#include "EmporiumVersion.h"
#include <DiscoverBackendsFactory.h>
#include <EmporiumPrefix.h>
#include <KAboutData>
#include <KCrash>
#include <KDBusService>
#include <KLocalizedString>
#include <KWindowSystem>
#include <QApplication>
#include <QCommandLineParser>
#include <QDir>
#include <QQuickStyle>
#include <QStandardPaths>
#include <QSurfaceFormat>
#include <QTextStream>
#include <QWindow>
#if WITH_QTWEBVIEW
#include <QtWebView>
#endif

#include <QProcessEnvironment>

std::unique_ptr<QCommandLineParser> createParser()
{
    // clang-format off
    auto parser = std::make_unique<QCommandLineParser>();
    parser->addOption(QCommandLineOption(QStringLiteral("application"), i18n("Directly open the specified application by its appstream:// URI."), QStringLiteral("name")));
    parser->addOption(QCommandLineOption(QStringLiteral("mime"), i18n("Open with a search for programs that can deal with the given mimetype."), QStringLiteral("name")));
    parser->addOption(QCommandLineOption(QStringLiteral("category"), i18n("Display a list of entries with a category."), QStringLiteral("name")));
    parser->addOption(QCommandLineOption(QStringLiteral("mode"), i18n("Open Discover in a said mode. Modes correspond to the toolbar buttons."), QStringLiteral("name")));
    parser->addOption(QCommandLineOption(QStringLiteral("listmodes"), i18n("List all the available modes.")));
    parser->addOption(QCommandLineOption(QStringLiteral("local-filename"), i18n("Local package file to install"), QStringLiteral("package")));
    parser->addOption(QCommandLineOption(QStringLiteral("listbackends"), i18n("List all the available backends.")));
    parser->addOption(QCommandLineOption(QStringLiteral("search"), i18n("Search string."), QStringLiteral("text")));
    parser->addOption(QCommandLineOption(QStringLiteral("feedback"), i18n("Lists the available options for user feedback")));
    parser->addOption(QCommandLineOption(QStringLiteral("headless-update"), i18n("Starts an update automatically, headless")));
    parser->addOption(QCommandLineOption(QStringLiteral("test"), QStringLiteral("Test file"), QStringLiteral("file.qml")));
    parser->addPositionalArgument(QStringLiteral("urls"), i18n("Supports appstream: url scheme"));
    // clang-format on
    DiscoverBackendsFactory::setupCommandLine(parser.get());
    KAboutData::applicationData().setupCommandLine(parser.get());
    return parser;
}

void processArgs(QCommandLineParser *parser, DiscoverObject *discoverObject)
{
    if (parser->isSet(QStringLiteral("application"))) {
        discoverObject->openApplication(QUrl(parser->value(QStringLiteral("application"))));
    } else if (parser->isSet(QStringLiteral("mime"))) {
        discoverObject->openMimeType(parser->value(QStringLiteral("mime")));
    } else if (parser->isSet(QStringLiteral("category"))) {
        discoverObject->openCategory(parser->value(QStringLiteral("category")));
    } else if (parser->isSet(QStringLiteral("mode"))) {
        discoverObject->openMode(parser->value(QStringLiteral("mode")));
    }

    if (parser->isSet(QStringLiteral("search"))) {
        Q_EMIT discoverObject->openSearch(parser->value(QStringLiteral("search")));
    }

    if (parser->isSet(QStringLiteral("local-filename"))) {
        discoverObject->openLocalPackage(QUrl::fromUserInput(parser->value(QStringLiteral("local-filename")), QDir::currentPath(), QUrl::AssumeLocalFile));
    }

    if (parser->isSet(QStringLiteral("headless-update"))) {
        discoverObject->startHeadlessUpdate();
    }

    const auto positionalArguments = parser->positionalArguments();
    for (const QString &arg : positionalArguments) {
        const QUrl url = QUrl::fromUserInput(arg, QDir::currentPath(), QUrl::AssumeLocalFile);
        if (url.isLocalFile()) {
            discoverObject->openLocalPackage(url);
        } else if (url.scheme() == QLatin1String("apt")) {
            Q_EMIT discoverObject->openSearch(url.host());
        } else {
            discoverObject->openApplication(url);
        }
    }

    if (auto window = discoverObject->mainWindow()) {
        if (window->property("pageStack").value<QObject *>()->property("depth").toInt() == 0) {
            discoverObject->openMode(QStringLiteral("Browsing"));
        }
    }
}

static void raiseWindow(QWindow *window)
{
    KWindowSystem::updateStartupId(window);
    KWindowSystem::activateWindow(window);
}

int main(int argc, char **argv)
{
    // needs to be set before we create the QGuiApplication
    QCoreApplication::setAttribute(Qt::AA_DisableSessionManager, true);
#if WITH_QTWEBVIEW
    { // as required by a QtWebEngine warning
        QCoreApplication::setAttribute(Qt::AA_ShareOpenGLContexts, true);
        QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGLRhi);
    }
    QtWebView::initialize();
#endif

    auto format = QSurfaceFormat::defaultFormat();
    format.setOption(QSurfaceFormat::ResetNotification);
    QSurfaceFormat::setDefaultFormat(format);

    // Default to org.kde.desktop style unless the user forces another style
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE")) {
        QQuickStyle::setStyle(QStringLiteral("org.kde.desktop"));
    }
    QApplication app(argc, argv);
    // Emporium (lot 15): its plugins and catalogues, in the prefix it is installed in
    EmporiumPrefix::useOwnDirectories();
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("io.github.vertours.Emporium")));
    app.setAttribute(Qt::AA_DontCreateNativeWidgetSiblings);
    app.setQuitLockEnabled(false);
    KCrash::initialize();
    KLocalizedString::setApplicationDomain("plasma-discover");
    // Emporium (2026): an identity of its own. The component name gives emporiumrc, ~/.cache/emporium
    // and so on; with the organisation domain it gives the unique D-Bus name
    // io.github.vertours.emporium; the desktop file name is also the Wayland application id.
    // The translation domain stays the one of Discover so that the upstream strings stay translated;
    // the strings of Emporium itself are in the "emporium" domain.
    KAboutData about(QStringLiteral("emporium"),
                     QStringLiteral("Emporium"),
                     QStringLiteral(EMPORIUM_VERSION), // Emporium's own version, not the one of Discover
                     // Emporium (lot 16): "A software center", as the README, the metainfo file and the launcher say
                     i18ndc("emporium", "@info what Emporium is, on its About page and in emporium --help", "A software center"),
                     // Emporium (lot 16): version 3 only. The program contains PowerManagementInterface.cpp
                     // (LGPL-3.0-or-later), which cannot be combined with code under version 2 only: the
                     // files of KDE offer version 2 or version 3, so the built program is under version 3
                     // (COPYING). Discover says KAboutLicense::GPL, "GPL v2".
                     KAboutLicense::GPL_V3,
                     // Emporium (lot 17): the second line can be translated
                     QStringLiteral("© 2026 VertOurs\n")
                         + i18ndc("emporium", "@info:credit second copyright line of the About page", "© 2010-2025 the KDE Discover authors"));
    about.setOrganizationDomain("vertours.github.io");
    about.setDesktopFileName(QStringLiteral("io.github.vertours.Emporium"));
    about.setHomepage(QStringLiteral("https://github.com/VertOurs/Emporium"));
    about.setBugAddress("https://github.com/VertOurs/Emporium/issues");
    about.addAuthor(QStringLiteral("VertOurs"), i18ndc("emporium", "@info:credit", "Author and maintainer"));
    // Emporium is KDE Discover with another interface: its authors, as Discover names them.
    // "version" is the version of Discover (DiscoverVersion.h).
    const QString basedOn = i18ndc("emporium", "@info:credit %1 is a version number such as 6.5.6", "Based on KDE Discover %1", version);
    // Emporium (lot 12): also at the top of the About page (SoukAboutPage.qml reads otherText); the
    // owner did not see it in the credits, at the bottom of the page (2026-12-12)
    about.setOtherText(basedOn);
    about.addCredit(i18n("Aleix Pol Gonzalez"),
                    basedOn,
                    QStringLiteral("aleixpol@kde.org"),
                    QStringLiteral("https://proli.net"));
    about.addCredit(i18n("Nate Graham"),
                    basedOn,
                    QStringLiteral("nate@kde.org"),
                    QStringLiteral("https://pointieststick.com/"));
    about.addCredit(i18n("Dan Leinir Turthra Jensen"),
                    basedOn,
                    QStringLiteral("admin@leinir.dk"),
                    QStringLiteral("https://leinir.dk/"));
    about.setProgramLogo(app.windowIcon());

    about.setTranslator(i18nc("NAME OF TRANSLATORS", "Your names"), i18nc("EMAIL OF TRANSLATORS", "Your emails"));

    KAboutData::setApplicationData(about);

    DiscoverObject *discoverObject = nullptr;
    {
        std::unique_ptr<QCommandLineParser> parser(createParser());
        parser->process(app);
        about.processCommandLine(parser.get());
        DiscoverBackendsFactory::processCommandLine(parser.get(), parser->isSet(QStringLiteral("test")));
        const bool feedback = parser->isSet(QStringLiteral("feedback"));
        const bool headlessUpdate = parser->isSet(QStringLiteral("headless-update"));

        if (parser->isSet(QStringLiteral("listbackends"))) {
            QTextStream(stdout) << i18n("Available backends:\n");
            DiscoverBackendsFactory f;
            const auto backendNames = f.allBackendNames(false, true);
            for (const QString &name : backendNames)
                QTextStream(stdout) << " * " << name << '\n';
            return 0;
        }

        if (parser->isSet(QStringLiteral("test"))) {
            QStandardPaths::setTestModeEnabled(true);
        }

        KDBusService *service = !feedback ? new KDBusService(KDBusService::Unique, &app) : nullptr;

        {
            auto options = parser->optionNames();
            options.removeAll(QStringLiteral("backends"));
            options.removeAll(QStringLiteral("test"));
            QVariantMap initialProperties;
            if (!options.isEmpty() || !parser->positionalArguments().isEmpty())
                initialProperties = {{QStringLiteral("currentTopLevel"), QStringLiteral(DISCOVER_BASE_URL "/LoadingPage.qml")}};
            if (feedback || headlessUpdate) {
                initialProperties.insert(QStringLiteral("visible"), false);
            }
            discoverObject = new DiscoverObject(initialProperties);
        }
        if (feedback) {
            QTextStream(stdout) << discoverObject->describeSources() << '\n';
            delete discoverObject;
            return 0;
        } else {
            QObject::connect(service,
                             &KDBusService::activateRequested,
                             discoverObject,
                             [discoverObject](const QStringList &arguments, const QString & /*workingDirectory*/) {
                                 discoverObject->restore();
                                 if (auto window = discoverObject->mainWindow()) {
                                     raiseWindow(window);
                                     if (arguments.isEmpty()) {
                                         return;
                                     }
                                     std::unique_ptr<QCommandLineParser> parser(createParser());
                                     parser->parse(arguments);
                                     processArgs(parser.get(), discoverObject);
                                 }
                             });
        }

        QObject::connect(&app, &QCoreApplication::aboutToQuit, discoverObject, &DiscoverObject::deleteLater);

        processArgs(parser.get(), discoverObject);

        if (parser->isSet(QStringLiteral("listmodes"))) {
            QTextStream(stdout) << i18n("Available modes:\n");
            const auto modes = discoverObject->modes();
            for (const QString &mode : modes)
                QTextStream(stdout) << " * " << mode << '\n';
            delete discoverObject;
            return 0;
        }

        if (parser->isSet(QStringLiteral("test"))) {
            const QUrl testFile = QUrl::fromUserInput(parser->value(QStringLiteral("test")), {}, QUrl::AssumeLocalFile);
            Q_ASSERT(!testFile.isEmpty() && testFile.isLocalFile());

            discoverObject->loadTest(testFile);
        }
    }

    return app.exec();
}
