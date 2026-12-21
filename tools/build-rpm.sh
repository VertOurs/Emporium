#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# Build the RPM packages of Emporium for Mageia 10 from the current commit:
# "git archive" of HEAD, then rpmbuild with packaging/rpm/emporium.spec. The
# last lines it prints are the paths of the packages.
#
#   emporium              the program, in /usr/lib64/emporium, next to the
#                         Discover of Mageia
#   emporium-polkit-keep  optional: the password kept for one hour
#                         (docs/POLKIT.md)
#
# Needs the build dependencies (tools/build-mageia.sh deps) and rpmbuild
# (dnf install rpm-build). It installs nothing and needs no root.
#
# Usage: tools/build-rpm.sh
#
# Environment:
#   EMPORIUM_RPM_DIR  where rpmbuild works and writes (default: <repo>/build-rpm)

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TOPDIR=${EMPORIUM_RPM_DIR:-$ROOT/build-rpm}
SPEC=$ROOT/packaging/rpm/emporium.spec

case ${1:-} in
    -h|--help) sed -n '4,/^$/{/^$/!p}' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    '') ;;
    *) echo "Unknown option: $1 (see --help)" >&2; exit 2 ;;
esac

command -v rpmbuild > /dev/null || { echo "rpmbuild not found: dnf install rpm-build (as root)" >&2; exit 2; }
git -C "$ROOT" rev-parse --verify --quiet HEAD > /dev/null || { echo "$ROOT is not a git clone: the sources of the package come from \"git archive\"" >&2; exit 2; }

# One version, the one of EmporiumVersion.cmake; the .spec must say the same
VERSION=$(sed -n 's/^set(EMPORIUM_VERSION "\([0-9][0-9.]*\)")$/\1/p' "$ROOT/EmporiumVersion.cmake")
[ -n "$VERSION" ] || { echo "no EMPORIUM_VERSION in EmporiumVersion.cmake" >&2; exit 1; }
SPEC_VERSION=$(sed -n 's/^Version:[[:space:]]*\([0-9][0-9.]*\)$/\1/p' "$SPEC")
[ "$SPEC_VERSION" = "$VERSION" ] || { echo "packaging/rpm/emporium.spec says version '$SPEC_VERSION', EmporiumVersion.cmake says '$VERSION'" >&2; exit 1; }

# The package is made from the commit, not from the files of the directory
if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]; then
    echo "Note: the changes that are not committed are NOT in the package (it is made from $(git -C "$ROOT" rev-parse --short HEAD))." >&2
fi

rm -rf "$TOPDIR/BUILD" "$TOPDIR/BUILDROOT" "$TOPDIR/RPMS" "$TOPDIR/SOURCES"
mkdir -p "$TOPDIR/SOURCES"
git -C "$ROOT" archive --format=tar.gz --prefix="emporium-$VERSION/" -o "$TOPDIR/SOURCES/emporium-$VERSION.tar.gz" HEAD

# The .spec of the commit, as the sources
git -C "$ROOT" show HEAD:packaging/rpm/emporium.spec > "$TOPDIR/SOURCES/emporium.spec"

echo "==> rpmbuild (log: $TOPDIR/rpmbuild.log)"
if ! rpmbuild -bb --define "_topdir $TOPDIR" "$TOPDIR/SOURCES/emporium.spec" > "$TOPDIR/rpmbuild.log" 2>&1; then
    tail -n 30 "$TOPDIR/rpmbuild.log" >&2
    if grep -q 'Failed build dependencies' "$TOPDIR/rpmbuild.log"; then
        echo "Build dependencies are missing: tools/build-mageia.sh deps (as root) installs them." >&2
    fi
    exit 1
fi

echo "==> Packages"
find "$TOPDIR/RPMS" -name '*.rpm' | sort
