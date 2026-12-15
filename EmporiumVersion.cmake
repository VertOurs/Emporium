# SPDX-FileCopyrightText: 2026 VertOurs (Raphaël Perrin)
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
# 0.x: before the first release. The second number is the lot.
set(EMPORIUM_VERSION "0.11.0")
