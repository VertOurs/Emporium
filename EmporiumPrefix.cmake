# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# Emporium next to the Discover of the distribution (lot 15). Included by
# the top-level CMakeLists.txt, after the plugin identifiers are made.
#
# Emporium is installed in a prefix of its own (the RPM package:
# /usr/lib64/emporium), where no standard path of Qt or XDG leads. The
# program is told where it is installed, EmporiumPrefixDirs.h, and looks
# there first (libdiscover/EmporiumPrefix.h): no environment variable is
# needed, so nothing changes for the applications it starts.
set(EMPORIUM_PLUGIN_DIR "${KDE_INSTALL_FULL_PLUGINDIR}")
set(EMPORIUM_DATA_DIR "${KDE_INSTALL_FULL_DATADIR}")
set(EMPORIUM_LOCALE_DIR "${KDE_INSTALL_FULL_LOCALEDIR}")
configure_file(${CMAKE_CURRENT_LIST_DIR}/EmporiumPrefixDirs.h.in ${CMAKE_BINARY_DIR}/EmporiumPrefixDirs.h)

# Qt also looks for plugins in its own directory, where the package
# "discover" has plugins of the same names. A build from an archive would
# give the plugins of Emporium the identifier of the Discover of the same
# version (a build from git gets a random one, see the top-level file), and
# Emporium would accept a plugin of Discover, built for another
# libDiscoverCommon. With an identifier of its own it refuses them.
string(REPLACE "org.kde.discover." "org.kde.discover.emporium." DISCOVER_PLUGIN_IID "${DISCOVER_PLUGIN_IID}")
string(REPLACE "org.kde.discover." "org.kde.discover.emporium." DISCOVER_NOTIFIER_IID "${DISCOVER_NOTIFIER_IID}")
