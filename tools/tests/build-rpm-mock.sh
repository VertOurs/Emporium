#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# tools/build-rpm.sh against a fake rpmbuild: what the script does around
# the build, without a compilation (a step of tools/check.sh).
#
#   1. The directory it works in (V1 audit, V1-RPM-02). Pointed at a
#      directory that holds the files of someone else, as ~/rpmbuild, it
#      refuses and deletes nothing; it works in a new directory, in an empty
#      one and in one it made before, and there it does empty SOURCES and
#      RPMS.
#   2. The release it gives the packages (V1 audit, V1-RPM-01): the date and
#      the short sha of the commit, below 1, on a commit that is not the tag
#      of the version; 1 on the tag emporium-v<version>; and "rpm" orders
#      two commits made one after the other (when rpmdev-vercmp is there:
#      tools/check-rpm.sh makes the same comparison in mageia:10).
#
# The fake rpmbuild writes its arguments to a file and makes one empty
# package file. The clone the script runs in is a throw-away one: nothing is
# written to this repository.
#
# Usage: tools/tests/build-rpm-mock.sh

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

CHECKS=0
FAILURES=0
good() {
    CHECKS=$((CHECKS + 1))
    printf '  ok: %s\n' "$*"
}
bad() {
    CHECKS=$((CHECKS + 1))
    FAILURES=$((FAILURES + 1))
    printf '  FAIL: %s\n' "$*"
}
expect() {
    local what=$1
    shift
    if "$@" > /dev/null 2>&1; then good "$what"; else bad "$what"; fi
}

# A clone of HEAD with the script and the .spec of the working tree,
# committed there, so that the test runs what is being written. Without the
# tags: the test makes the one of the version itself, which this repository
# has too once the version is out (lot 18: "tag 'emporium-v…' already exists")
CLONE=$WORK/clone
git clone -q --no-hardlinks --no-tags "$ROOT" "$CLONE"
cp "$ROOT/tools/build-rpm.sh" "$CLONE/tools/build-rpm.sh"
cp "$ROOT/packaging/rpm/emporium.spec" "$CLONE/packaging/rpm/emporium.spec"
cp "$ROOT/EmporiumVersion.cmake" "$CLONE/EmporiumVersion.cmake"
git_clone() { git -C "$CLONE" -c user.name=test -c user.email=test@example.org -c commit.gpgsign=false "$@"; }
git_clone add -A
GIT_COMMITTER_DATE='2026-12-20T10:00:00Z' GIT_AUTHOR_DATE='2026-12-20T10:00:00Z' git_clone commit -q --allow-empty -m "first commit of the test"
VERSION=$(sed -n 's/^set(EMPORIUM_VERSION "\([0-9][0-9.]*\)")$/\1/p' "$CLONE/EmporiumVersion.cmake")

# The fake rpmbuild
BIN=$WORK/bin
mkdir -p "$BIN"
cat > "$BIN/rpmbuild" << 'EOF'
#!/usr/bin/env bash
# Fake rpmbuild of tools/tests/build-rpm-mock.sh
printf '%s\n' "$@" > "$FAKE_RPMBUILD_ARGS"
topdir=
while [ "$#" -gt 0 ]; do
    case $1 in
        --define) case $2 in "_topdir "*) topdir=${2#_topdir } ;; esac; shift ;;
    esac
    shift
done
mkdir -p "$topdir/RPMS/x86_64"
: > "$topdir/RPMS/x86_64/emporium-fake.x86_64.rpm"
EOF
chmod +x "$BIN/rpmbuild"
export FAKE_RPMBUILD_ARGS=$WORK/rpmbuild-args
run() {
    : > "$FAKE_RPMBUILD_ARGS"
    PATH=$BIN:$PATH "$CLONE/tools/build-rpm.sh" "$@"
}

echo "==> The directory tools/build-rpm.sh works in"

# 1. The rpmbuild tree of someone else
OTHER=$WORK/rpmbuild
mkdir -p "$OTHER/SOURCES" "$OTHER/RPMS/x86_64" "$OTHER/SPECS"
echo sources > "$OTHER/SOURCES/other-project-1.0.tar.gz"
echo package > "$OTHER/RPMS/x86_64/other-project-1.0-1.x86_64.rpm"
echo spec > "$OTHER/SPECS/other.spec"
before=$(cd "$OTHER" && find . | sort)
rc=0
EMPORIUM_RPM_DIR=$OTHER run > "$WORK/other.log" 2>&1 || rc=$?
expect "a directory with the files of someone else is refused (exit code $rc)" test "$rc" = 2
expect 'the message says that nothing was deleted and what to do' grep -q -E 'nothing was deleted' "$WORK/other.log"
expect 'and names the directory' grep -q -F "$OTHER" "$WORK/other.log"
expect 'its files are all there' test "$(cd "$OTHER" && find . | sort)" = "$before"
expect 'rpmbuild was not started' test ! -s "$FAKE_RPMBUILD_ARGS"

# 2. A file instead of a directory
echo file > "$WORK/a-file"
rc=0
EMPORIUM_RPM_DIR=$WORK/a-file run > "$WORK/file.log" 2>&1 || rc=$?
expect "a file is refused (exit code $rc)" test "$rc" = 2
expect 'and left as it is' test "$(cat "$WORK/a-file")" = file

# 3. A directory that does not exist yet
NEW=$WORK/new/deeper
rc=0
EMPORIUM_RPM_DIR=$NEW run > "$WORK/new.log" 2>&1 || rc=$?
expect "a directory that does not exist yet is made and used (exit code $rc)" test "$rc" = 0 -a -s "$NEW/SOURCES/emporium-$VERSION.tar.gz"
expect 'the script leaves its marker there' test -f "$NEW/.emporium-build-rpm"
expect 'the last line is the path of a package' test "$(tail -n 1 "$WORK/new.log")" = "$NEW/RPMS/x86_64/emporium-fake.x86_64.rpm"

# 4. The same directory again: what the script made is emptied
echo stale > "$NEW/SOURCES/stale-file"
echo stale > "$NEW/RPMS/x86_64/stale.rpm"
rc=0
EMPORIUM_RPM_DIR=$NEW run > "$WORK/again.log" 2>&1 || rc=$?
expect "a directory the script made is used again (exit code $rc)" test "$rc" = 0
expect 'and its SOURCES and RPMS are emptied first' test ! -e "$NEW/SOURCES/stale-file" -a ! -e "$NEW/RPMS/x86_64/stale.rpm"

# 5. An empty directory
EMPTY=$WORK/empty
mkdir -p "$EMPTY"
rc=0
EMPORIUM_RPM_DIR=$EMPTY run > "$WORK/empty.log" 2>&1 || rc=$?
expect "an empty directory is used (exit code $rc)" test "$rc" = 0 -a -f "$EMPTY/.emporium-build-rpm"

# 6. The default directory, made before the marker existed
mkdir -p "$CLONE/build-rpm/SOURCES"
echo stale > "$CLONE/build-rpm/SOURCES/stale-file"
rc=0
(unset EMPORIUM_RPM_DIR; run > "$WORK/default.log" 2>&1) || rc=$?
expect "the default directory <repo>/build-rpm is used without a marker (exit code $rc)" test "$rc" = 0 -a ! -e "$CLONE/build-rpm/SOURCES/stale-file"
expect 'and gets the marker' test -f "$CLONE/build-rpm/.emporium-build-rpm"
rm -rf "$CLONE/build-rpm"

echo "==> The release of the packages"

release_of_run() { grep -x -E 'emporium_release .*' "$FAKE_RPMBUILD_ARGS" | sed 's/^emporium_release //'; }

SHA1=$(git_clone rev-parse --short=7 HEAD)
FIRST=$(run --print-release)
expect "a commit that is not the tag: the date of the commit in UTC and its short sha: $FIRST" test "$FIRST" = "0.20261220100000.git$SHA1"
EMPORIUM_RPM_DIR=$NEW run > /dev/null 2>&1
expect 'rpmbuild is given that release' test "$(release_of_run)" = "$FIRST"

# A commit made in another time zone, later: the date is read in UTC
GIT_COMMITTER_DATE='2026-12-21T01:30:05+0300' GIT_AUTHOR_DATE='2026-12-21T01:30:05+0300' git_clone commit -q --allow-empty -m "second commit of the test"
SHA2=$(git_clone rev-parse --short=7 HEAD)
SECOND=$(run --print-release)
expect "the next commit, made in another time zone: $SECOND" test "$SECOND" = "0.20261220223005.git$SHA2"

# The tag of the version: release 1; a tag of another version changes nothing
git_clone tag "emporium-v$VERSION.99"
expect "a tag of another version (emporium-v$VERSION.99) does not make it a release" test "$(run --print-release)" = "$SECOND"
git_clone tag "emporium-v$VERSION"
TAGGED=$(run --print-release)
expect "the tag emporium-v$VERSION: release 1" test "$TAGGED" = 1
EMPORIUM_RPM_DIR=$NEW run > /dev/null 2>&1
expect 'rpmbuild is given release 1' test "$(release_of_run)" = 1

# The .spec takes the release it is given, and 1 without one
expect 'the .spec reads emporium_release, and says 1 without it' \
    grep -q -x -F 'Release:        %mkrel %{?emporium_release}%{!?emporium_release:1}' "$CLONE/packaging/rpm/emporium.spec"

# The order, as rpm sees it
if command -v rpmdev-vercmp > /dev/null 2>&1; then
    vercmp() {
        local rc=0
        rpmdev-vercmp "$1" "$2" > /dev/null 2>&1 || rc=$?
        echo "$rc"
    }
    expect "rpm: $SECOND is newer than $FIRST" test "$(vercmp "$VERSION-$SECOND" "$VERSION-$FIRST")" = 11
    expect "rpm: 1 is newer than $SECOND" test "$(vercmp "$VERSION-1" "$VERSION-$SECOND")" = 11
    expect "rpm: with the suffix of a distribution too (1.mga10, $SECOND.mga10)" test "$(vercmp "$VERSION-1.mga10" "$VERSION-$SECOND.mga10")" = 11
else
    echo "  note: no rpmdev-vercmp here (dnf install rpmdevtools): the order is not compared"
fi

echo
if [ "$FAILURES" = 0 ]; then
    echo "tools/build-rpm.sh against a fake rpmbuild: $CHECKS checks, all passed"
else
    echo "tools/build-rpm.sh against a fake rpmbuild: $FAILURES of $CHECKS checks FAILED"
    exit 1
fi
