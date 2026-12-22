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
# The release of the packages says which commit they are made from
# (V1 audit, V1-RPM-01: every build of a version had the same name, and dnf
# kept the one already installed, "Nothing to do"):
#   - HEAD is the tag emporium-v<version>: release 1, as before
#     (emporium-1.0.0-1.mga10);
#   - any other commit: 0.<date of the commit, UTC, YYYYMMDDhhmmss>.git<short
#     sha> (emporium-0.11.0-0.20261222101500.git1a2b3c4.mga10). It grows from
#     one commit to the next and is always below 1, so "dnf install" of a
#     newer build replaces an older one, and the build of the tag replaces
#     them all. To go back to an older build: "dnf downgrade <file>" (dnf 5
#     also does it for "dnf install <file>"); to install the same build
#     again: "dnf reinstall <file>".
#
# Usage: tools/build-rpm.sh [--print-release]
#   --print-release  print the release the packages of HEAD would have,
#                    without the suffix of the distribution, and stop
#
# Environment:
#   EMPORIUM_RPM_DIR  where rpmbuild works and writes (default:
#                     <repo>/build-rpm). At each run the script deletes its
#                     BUILD, BUILDROOT, RPMS and SOURCES. So it only works
#                     in a directory it made itself (it leaves the file
#                     .emporium-build-rpm there), in an empty one, or in one
#                     that does not exist yet; anything else is refused and
#                     left as it is (V1 audit, V1-RPM-02: pointed at
#                     ~/rpmbuild, it deleted the sources and the packages of
#                     other projects).

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TOPDIR=${EMPORIUM_RPM_DIR:-$ROOT/build-rpm}
SPEC=$ROOT/packaging/rpm/emporium.spec

MARKER=.emporium-build-rpm

PRINT_RELEASE=0
case ${1:-} in
    -h|--help) sed -n '4,/^$/{/^$/!p}' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    --print-release) PRINT_RELEASE=1 ;;
    '') ;;
    *) echo "Unknown option: $1 (see --help)" >&2; exit 2 ;;
esac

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

# The release: 1 on the tag of the version, otherwise the date and the short
# sha of the commit, below 1 (see the header). The date is the one of the
# commit itself (%cd), in UTC, to the second.
if [ -n "$(git -C "$ROOT" tag --points-at HEAD --list "emporium-v$VERSION")" ]; then
    RELEASE=1
else
    RELEASE=0.$(TZ=UTC git -C "$ROOT" log -1 --format=%cd --date=format-local:%Y%m%d%H%M%S HEAD).git$(git -C "$ROOT" rev-parse --short=7 HEAD)
fi
[[ $RELEASE =~ ^(1|0\.[0-9]{14}\.git[0-9a-f]{7,})$ ]] || { echo "tools/build-rpm.sh: unexpected release '$RELEASE'" >&2; exit 1; }
if [ "$PRINT_RELEASE" = 1 ]; then
    echo "$RELEASE"
    exit 0
fi

command -v rpmbuild > /dev/null || { echo "rpmbuild not found: dnf install rpm-build (as root)" >&2; exit 2; }

# Only a directory of this script is emptied: one that has its marker, the
# default one inside the repository (a build directory of this script by its
# name, made before the marker existed), an empty one, or a new one.
if [ -e "$TOPDIR" ] && [ ! -d "$TOPDIR" ]; then
    echo "tools/build-rpm.sh: EMPORIUM_RPM_DIR ($TOPDIR) is not a directory." >&2
    exit 2
fi
if [ -d "$TOPDIR" ] && [ ! -e "$TOPDIR/$MARKER" ] && [ "$TOPDIR" != "$ROOT/build-rpm" ] && [ -n "$(ls -A "$TOPDIR")" ]; then
    {
        echo "tools/build-rpm.sh: $TOPDIR is not empty and was not made by this script (no file $MARKER in it)."
        echo "The script deletes the BUILD, BUILDROOT, RPMS and SOURCES of the directory it works in: nothing was deleted."
        echo "Set EMPORIUM_RPM_DIR to a directory that is empty or does not exist yet, for example $TOPDIR/emporium."
    } >&2
    exit 2
fi
mkdir -p "$TOPDIR"
[ -e "$TOPDIR/$MARKER" ] || echo "Made by tools/build-rpm.sh of Emporium, which deletes BUILD, BUILDROOT, RPMS and SOURCES here at each run." > "$TOPDIR/$MARKER"

rm -rf "$TOPDIR/BUILD" "$TOPDIR/BUILDROOT" "$TOPDIR/RPMS" "$TOPDIR/SOURCES"
mkdir -p "$TOPDIR/SOURCES"
git -C "$ROOT" archive --format=tar.gz --prefix="emporium-$VERSION/" -o "$TOPDIR/SOURCES/emporium-$VERSION.tar.gz" HEAD

# The .spec of the commit, as the sources
git -C "$ROOT" show HEAD:packaging/rpm/emporium.spec > "$TOPDIR/SOURCES/emporium.spec"

echo "==> rpmbuild of $(git -C "$ROOT" rev-parse --short=7 HEAD), release $RELEASE (log: $TOPDIR/rpmbuild.log)"
if ! rpmbuild -bb --define "_topdir $TOPDIR" --define "emporium_release $RELEASE" "$TOPDIR/SOURCES/emporium.spec" > "$TOPDIR/rpmbuild.log" 2>&1; then
    tail -n 30 "$TOPDIR/rpmbuild.log" >&2
    if grep -q 'Failed build dependencies' "$TOPDIR/rpmbuild.log"; then
        echo "Build dependencies are missing: tools/build-mageia.sh deps (as root) installs them." >&2
    fi
    exit 1
fi

echo "==> Packages"
find "$TOPDIR/RPMS" -name '*.rpm' | sort
