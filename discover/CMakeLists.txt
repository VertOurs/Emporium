add_subdirectory(icons)
if(BUILD_TESTING)
    add_subdirectory(autotests)
endif()

include_directories(${CMAKE_SOURCE_DIR} ${CMAKE_CURRENT_BINARY_DIR}/..)

ecm_qt_declare_logging_category(plasma_discover_SRCS HEADER discover_debug.h IDENTIFIER DISCOVER_LOG CATEGORY_NAME org.kde.plasma.discover DESCRIPTION "discover" EXPORT DISCOVER)
kconfig_add_kcfg_files(plasma_discover_SRCS discoversettings.kcfgc GENERATE_MOC)

if (TARGET KF6::UserFeedbackCore)
    kconfig_add_kcfg_files(plasma_discover_SRCS plasmauserfeedback.kcfgc GENERATE_MOC)
endif()

add_executable(plasma-discover ${plasma_discover_SRCS}
    main.cpp
    DiscoverObject.cpp
    DiscoverDeclarativePlugin.cpp

    AbstractAppsModel.cpp
    OdrsAppsModel.cpp
    FeaturedModel.cpp
    LimitedRowCountProxyModel.cpp
    UnityLauncher.cpp
    ReadFile.cpp
    PowerManagementInterface.cpp

    DiscoverObject.h
    DiscoverDeclarativePlugin.h

    FeaturedModel.h
    UnityLauncher.h
    ReadFile.h


    resources.qrc
    RefreshNotifier.cpp
)
add_executable(Plasma::Discover ALIAS plasma-discover)
set_target_properties(plasma-discover PROPERTIES INSTALL_RPATH ${CMAKE_INSTALL_FULL_LIBDIR}/plasma-discover)
# Souk: only the installed program is renamed, the target keeps its upstream name
set_target_properties(plasma-discover PROPERTIES OUTPUT_NAME souk)

target_link_libraries(plasma-discover PUBLIC
                                     KF6::Crash
                                     KF6::DBusAddons
                                     KF6::I18n
                                     KF6::ConfigGui
                                     KF6::KIOCore
                                     KF6::KIOGui
                                     KF6::WindowSystem
                                     KF6::Notifications
                                     KF6::JobWidgets
                                     KF6::StatusNotifierItem
                                     KF6::I18nQml
                                     Qt::Widgets
                                     Qt::Quick
                                     Qt::QuickControls2
                                     Discover::Common
)

if (TARGET Qt::WebView)
    target_link_libraries(plasma-discover PUBLIC Qt::WebView)
    target_compile_definitions(plasma-discover PUBLIC -DWITH_QTWEBVIEW=1)
else()
    target_compile_definitions(plasma-discover PUBLIC -DWITH_QTWEBVIEW=0)
endif()

if (TARGET KF6::UserFeedbackCore)
    target_link_libraries(plasma-discover PRIVATE KF6::UserFeedbackCore)
    target_compile_definitions(plasma-discover PRIVATE WITH_FEEDBACK=1)
endif()

install(TARGETS plasma-discover ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})

# if (BUILD_DummyBackend)
#     target_compile_definitions(plasma-discover PRIVATE $<$<CONFIG:Debug>:QT_QML_DEBUG=1>)
# endif()

# Souk: the desktop files and the metainfo file are io.github.vertours.Souk.*, made from files of its
# own. org.kde.discover.desktop.cmake and org.kde.discover.appdata.xml are kept but no longer installed.

# Standard desktop file accepts local files as input.
set(DesktopNoDisplay "false")
find_program(DPKG dpkg)
find_program(RPM rpm)
set(DesktopMimeType "")
if(DPKG)
     set(DesktopMimeType "${DesktopMimeType}application/vnd.debian.binary-package;")
endif()
if(RPM)
     set(DesktopMimeType "${DesktopMimeType}application/x-rpm;")
endif()
if(Flatpak_FOUND)
  set(DesktopMimeType "${DesktopMimeType}application/vnd.flatpak;application/vnd.flatpak.repo;application/vnd.flatpak.ref;")
endif()
set(DesktopExec "souk %F")
configure_file(io.github.vertours.Souk.desktop.cmake ${CMAKE_CURRENT_BINARY_DIR}/io.github.vertours.Souk.desktop)
install(PROGRAMS ${CMAKE_CURRENT_BINARY_DIR}/io.github.vertours.Souk.desktop DESTINATION ${KDE_INSTALL_APPDIR} )

# Support appstream:// URI
set(DesktopNoDisplay "true")
set(DesktopMimeType "x-scheme-handler/appstream;")
set(DesktopExec "souk %U")
configure_file(io.github.vertours.Souk.desktop.cmake ${CMAKE_CURRENT_BINARY_DIR}/io.github.vertours.Souk.urlhandler.desktop)
install(PROGRAMS ${CMAKE_CURRENT_BINARY_DIR}/io.github.vertours.Souk.urlhandler.desktop DESTINATION ${KDE_INSTALL_APPDIR} )

if(Flatpak_FOUND)
    # support Flatpak flatpak+https URI
    set(DesktopNoDisplay "true")
    set(DesktopMimeType "x-scheme-handler/flatpak+https;")
    set(DesktopExec "souk %U")
    configure_file(io.github.vertours.Souk.desktop.cmake ${CMAKE_CURRENT_BINARY_DIR}/io.github.vertours.Souk.flatpak.desktop)
    install(PROGRAMS ${CMAKE_CURRENT_BINARY_DIR}/io.github.vertours.Souk.flatpak.desktop DESTINATION ${KDE_INSTALL_APPDIR} )
endif()

# support snap:/ URI
set(DesktopNoDisplay "true")
set(DesktopMimeType "x-scheme-handler/snap;")
set(DesktopExec "souk %U")
configure_file(io.github.vertours.Souk.desktop.cmake ${CMAKE_CURRENT_BINARY_DIR}/io.github.vertours.Souk.snap.desktop)
install(PROGRAMS ${CMAKE_CURRENT_BINARY_DIR}/io.github.vertours.Souk.snap.desktop DESTINATION ${KDE_INSTALL_APPDIR} )

if(EXISTS "/etc/debian_version")
    set(DesktopNoDisplay "true")
    set(DesktopMimeType "x-scheme-handler/apt")
    set(DesktopExec "souk %U")
    configure_file(io.github.vertours.Souk.desktop.cmake ${CMAKE_CURRENT_BINARY_DIR}/io.github.vertours.Souk.apt.urlhandler.desktop)
    install(PROGRAMS ${CMAKE_CURRENT_BINARY_DIR}/io.github.vertours.Souk.apt.urlhandler.desktop DESTINATION ${KDE_INSTALL_APPDIR} )
endif()

install(FILES plasmadiscoverui.rc DESTINATION ${KDE_INSTALL_KXMLGUIDIR}/plasmadiscover)
install(FILES io.github.vertours.Souk.metainfo.xml DESTINATION ${KDE_INSTALL_METAINFODIR} )
