# SPDX-FileCopyrightText: 2026 Souk contributors
# SPDX-License-Identifier: BSD-3-Clause

set(EXTRA_LIBS
    packagekit-repo-catalog-fallback
    KF6::Archive
    AppStreamQt
)
add_unit_test(repocatalogfallbacktest RepoCatalogFallbackTest.cpp)
target_include_directories(repocatalogfallbacktest PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/..)
