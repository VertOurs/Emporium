#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# The tag of KDE Discover that Emporium is based on. It is written nowhere
# in the tools: it is "v" and the PROJECT_VERSION of CMakeLists.txt, which
# KDE sets in the commit of each of its tags and which a move to a newer
# Discover brings with it. Used by tools/check.sh, tools/check-cpp.sh,
# tools/coverage.sh, tools/check-copyright.sh, tools/check-real.sh and the CI.
#
# The tag is not in the history of Emporium (a new base arrives as one
# squashed pull request), so a clone may not have it: --fetch gets it from
# the mirror of KDE on GitHub when it is missing.
#
# Usage: tools/upstream-base.sh            prints the tag, e.g. v6.6.7
#        tools/upstream-base.sh --fetch    the same, after getting the tag
#                                          if the clone does not have it

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
KDE=https://github.com/KDE/discover.git

VERSION=$(sed -n 's/^set(PROJECT_VERSION "\([0-9][0-9.]*\)")$/\1/p' "$ROOT/CMakeLists.txt")
[ -n "$VERSION" ] || { echo "tools/upstream-base.sh: no PROJECT_VERSION in CMakeLists.txt" >&2; exit 2; }
TAG=v$VERSION

case ${1:-} in
    "") ;;
    --fetch)
        if git -C "$ROOT" rev-parse --verify --quiet "refs/tags/$TAG^{commit}" > /dev/null; then
            echo "tools/upstream-base.sh: the clone has $TAG" >&2
        else
            echo "tools/upstream-base.sh: $TAG is missing, fetching it from $KDE" >&2
            git -C "$ROOT" fetch --quiet --no-tags "$KDE" "refs/tags/$TAG:refs/tags/$TAG" >&2
        fi
        ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
esac
echo "$TAG"
