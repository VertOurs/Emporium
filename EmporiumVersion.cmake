# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# The version of Emporium. It is defined here and nowhere else: the About
# page, --version and the crash handler read it through EmporiumVersion.h.
#
# It is not the version of KDE Discover the program is based on: that one
# stays PROJECT_VERSION in the top-level CMakeLists.txt, where the plugin
# identifiers, the library versions and the user agent of the firmware
# backend use it (DiscoverVersion.h).
#
# On Main it is the version being prepared: it is raised right after the tag
# emporium-v<version> (CONTRIBUTING.md, "Versions" and "Releases", which also
# list the other places that carry the number).
set(EMPORIUM_VERSION "1.0.1")
