#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# The automatic check of the RPM package of Emporium: it must install next
# to the package "discover" of Mageia 10 without touching it. It
#   1. builds the packages from the current commit (tools/build-rpm.sh) and
#      runs rpmlint on them and on the .spec: any message that is not in the
#      list below, with its reason, is a failure,
#      checks that their release is the one of the commit (1 on the tag
#      emporium-v<version>, otherwise the date and the short sha of the
#      commit, below 1 and above an older commit for rpm), and that "dnf
#      install" replaces an older build by it, as an upgrade,
#   2. installs "discover", then the package "emporium", with dnf: no file
#      conflict; "rpm -V discover" says nothing; every file of the package is
#      under /usr/lib64/emporium, but the closed list OUTSIDE below; no file
#      of the package is a file of "discover"; Discover keeps the
#      "appstream:" and "flatpak+https:" links, and the RPM and Flatpak files
#      are opened by the same programs as before (xdg-mime),
#   3. runs "emporium --version" through /usr/bin/emporium and
#      "plasma-discover --version",
#   4. starts the installed program under Xvfb, in French, on the real
#      PackageKit, with no variable of an install prefix
#      (tools/tests/real/installed-package.qml): Explore shows RPM
#      applications, the texts of the three translation domains are French;
#      its /proc/<pid>/maps has the library, the plugin and the catalogues of
#      the package and no file of "discover"; it then starts Discover as its
#      "Launch" button does: Discover maps no file of Emporium, inherits no
#      variable that names the prefix, and both keep running,
#   5. installs the optional package emporium-polkit-keep: the link
#      /run/polkit-1/polkitd.conf gives ExpirationSeconds=3600; nothing is
#      created in /etc; a file of the administrator, in /etc or in /run, is
#      left as it is; removing the package removes the link, and only it,
#   6. removes "emporium" with dnf: "rpm -V discover" still says nothing,
#      Discover still starts, and no file named after Emporium is left
#      outside /home.
#
# It installs and removes packages: it only runs as root inside a
# throw-away container (mageia:10), and refuses anything else. That polkitd
# really keeps the password for one hour cannot be seen in a container
# without a session: tools/vm-acceptance.sh plays it in the owner's VM
# (tools/tests/vm/polkit-keep.qml).
#
# Usage: tools/check-rpm.sh [--no-build]
#   --no-build  use the packages tools/build-rpm.sh already made
#
# Environment:
#   EMPORIUM_RPM_DIR   where tools/build-rpm.sh works (default: <repo>/build-rpm);
#                      the logs go to $EMPORIUM_RPM_DIR/check-logs
#   EMPORIUM_REAL_USER the unprivileged user (default: the owner of the
#                      tree, or "tester" when root owns it)

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TOPDIR=${EMPORIUM_RPM_DIR:-$ROOT/build-rpm}
LOG_DIR=$TOPDIR/check-logs
RUN_HOME=$TOPDIR/check-home
PREFIX=/usr/lib64/emporium
KEEP_FILE=/usr/share/emporium-polkit-keep/polkitd.conf
KEEP_LINK=/run/polkit-1/polkitd.conf
ADMIN_FILE=/etc/polkit-1/polkitd.conf
DISPLAY_NUMBER=97

# The files of the package "emporium" that are not under $PREFIX: the
# launcher, and what the desktop must see (docs/internal/STATE.md, "Lot 15
# (RPM)", the inventory). None of them is a file of "discover".
OUTSIDE=(
    /usr/bin/emporium
    /usr/share/applications/io.github.vertours.Emporium.desktop
    /usr/share/icons/hicolor/scalable/apps/io.github.vertours.Emporium.svg
    /usr/share/metainfo/io.github.vertours.Emporium.metainfo.xml
)

# The messages of rpmlint that are kept, each with its reason (extended
# regular expressions, matched against a whole line of rpmlint).
RPMLINT_KNOWN=(
    # rpm strips the debugging information ("strip -g") and keeps the symbol
    # tables: without a -debuginfo package (its files would be outside the
    # prefix), they are what names the functions in the backtrace of a crash
    '^emporium\.[a-z0-9_]+: W: unstripped-binary-or-object /usr/lib64/emporium/'
    # Built on a machine, by tools/build-rpm.sh: not signed, and no build
    # system to name a packager
    ': W: no-signature$'
    ': W: no-packager-tag$'
    # The tag is the SPDX expression of COPYING and of the files; the list of
    # rpmlint 1.11 of Mageia has the older names only ("GPLv2"), and none for CC0
    ': W: invalid-license (GPL-2\.0-only|GPL-3\.0-only|CC0-1\.0)$'
    # Discover has no manual page either; nobody wrote one
    '^emporium\.[a-z0-9_]+: W: no-manual-page-for-binary emporium$'
    # Not a library the program is linked with, which rpm would find: the
    # plugin of dnf5 that gives PackageKit the catalogue of the applications
    # (tools/build-mageia.sh, RUNTIME)
    '^emporium\.[a-z0-9_]+: W: explicit-lib-dependency libdnf5-plugin-appstream$'
    # The optional package: a file for tmpfiles.d is all it has under
    # /usr/lib; its documentation is the comment of its polkitd.conf and
    # docs/POLKIT.md, in the package emporium; the two words are the names of
    # a program and of a file
    '^emporium-polkit-keep\.noarch: W: only-non-binary-in-usr-lib$'
    '^emporium-polkit-keep\.noarch: W: no-documentation$'
    '^emporium-polkit-keep\.noarch: W: spelling-error %description -l en_US (polkitd|conf) '
    # It removes one link, /run/polkit-1/polkitd.conf, after it read that the
    # link is the one of the package
    '^emporium-polkit-keep\.noarch: W: dangerous-command-in-%postun rm$'
    # A build that is not the tag of the version carries its commit in its
    # release (0.<date>.git<sha>, tools/build-rpm.sh), while the %changelog
    # names the release of the tag (1); and the name of its optional package
    # is then longer than the 64 characters of a CD image, which nobody
    # makes of it. A build of the tag has neither warning.
    '^emporium\.[a-z0-9_]+: W: incoherent-version-in-changelog [0-9.]+-1\.mga[0-9]+ [0-9.]+-0\.[0-9]{14}\.git[0-9a-f]+\.mga[0-9]+$'
    '^emporium-polkit-keep\.noarch: W: filename-too-long-for-joliet emporium-polkit-keep-[0-9.]+-0\.[0-9]{14}\.git[0-9a-f]+\.mga[0-9]+\.noarch\.rpm$'
)

DO_BUILD=1
case ${1:-} in
    --no-build) DO_BUILD=0 ;;
    -h|--help) sed -n '4,/^$/{/^$/!p}' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    '') ;;
    *) echo "Unknown option: $1 (see --help)" >&2; exit 2 ;;
esac

refuse() {
    printf 'tools/check-rpm.sh: %s\n' "$*" >&2
    echo "It installs and removes packages: it only runs as root in a throw-away mageia:10 container (CONTRIBUTING.md)." >&2
    exit 2
}
# /.dockerenv: written by Docker in every container (GitHub Actions included);
# /run/.containerenv: the same for Podman.
[ -e /.dockerenv ] || [ -e /run/.containerenv ] || refuse "this is not a container"
[ "$(id -u)" = 0 ] || refuse "not run as root"
command -v dnf > /dev/null || refuse "no dnf here"

step() { printf '\n==> %s\n' "$*"; }
FAILURES=0
good() { printf '  ok: %s\n' "$*"; }
bad() {
    printf '  MISMATCH: %s\n' "$*"
    FAILURES=$((FAILURES + 1))
}
# expect DESCRIPTION COMMAND...: the command must succeed
expect() {
    local what=$1
    shift
    if "$@" > /dev/null 2>&1; then good "$what"; else bad "$what"; fi
}
expect_not() {
    local what=$1
    shift
    if "$@" > /dev/null 2>&1; then bad "$what"; else good "$what"; fi
}
# expect_empty DESCRIPTION TEXT: nothing must be listed
expect_empty() {
    if [ -z "$2" ]; then
        good "$1"
    else
        bad "$1:"
        printf '%s\n' "$2" | head -n 20 | sed 's/^/    | /'
    fi
}

BENCH_USER=${EMPORIUM_REAL_USER:-$(stat -c %U "$ROOT")}
[ "$BENCH_USER" != root ] || BENCH_USER=tester
id "$BENCH_USER" > /dev/null 2>&1 || useradd --create-home "$BENCH_USER"
# The tree as its owner, or as root when root owns it (git refuses the
# repository of another user)
TREE_OWNER=$(stat -c %U "$ROOT")
as_owner() {
    if [ "$TREE_OWNER" = root ]; then
        "$@"
    else
        runuser -u "$TREE_OWNER" -- env "HOME=$(getent passwd "$TREE_OWNER" | cut -d: -f6)" "$@"
    fi
}

XVFB_PID=
BUS_PID=
EMPORIUM_PID=
POLKITD_PID=
BENCH_RULES=/etc/polkit-1/rules.d/00-emporium-rpm-bench.rules
cleanup() {
    local pid
    for pid in "$EMPORIUM_PID" "$BUS_PID" "$XVFB_PID" "$POLKITD_PID"; do
        [ -z "$pid" ] || kill "$pid" 2> /dev/null || true
    done
    # The Discover that Emporium started
    pkill -u "$BENCH_USER" -x plasma-discover 2> /dev/null || true
    rm -f "$BENCH_RULES"
}
trap cleanup EXIT

# --- 0. The bench ---------------------------------------------------------------

step "Bench: packages, user $BENCH_USER, system bus, polkitd, Xvfb"

as_owner mkdir -p "$TOPDIR"
rm -rf "$LOG_DIR" "$RUN_HOME"
mkdir -p "$LOG_DIR" "$RUN_HOME"/{home,config,cache,data,runtime}
chmod 700 "$RUN_HOME/runtime"

# rpm-build and rpmlint: the package; rpmdevtools: rpmdev-vercmp, which
# compares two releases as rpm does; x11-server-xvfb: a display;
# plasma-integration: the KDE platform theme (icons); xdg-utils: xdg-mime;
# polkit and dbus: PackageKit asks polkit when it refreshes its lists;
# desktop-common-data: the menu of the applications of a Mageia desktop
# (/etc/xdg/menus), without which KDE knows no installed application and
# "Launch" starts nothing (seen in the CI: the second run of the job "rpm")
BENCH_PACKAGES=(discover rpm-build rpmlint rpmdevtools x11-server-xvfb plasma-integration xdg-utils polkit dbus procps-ng locales-fr locales-en desktop-common-data)
rpm -q "${BENCH_PACKAGES[@]}" > /dev/null 2>&1 || dnf install -y "${BENCH_PACKAGES[@]}" > "$LOG_DIR/dnf-bench.log" 2>&1 \
    || { tail -n 20 "$LOG_DIR/dnf-bench.log"; echo "could not install the packages of the bench" >&2; exit 1; }
# The image ships the locales packages without their files
if ! locale -a 2> /dev/null | grep -q -i -E '^fr_FR\.utf-?8$'; then
    dnf reinstall -y locales locales-fr locales-en >> "$LOG_DIR/dnf-bench.log" 2>&1 || true
fi
locale -a | grep -q -i -E '^fr_FR\.utf-?8$' || { echo "no fr_FR.UTF-8 locale (dnf reinstall locales locales-fr)" >&2; exit 1; }
chown -R "$BENCH_USER": "$RUN_HOME"

# What an earlier run may have left
if rpm -q emporium > /dev/null 2>&1; then dnf remove -y emporium >> "$LOG_DIR/dnf-bench.log" 2>&1; fi
if rpm -q emporium-polkit-keep > /dev/null 2>&1; then dnf remove -y emporium-polkit-keep >> "$LOG_DIR/dnf-bench.log" 2>&1; fi

# The system bus, as tools/check-real.sh starts it. packagekitd is left to
# D-Bus activation.
system_bus_answers() {
    dbus-send --system --dest=org.freedesktop.DBus --type=method_call --print-reply \
        /org/freedesktop/DBus org.freedesktop.DBus.GetId > /dev/null 2>&1
}
if ! system_bus_answers; then
    mkdir -p /run/dbus
    rm -f /run/dbus/system_bus_socket /run/dbus/pid /run/dbus/messagebus.pid
    [ -s /etc/machine-id ] || dbus-uuidgen --ensure=/etc/machine-id
    dbus-daemon --system --fork
    system_bus_answers || { echo "the system bus did not start" >&2; exit 1; }
fi
# There is no logind session in a container: polkit would ask a password
# nobody can type. This rule answers yes to the test user.
cat > "$BENCH_RULES" << EOF
// Written by tools/check-rpm.sh of Emporium, for a throw-away test container.
polkit.addRule(function(action, subject) {
    if (subject.user == "$BENCH_USER") {
        return polkit.Result.YES;
    }
});
EOF
chmod 644 "$BENCH_RULES"
/usr/lib/polkit-1/polkitd --replace > "$LOG_DIR/polkitd.log" 2>&1 &
POLKITD_PID=$!
for _ in $(seq 1 50); do
    grep -q 'Connected to the system bus' "$LOG_DIR/polkitd.log" 2> /dev/null && break
    sleep 0.2
done
grep -q 'Connected to the system bus' "$LOG_DIR/polkitd.log" || { cat "$LOG_DIR/polkitd.log"; echo "polkitd did not start" >&2; exit 1; }

Xvfb ":$DISPLAY_NUMBER" -screen 0 1280x900x24 -nolisten tcp > "$LOG_DIR/xvfb.log" 2>&1 &
XVFB_PID=$!
for _ in $(seq 1 50); do
    [ -e "/tmp/.X11-unix/X$DISPLAY_NUMBER" ] && break
    sleep 0.2
done
[ -e "/tmp/.X11-unix/X$DISPLAY_NUMBER" ] || { cat "$LOG_DIR/xvfb.log"; echo "Xvfb did not start" >&2; exit 1; }

# The environment of a run: the test user, a home of its own, the display,
# French, and NOTHING of an install prefix (no XDG_DATA_DIRS, QT_PLUGIN_PATH,
# QML_IMPORT_PATH, LD_LIBRARY_PATH): the program must find its parts alone.
RUN_ENV=(
    "HOME=$RUN_HOME/home"
    "XDG_CONFIG_HOME=$RUN_HOME/config"
    "XDG_CACHE_HOME=$RUN_HOME/cache"
    "XDG_DATA_HOME=$RUN_HOME/data"
    "XDG_RUNTIME_DIR=$RUN_HOME/runtime"
    PATH=/usr/local/bin:/usr/bin:/bin
    "DISPLAY=:$DISPLAY_NUMBER"
    QT_QPA_PLATFORM=xcb
    QT_QUICK_BACKEND=software
    QT_QPA_PLATFORMTHEME=kde
    QT_FORCE_STDERR_LOGGING=1
    "QT_LOGGING_RULES=qt.qpa.*=false;qml.debug=true;org.kde.plasma.libdiscover*.info=true"
    LC_ALL=fr_FR.UTF-8
    LANG=fr_FR.UTF-8
    LANGUAGE=fr
)
as_user() { runuser -u "$BENCH_USER" -- env -i "${RUN_ENV[@]}" "$@"; }

# What is on the disk before anything of Emporium is installed, outside
# /home, the tree and the pseudo file systems: compared at the end
named_emporium() {
    find / -xdev \( -path /home -o -path /proc -o -path /sys -o -path /dev -o -path "$ROOT" -o -path "$TOPDIR" \) -prune \
        -o -iname '*emporium*' -print 2> /dev/null | sort
}
named_emporium > "$LOG_DIR/named-before.txt"

handler() { as_user xdg-mime query default "$1" 2> /dev/null; }
# The files Discover opens: an RPM package, a Flatpak bundle, a .flatpakrepo, a .flatpakref
FILE_TYPES=(application/x-rpm application/vnd.flatpak application/vnd.flatpak.repo application/vnd.flatpak.ref)
file_handlers() {
    local type
    for type in "${FILE_TYPES[@]}"; do
        printf '%s -> %s\n' "$type" "$(handler "$type")"
    done
}
APPSTREAM_BEFORE=$(handler x-scheme-handler/appstream)
FLATPAK_BEFORE=$(handler x-scheme-handler/flatpak+https)
FILES_BEFORE=$(file_handlers)
echo "  before: appstream: -> ${APPSTREAM_BEFORE:-none}; flatpak+https: -> ${FLATPAK_BEFORE:-none}"
echo "  before: $(echo "$FILES_BEFORE" | tr '\n' ';')"
expect_empty 'nothing of the desktop names Emporium before the installation' "$(grep -r -i -l emporium /usr/share/applications 2> /dev/null || true)"
expect '"appstream:" links open Discover before the installation' test "$APPSTREAM_BEFORE" = org.kde.discover.urlhandler.desktop
expect '"flatpak+https:" links open Discover before the installation' test "$FLATPAK_BEFORE" = org.kde.discover.flatpak.desktop
expect_empty '"rpm -V discover" says nothing before the installation' "$(rpm -V discover 2>&1 || true)"

# --- 1. The packages --------------------------------------------------------------

step "Packages: tools/build-rpm.sh, rpmlint"

if [ "$DO_BUILD" = 1 ]; then
    as_owner env "EMPORIUM_RPM_DIR=$TOPDIR" "$ROOT/tools/build-rpm.sh" 2>&1 | tee "$LOG_DIR/build-rpm.log" | sed 's/^/  /'
fi
VERSION=$(sed -n 's/^set(EMPORIUM_VERSION "\([0-9][0-9.]*\)")$/\1/p' "$ROOT/EmporiumVersion.cmake")
mapfile -t RPMS < <(find "$TOPDIR/RPMS" -name '*.rpm' 2> /dev/null | sort)
MAIN_RPM=
KEEP_RPM=
for rpm in "${RPMS[@]}"; do
    case $(rpm -qp --qf '%{NAME}' "$rpm" 2> /dev/null) in
        emporium) MAIN_RPM=$rpm ;;
        emporium-polkit-keep) KEEP_RPM=$rpm ;;
        *) bad "a package nobody expects: $rpm" ;;
    esac
done
[ -n "$MAIN_RPM" ] && [ -n "$KEEP_RPM" ] || { echo "tools/build-rpm.sh did not make emporium and emporium-polkit-keep (see $TOPDIR/rpmbuild.log)" >&2; exit 1; }
good "two packages: $(basename "$MAIN_RPM"), $(basename "$KEEP_RPM")"
expect "the package has the version of EmporiumVersion.cmake: $VERSION" test "$(rpm -qp --qf '%{VERSION}' "$MAIN_RPM")" = "$VERSION"

# The release says which commit the package is made from (V1 audit,
# V1-RPM-01): 1 on the tag emporium-v<version>, otherwise 0.<date of the
# commit>.git<short sha>, which rpm puts below 1 and above the release of an
# older commit. rpmdev-vercmp: 0 the same, 11 the first is newer, 12 the
# second is newer.
vercmp() {
    local rc=0
    rpmdev-vercmp "$1" "$2" > /dev/null 2>&1 || rc=$?
    echo "$rc"
}
RELEASE=$(as_owner "$ROOT/tools/build-rpm.sh" --print-release 2> /dev/null || true)
PACKAGE_RELEASE=$(rpm -qp --qf '%{RELEASE}' "$MAIN_RPM")
TAG_RELEASE=$(rpm --eval '%mkrel 1')
HEAD_SHA=$(as_owner git -C "$ROOT" rev-parse --short=7 HEAD)
echo "  release: $PACKAGE_RELEASE (tools/build-rpm.sh --print-release: ${RELEASE:-nothing}; a build of the tag: $TAG_RELEASE)"
expect 'the release of the package is the one tools/build-rpm.sh announces for HEAD' test -n "$RELEASE" -a "$PACKAGE_RELEASE" = "$(rpm --eval "%mkrel $RELEASE")"
expect 'the polkit-keep package has the same release' test "$(rpm -qp --qf '%{RELEASE}' "$KEEP_RPM")" = "$PACKAGE_RELEASE"
OLDER_RELEASE=
if [ -n "$(as_owner git -C "$ROOT" tag --points-at HEAD --list "emporium-v$VERSION")" ]; then
    expect "HEAD is the tag emporium-v$VERSION: release 1" test "$RELEASE" = 1
    # Any build that is not the tag is below it
    OLDER_RELEASE=$(rpm --eval '%mkrel 0.20200101000000.git0000000')
else
    expect "HEAD is not the tag emporium-v$VERSION: the release carries the date and the short sha of the commit ($HEAD_SHA)" \
        grep -q -x -E "0\.[0-9]{14}\.git${HEAD_SHA}[0-9a-f]*" <<< "$RELEASE"
    expect "rpm puts it below the release of the tag ($TAG_RELEASE)" test "$(vercmp "$VERSION-$PACKAGE_RELEASE" "$VERSION-$TAG_RELEASE")" = 12
    # A build of the day before, with a sha that would sort after any other
    DAY_BEFORE=$(date -u -d "$(sed -E 's/^0\.([0-9]{4})([0-9]{2})([0-9]{2})([0-9]{2})([0-9]{2})([0-9]{2})\..*$/\1-\2-\3 \4:\5:\6/' <<< "$RELEASE") UTC - 1 day" +%Y%m%d%H%M%S 2> /dev/null || true)
    OLDER_RELEASE=$(rpm --eval "%mkrel 0.${DAY_BEFORE:-20200101000000}.gitfffffff")
    expect "and above the release of a commit of the day before ($OLDER_RELEASE)" test "$(vercmp "$VERSION-$PACKAGE_RELEASE" "$VERSION-$OLDER_RELEASE")" = 11
    # The parents of HEAD (two for the merge commit the CI builds): when a
    # parent is older by its date, rpm must find its release older too
    for parent in $(as_owner git -C "$ROOT" rev-list --parents -n 1 HEAD | cut -d' ' -f2-); do
        parent_date=$(TZ=UTC as_owner git -C "$ROOT" log -1 --format=%cd --date=format-local:%Y%m%d%H%M%S "$parent")
        parent_release=$(rpm --eval "%mkrel 0.$parent_date.git$(as_owner git -C "$ROOT" rev-parse --short=7 "$parent")")
        if [ "$parent_date" -lt "$(sed -E 's/^0\.([0-9]{14})\..*$/\1/' <<< "$RELEASE")" ]; then
            expect "the build of the parent commit would be older: $parent_release" test "$(vercmp "$VERSION-$PACKAGE_RELEASE" "$VERSION-$parent_release")" = 11
        else
            echo "  note: the parent ${parent:0:7} does not have an older date than HEAD ($parent_date): not compared"
        fi
    done
fi
rpm -qp --requires "$MAIN_RPM" > "$LOG_DIR/requires.txt"
for package in discover qt5compat6 libdnf5-plugin-appstream; do
    expect "the package requires $package" grep -q -x -F "$package" "$LOG_DIR/requires.txt"
done
expect_empty 'nothing requires, recommends or suggests emporium-polkit-keep' \
    "$(rpm -qp --requires --recommends --suggests --supplements --enhances "$MAIN_RPM" | grep -i polkit-keep || true)"

# The libraries of the prefix are private: dnf must never take this package
# for the provider of a library of Discover (the first build did provide
# libDiscoverCommon.so, as "discover" does)
expect_empty 'the package does not say it provides a library of Discover' "$(rpm -qp --provides "$MAIN_RPM" | grep -i -E '^lib|discover' || true)"
expect_empty 'nor asks the system for its own private libraries' "$(grep -i 'libDiscover' "$LOG_DIR/requires.txt" || true)"

# rpmlint: every line that is a message ("E:" or "W:") must be known
rpmlint "$ROOT/packaging/rpm/emporium.spec" "${RPMS[@]}" > "$LOG_DIR/rpmlint.log" 2>&1 || true
sed 's/^/  rpmlint: /' "$LOG_DIR/rpmlint.log" | tail -n 40
unknown=$(grep -E ': [EW]: ' "$LOG_DIR/rpmlint.log" | grep -v -E -f <(printf '%s\n' "${RPMLINT_KNOWN[@]}" '^$') || true)
expect_empty 'rpmlint has no message but the ones kept with their reason' "$unknown"

# --- 1b. A newer build replaces an older one ---------------------------------------

# V1 audit, V1-RPM-01: with one release for every build, "dnf install" of
# another build of the same version said "Nothing to do" and kept the
# program that was installed. dnf decides on the name, the version and the
# release only, so the older build here is an empty package named
# "emporium" with the version of the real one and the older release
# computed above; two real builds, one after the other, were installed on
# the bench of lot 16 (docs/internal/STATE.md) and are in the owner's
# acceptance test. dnf 5 also goes back to an older build when it is given
# its file ("Downgrading"): what matters here is that it sees the build of
# HEAD as the newer one.
step "dnf install of a build replaces an older build, as an upgrade"

STUB_DIR=$TOPDIR/older-build
rm -rf "$STUB_DIR"
as_owner mkdir -p "$STUB_DIR"
as_owner tee "$STUB_DIR/emporium.spec" > /dev/null << EOF
Name:           emporium
Version:        $VERSION
Release:        $OLDER_RELEASE
Summary:        Stand-in for an older build of Emporium (tools/check-rpm.sh)
License:        CC0-1.0
%description
An empty package with the name and the version of Emporium and an older
release: tools/check-rpm.sh installs it to see dnf replace it.
%files
EOF
if as_owner rpmbuild -bb --define "_topdir $STUB_DIR" "$STUB_DIR/emporium.spec" > "$LOG_DIR/older-build.log" 2>&1 \
        && OLDER_RPM=$(find "$STUB_DIR/RPMS" -name 'emporium-*.rpm' | head -n 1) && [ -n "$OLDER_RPM" ] \
        && dnf install -y "$OLDER_RPM" > "$LOG_DIR/dnf-older.log" 2>&1; then
    expect "an older build is installed: emporium-$VERSION-$OLDER_RELEASE" test "$(rpm -q --qf '%{VERSION}-%{RELEASE}' emporium)" = "$VERSION-$OLDER_RELEASE"
    dnf install -y "$MAIN_RPM" > "$LOG_DIR/dnf-replace.log" 2>&1 || true
    expect "dnf install of the build of HEAD replaces it: emporium-$VERSION-$PACKAGE_RELEASE" \
        test "$(rpm -q --qf '%{VERSION}-%{RELEASE}\n' emporium)" = "$VERSION-$PACKAGE_RELEASE"
    expect 'the program of the package is there' test -x "$PREFIX/bin/emporium"
    expect 'for dnf it is an upgrade, not "Nothing to do"' grep -q -E '^Upgrading:' "$LOG_DIR/dnf-replace.log"
    expect_not 'and not a downgrade' grep -q -E '^Downgrading:' "$LOG_DIR/dnf-replace.log"
    # Back to a system without the package, for the installation below
    dnf remove -y emporium > "$LOG_DIR/dnf-remove-replaced.log" 2>&1 || true
    expect_not 'removed again before the installation below' rpm -q emporium
else
    bad "the stand-in for an older build could not be made or installed:"
    tail -n 20 "$LOG_DIR/older-build.log" "$LOG_DIR/dnf-older.log" 2> /dev/null | sed 's/^/    | /'
fi

# --- 2. Next to Discover ------------------------------------------------------------

step "dnf install: emporium next to discover"

if dnf install -y "$MAIN_RPM" > "$LOG_DIR/dnf-install.log" 2>&1; then
    good "dnf install $(basename "$MAIN_RPM"): no conflict"
else
    bad "dnf install failed:"
    tail -n 20 "$LOG_DIR/dnf-install.log" | sed 's/^/    | /'
    echo "RESULT: FAIL ($FAILURES mismatches)"
    exit 1
fi
expect 'discover is still installed' rpm -q discover
expect_empty '"rpm -V discover" says nothing' "$(rpm -V discover 2>&1 || true)"
expect_empty '"rpm -V emporium" says nothing' "$(rpm -V emporium 2>&1 || true)"

rpm -ql emporium | sort > "$LOG_DIR/files-emporium.txt"
rpm -ql discover | sort > "$LOG_DIR/files-discover.txt"
outside=$(grep -v -E "^$PREFIX(/|\$)" "$LOG_DIR/files-emporium.txt" || true)
if [ "$outside" = "$(printf '%s\n' "${OUTSIDE[@]}" | sort)" ]; then
    good "$(wc -l < "$LOG_DIR/files-emporium.txt") files, all under $PREFIX but the ${#OUTSIDE[@]} of the closed list"
else
    bad "the files outside $PREFIX are not the closed list:"
    printf '%s\n' "$outside" | head -n 20 | sed 's/^/    | /'
fi
expect_empty 'no file of emporium is a file of discover' "$(comm -12 "$LOG_DIR/files-emporium.txt" "$LOG_DIR/files-discover.txt")"
# A plugin of Discover must never pass for a plugin of Emporium, nor the
# reverse: each program only takes the plugins that carry its identifier
plugin_id() { grep -a -o -E 'org\.kde\.discover\.[A-Za-z0-9._-]*AbstractResourcesBackendFactory' "$1" | head -n 1; }
ours=$(plugin_id "$PREFIX/lib64/plugins/discover/packagekit-backend.so")
theirs=$(plugin_id /usr/lib64/qt6/plugins/discover/packagekit-backend.so)
echo "  plugin identifiers: Emporium: ${ours:-none}; Discover: ${theirs:-none}"
expect 'the plugins of Emporium have an identifier of their own, not the one of the plugins of Discover' \
    test -n "$ours" -a -n "$theirs" -a "$ours" != "$theirs" -a "${ours#org.kde.discover.emporium.}" != "$ours"
rpm -qL emporium > "$LOG_DIR/licences.txt"
expect 'the licence is in the package (rpm -qL)' grep -q -x -F "$PREFIX/share/licenses/COPYING" "$LOG_DIR/licences.txt"

APPSTREAM_AFTER=$(handler x-scheme-handler/appstream)
FLATPAK_AFTER=$(handler x-scheme-handler/flatpak+https)
echo "  after: appstream: -> ${APPSTREAM_AFTER:-none}; flatpak+https: -> ${FLATPAK_AFTER:-none}"
expect 'Discover keeps the "appstream:" links' test "$APPSTREAM_AFTER" = "$APPSTREAM_BEFORE"
expect 'Discover keeps the "flatpak+https:" links' test "$FLATPAK_AFTER" = "$FLATPAK_BEFORE"
FILES_AFTER=$(file_handlers)
if [ "$FILES_AFTER" = "$FILES_BEFORE" ]; then
    good "the RPM and Flatpak files are opened by the same programs as before"
else
    bad "the RPM or Flatpak files are no longer opened by the same programs: $(echo "$FILES_AFTER" | tr '\n' ';')"
fi
expect_empty 'the desktop sees one desktop file of Emporium, the launcher' \
    "$(find /usr/share/applications /usr/local/share/applications -iname '*emporium*' 2> /dev/null | grep -v -x /usr/share/applications/io.github.vertours.Emporium.desktop || true)"
launcher=$(sed -n 's/^Exec=\([^ ]*\).*/\1/p' /usr/share/applications/io.github.vertours.Emporium.desktop | head -n 1)
expect "the desktop file starts \"$launcher\", which is /usr/bin/emporium" test "$launcher" = emporium -a "$(as_user bash -c 'command -v emporium')" = /usr/bin/emporium

# --- 3. The versions ------------------------------------------------------------------

step "emporium --version, plasma-discover --version"

said=$(as_user /usr/bin/emporium --version 2>> "$LOG_DIR/version.log" || true)
if [ "$said" = "emporium $VERSION" ]; then good "/usr/bin/emporium --version: $said"; else bad "/usr/bin/emporium --version says '$said', expected 'emporium $VERSION'"; fi
said=$(as_user plasma-discover --version 2>> "$LOG_DIR/version.log" || true)
if [[ $said =~ ^discover\ [0-9]+\.[0-9]+ ]]; then good "plasma-discover --version: $said"; else bad "plasma-discover --version says '$said'"; fi

# --- 4. The installed program, and Discover next to it ----------------------------------

step "The installed program under Xvfb, on the real PackageKit, in French"

# The /proc of a process is read as the user of the process: the root of a
# container may not read the one of another user (no CAP_SYS_PTRACE in the
# containers of the CI; seen there: the first run of the job "rpm").
proc_read() { as_user cat "/proc/$1/$2" 2> /dev/null || true; }
proc_exe() { as_user readlink "/proc/$1/exe" 2> /dev/null || true; }
# maps_of PID: the files the process maps
maps_of() { proc_read "$1" maps | awk '$6 ~ /^\// { print $6 }' | sort -u; }
# environ_of PID: its environment, one variable per line
environ_of() { proc_read "$1" environ | tr '\0' '\n' | sort; }

# One session bus for both programs, as in a desktop session
BUS_ADDRESS=$(as_user dbus-daemon --session --fork --print-address=1 --print-pid=3 3> "$LOG_DIR/bus.pid" 2> "$LOG_DIR/bus.log")
BUS_PID=$(cat "$LOG_DIR/bus.pid" 2> /dev/null || true)
[ -n "$BUS_ADDRESS" ] || { cat "$LOG_DIR/bus.log"; echo "the session bus did not start" >&2; exit 1; }

EMPORIUM_LOG=$LOG_DIR/emporium.log
as_user touch "$EMPORIUM_LOG" 2> /dev/null || { touch "$EMPORIUM_LOG"; chown "$BENCH_USER": "$EMPORIUM_LOG"; }
chown "$BENCH_USER": "$LOG_DIR"
as_user env "DBUS_SESSION_BUS_ADDRESS=$BUS_ADDRESS" timeout 600 /usr/bin/emporium \
    --test "$ROOT/tools/tests/real/installed-package.qml" --backends packagekit-backend > "$EMPORIUM_LOG" 2>&1 &
EMPORIUM_PID=$!

ready=0
for _ in $(seq 1 300); do
    if grep -a -q 'installed-package: READY' "$EMPORIUM_LOG"; then
        ready=1
        break
    fi
    kill -0 "$EMPORIUM_PID" 2> /dev/null || break
    sleep 1
done
grep -a -E '^qml: installed-package: ' "$EMPORIUM_LOG" | sed 's/^qml: /    /' || true
if [ "$ready" = 1 ]; then
    good "the installed program started and shows Explore"
else
    bad "the installed program did not get to Explore (log: $EMPORIUM_LOG)"
    tail -n 20 "$EMPORIUM_LOG" | sed 's/^/    | /'
fi

if [ "$ready" = 1 ]; then
    # The process of the program itself, not the "timeout" that started it;
    # the newest one: a container keeps the processes that ended before
    program_pid=$(pgrep -n -u "$BENCH_USER" -x emporium || true)
    expect "the program that runs is $PREFIX/bin/emporium" test "$(proc_exe "$program_pid")" = "$PREFIX/bin/emporium"
    maps_of "$program_pid" > "$LOG_DIR/maps-emporium.txt"
    echo "  /proc/$program_pid/maps: $(wc -l < "$LOG_DIR/maps-emporium.txt") files, $(grep -c "^$PREFIX/" "$LOG_DIR/maps-emporium.txt" || true) under $PREFIX"
    for part in lib64/plasma-discover/libDiscoverCommon.so lib64/plugins/discover/packagekit-backend.so \
        share/locale/fr/LC_MESSAGES/emporium.mo share/locale/fr/LC_MESSAGES/plasma-discover.mo share/locale/fr/LC_MESSAGES/libdiscover.mo; do
        expect "it maps its own $part" grep -q -x -F "$PREFIX/$part" "$LOG_DIR/maps-emporium.txt"
    done
    expect_empty 'it maps no file of the package discover' "$(comm -12 "$LOG_DIR/maps-emporium.txt" "$LOG_DIR/files-discover.txt")"
    # Outside its prefix and the home of this run, whose path may hold any name
    # (the tree of the CI is /__w/Emporium/Emporium: the third run of the job "rpm")
    expect_empty 'it maps no library, plugin or catalogue named after Discover outside its prefix' \
        "$(grep -v -e "^$PREFIX/" -e "^$RUN_HOME/" "$LOG_DIR/maps-emporium.txt" | grep -i -E 'discover' || true)"
    expect_not 'it refused or failed to load no plugin' grep -a -q -E "doesn't have the right IID|error loading|Didn't find any Discover backend" "$EMPORIUM_LOG"

    # Discover, started by Emporium as its "Launch" button does: what an
    # application started from Emporium inherits is in its /proc
    launched=0
    for _ in $(seq 1 120); do
        if grep -a -q 'installed-package: LAUNCHED' "$EMPORIUM_LOG"; then
            launched=1
            break
        fi
        kill -0 "$EMPORIUM_PID" 2> /dev/null || break
        sleep 1
    done
    expect 'Emporium started Discover from its page ("Launch")' test "$launched" = 1
    sleep 20
    discover_pid=$(pgrep -n -u "$BENCH_USER" -x plasma-discover || true)
    if [ -n "$discover_pid" ] && [ "$(proc_exe "$discover_pid")" = /usr/bin/plasma-discover ]; then
        good "Discover runs next to Emporium, 20 s after it was started"
        maps_of "$discover_pid" > "$LOG_DIR/maps-discover.txt"
        expect 'Discover maps its own libDiscoverCommon.so' grep -q -x -F /usr/lib64/plasma-discover/libDiscoverCommon.so "$LOG_DIR/maps-discover.txt"
        expect 'Discover maps its own PackageKit plugin' grep -q -x -F /usr/lib64/qt6/plugins/discover/packagekit-backend.so "$LOG_DIR/maps-discover.txt"
        expect_empty 'Discover maps no file of the package emporium' "$(comm -12 "$LOG_DIR/maps-discover.txt" "$LOG_DIR/files-emporium.txt")"
        expect_empty 'nor any file named after Emporium, outside the home of this run' \
            "$(grep -v "^$RUN_HOME/" "$LOG_DIR/maps-discover.txt" | grep -i -E 'emporium' || true)"
        # The environment Discover got from Emporium, against the one Emporium
        # was started with: nothing names the prefix, and no variable that
        # tells Qt or XDG where to look was added
        environ_of "$program_pid" > "$LOG_DIR/environ-emporium.txt"
        environ_of "$discover_pid" > "$LOG_DIR/environ-discover.txt"
        expect 'both environments could be read' test -s "$LOG_DIR/environ-emporium.txt" -a -s "$LOG_DIR/environ-discover.txt"
        added=$(comm -13 "$LOG_DIR/environ-emporium.txt" "$LOG_DIR/environ-discover.txt" | cut -d= -f1 | tr '\n' ' ')
        echo "  variables Discover has and Emporium was not started with: ${added:-none}"
        expect_empty 'no variable of the launched Discover names the prefix of Emporium' "$(grep -i -F "$PREFIX" "$LOG_DIR/environ-discover.txt" || true)"
        expect_empty 'the launched Discover got no XDG_DATA_DIRS, QT_PLUGIN_PATH, QML_IMPORT_PATH, QML2_IMPORT_PATH or LD_LIBRARY_PATH' \
            "$(grep -E '^(XDG_DATA_DIRS|XDG_CONFIG_DIRS|QT_PLUGIN_PATH|QML_IMPORT_PATH|QML2_IMPORT_PATH|LD_LIBRARY_PATH|LD_PRELOAD)=' "$LOG_DIR/environ-discover.txt" || true)"
    else
        bad "Discover does not run next to Emporium (log: $EMPORIUM_LOG)"
    fi
    expect 'Emporium still runs while Discover runs' kill -0 "$program_pid"
    [ -z "$discover_pid" ] || kill "$discover_pid" 2> /dev/null || true
fi

rc=0
wait "$EMPORIUM_PID" || rc=$?
EMPORIUM_PID=
if [ "$rc" = 0 ] && grep -a -q -E '^qml: installed-package: RESULT: PASS' "$EMPORIUM_LOG"; then
    good "installed-package.qml checked itself: PASS"
else
    bad "installed-package.qml: exit code $rc (log: $EMPORIUM_LOG)"
    tail -n 15 "$EMPORIUM_LOG" | sed 's/^/    | /'
fi
expect 'the texts of the domain "emporium" are French' grep -a -q -x -F 'qml: installed-package: emporium: Explorer' "$EMPORIUM_LOG"
expect 'the texts of the domain "plasma-discover" are French' grep -a -q -x -F 'qml: installed-package: plasma-discover: Installé(s)' "$EMPORIUM_LOG"
expect 'the texts of the domain "libdiscover" are French' grep -a -q -x -F 'qml: installed-package: libdiscover: Jeux' "$EMPORIUM_LOG"
kill "$BUS_PID" 2> /dev/null || true
BUS_PID=

# --- 5. The optional package ----------------------------------------------------------

step "emporium-polkit-keep: the password kept for one hour, optional"

link_is_ours() { [ -L "$KEEP_LINK" ] && [ "$(readlink "$KEEP_LINK")" = "$KEEP_FILE" ]; }
state_of() { if [ -e "$1" ] || [ -L "$1" ]; then stat -c '%F %s %Y' "$1"; sha256sum < "$1" 2> /dev/null || true; else echo absent; fi; }

rm -f "$KEEP_LINK"
expect_not "no $ADMIN_FILE on a new Mageia 10" test -e "$ADMIN_FILE"
expect_not 'the package is not installed with emporium' rpm -q emporium-polkit-keep

# 5a. A machine as installed: nothing in /etc, nothing in /run
if dnf install -y "$KEEP_RPM" > "$LOG_DIR/dnf-keep.log" 2>&1; then good "dnf install $(basename "$KEEP_RPM")"; else bad "dnf install of the optional package failed (see $LOG_DIR/dnf-keep.log)"; fi
expect "$KEEP_LINK is a link to $KEEP_FILE" link_is_ours
expect 'read through the link: ExpirationSeconds=3600 in [Polkitd]' \
    test "$(sed -n '/^\[Polkitd\]$/,$p' "$KEEP_LINK" 2> /dev/null | grep -c -x 'ExpirationSeconds=3600')" = 1
expect "polkitd, which runs as the user polkitd, can read it" runuser -u polkitd -- cat "$KEEP_LINK"
expect_not "no $ADMIN_FILE was created" test -e "$ADMIN_FILE"
expect_empty 'the package owns no file under /etc' "$(rpm -ql emporium-polkit-keep | grep '^/etc' || true)"
# V1 audit, V1-RPM-06: a restart of polkitd forgets what it has authorised in
# every session. The installation (and each update) only makes it read its
# files again; the removal restarts it, because without a file that has the
# key polkitd keeps the last value it read (measured under systemd,
# docs/internal/STATE.md, lot 17, point 6: there is no systemd here, so the
# scripts of the package are read).
keep_script() { rpm -q --qf "%{$1}" emporium-polkit-keep | grep -v '^ *#' | grep -o -E 'systemctl [a-z-]+ polkit\.service' || true; }
expect 'the installation makes polkitd read its files again, without a restart' test "$(keep_script POSTIN)" = 'systemctl try-reload-or-restart polkit.service'
expect 'the removal restarts polkitd: a reload would leave one hour' test "$(keep_script POSTUN)" = 'systemctl try-restart polkit.service'
# At the next start of the system /run is empty: the tmpfiles.d file makes the link again
rm -f "$KEEP_LINK"
systemd-tmpfiles --create emporium-polkit-keep.conf > "$LOG_DIR/tmpfiles.log" 2>&1 || true
expect 'after a restart (an empty /run), systemd-tmpfiles makes the link again' link_is_ours
if dnf remove -y emporium-polkit-keep >> "$LOG_DIR/dnf-keep.log" 2>&1; then good "dnf remove emporium-polkit-keep"; else bad "dnf remove of the optional package failed (see $LOG_DIR/dnf-keep.log)"; fi
expect_not 'after the removal, the link is gone' test -e "$KEEP_LINK" -o -L "$KEEP_LINK"
expect_not 'and the file of the package too' test -e "$KEEP_FILE"

# 5b. The administrator has files of their own, in /etc and in /run: untouched
printf '[Polkitd]\nExpirationSeconds=600\n' > "$ADMIN_FILE"
mkdir -p "$(dirname "$KEEP_LINK")"
printf '[Polkitd]\nExpirationSeconds=900\n' > "$KEEP_LINK"
touch -d '2026-01-01 00:00:00' "$ADMIN_FILE" "$KEEP_LINK"
etc_before=$(state_of "$ADMIN_FILE")
run_before=$(state_of "$KEEP_LINK")
dnf install -y "$KEEP_RPM" >> "$LOG_DIR/dnf-keep.log" 2>&1 || bad "dnf install of the optional package failed the second time"
expect "a $ADMIN_FILE of the administrator is not touched by the installation" test "$(state_of "$ADMIN_FILE")" = "$etc_before"
expect "a $KEEP_LINK of the administrator is not replaced by the link" test "$(state_of "$KEEP_LINK")" = "$run_before"
dnf remove -y emporium-polkit-keep >> "$LOG_DIR/dnf-keep.log" 2>&1 || bad "dnf remove of the optional package failed the second time"
expect "nor by the removal: $ADMIN_FILE" test "$(state_of "$ADMIN_FILE")" = "$etc_before"
expect "nor by the removal: $KEEP_LINK, which is not the link of the package, stays" test "$(state_of "$KEEP_LINK")" = "$run_before"
rm -f "$ADMIN_FILE" "$KEEP_LINK"
rmdir "$(dirname "$KEEP_LINK")" 2> /dev/null || true

# --- 6. Removal -------------------------------------------------------------------------

step "dnf remove emporium: Discover intact, nothing left"

if dnf remove -y emporium > "$LOG_DIR/dnf-remove.log" 2>&1; then good "dnf remove emporium"; else bad "dnf remove emporium failed (see $LOG_DIR/dnf-remove.log)"; fi
expect_not 'emporium is no longer installed' rpm -q emporium
expect 'discover is still installed' rpm -q discover
expect_empty '"rpm -V discover" says nothing' "$(rpm -V discover 2>&1 || true)"
said=$(as_user plasma-discover --version 2>> "$LOG_DIR/version.log" || true)
if [[ $said =~ ^discover\ [0-9]+\.[0-9]+ ]]; then good "plasma-discover --version still answers: $said"; else bad "plasma-discover --version says '$said' after the removal"; fi
expect 'Discover still has the "appstream:" links' test "$(handler x-scheme-handler/appstream)" = "$APPSTREAM_BEFORE"
expect 'Discover still has the "flatpak+https:" links' test "$(handler x-scheme-handler/flatpak+https)" = "$FLATPAK_BEFORE"
expect 'the RPM and Flatpak files are opened by the same programs as before' test "$(file_handlers)" = "$FILES_BEFORE"
expect_empty 'nothing of the desktop names Emporium any more' "$(grep -r -i -l emporium /usr/share/applications 2> /dev/null || true)"
expect_not "$PREFIX is gone" test -e "$PREFIX"
named_emporium > "$LOG_DIR/named-after.txt"
expect_empty 'no file named after Emporium is left outside /home (compared with before the installation)' \
    "$(comm -13 "$LOG_DIR/named-before.txt" "$LOG_DIR/named-after.txt")"

echo
if [ "$FAILURES" = 0 ]; then
    echo "RESULT: PASS"
else
    echo "RESULT: FAIL ($FAILURES mismatches; logs: $LOG_DIR)"
    exit 1
fi
