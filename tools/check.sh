#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Raphaël Perrin
# SPDX-License-Identifier: BSD-3-Clause
#
# Single check for the Emporium interface. It
#   1. builds and installs into a private prefix inside the build directory,
#   2. runs qmllint on every QML file added or changed since the upstream base,
#   3. runs the unit tests that need no service,
#   4. starts the application without a display, once per top-level page, and
#      fails if the log contains a QML error,
#   5. checks that the application has its own identity (program, desktop file,
#      D-Bus name, configuration and cache), separate from Discover,
#   6. with --screenshots, also renders every page in Breeze light and dark
#      into docs/screenshots/.
#
# Usage: tools/check.sh [--screenshots] [--no-build]
#
# Environment:
#   EMPORIUM_BUILD_DIR      build directory (default: <repo>/build-check)
#   EMPORIUM_UPSTREAM_BASE  upstream tag the fork is based on (default: v6.5.6)
#   EMPORIUM_RUN_SECONDS    how long each headless run lasts (default: 12)
#   EMPORIUM_LOCALE         locale of the headless runs, e.g. fr_FR.UTF-8

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BUILD_DIR=${EMPORIUM_BUILD_DIR:-$ROOT/build-check}
UPSTREAM_BASE=${EMPORIUM_UPSTREAM_BASE:-v6.5.6}
RUN_SECONDS=${EMPORIUM_RUN_SECONDS:-12}
PREFIX=$BUILD_DIR/prefix
LOG_DIR=$BUILD_DIR/check-logs

DO_BUILD=1
DO_SCREENSHOTS=0
for arg in "$@"; do
    case $arg in
        --screenshots) DO_SCREENSHOTS=1 ;;
        --no-build) DO_BUILD=0 ;;
        -h|--help) sed -n '4,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; exit 2 ;;
    esac
done

step() { printf '\n==> %s\n' "$*"; }
fail() { printf '\nFAILED: %s\n' "$*" >&2; exit 1; }

mkdir -p "$LOG_DIR"

# --- 1. Build ----------------------------------------------------------------

if [ "$DO_BUILD" = 1 ]; then
    step "Building into $BUILD_DIR"
    # The dummy backend gives the headless runs and the screenshots some
    # applications to show. It is never loaded by a normal run of the program.
    cmake -S "$ROOT" -B "$BUILD_DIR" -G Ninja \
        -DCMAKE_BUILD_TYPE=RelWithDebInfo \
        -DCMAKE_INSTALL_PREFIX="$PREFIX" \
        -DBUILD_TESTING=ON \
        -DBUILD_DummyBackend=ON \
        > "$LOG_DIR/configure.log" 2>&1 || { tail -n 30 "$LOG_DIR/configure.log"; fail "cmake configure (see $LOG_DIR/configure.log)"; }
    cmake --build "$BUILD_DIR" > "$LOG_DIR/build.log" 2>&1 || { tail -n 40 "$LOG_DIR/build.log"; fail "build (see $LOG_DIR/build.log)"; }
    # A prefix filled by an older build would keep files that are no longer installed
    rm -rf "$PREFIX"
    cmake --install "$BUILD_DIR" > "$LOG_DIR/install.log" 2>&1 || { tail -n 20 "$LOG_DIR/install.log"; fail "install (see $LOG_DIR/install.log)"; }
    echo "Build OK"
fi

[ -x "$PREFIX/bin/emporium" ] || fail "$PREFIX/bin/emporium not found, run without --no-build first"

# --- Generated and hand-kept files --------------------------------------------

step "Desktop file, metainfo and French catalogue"
"$ROOT/tools/sync-upstream-l10n.py" --check || fail "the desktop or metainfo file is out of date"
"$ROOT/tools/check-po.py" || fail "po/fr/emporium.po does not match the code"
msgfmt --check -o /dev/null "$ROOT/po/fr/emporium.po" || fail "po/fr/emporium.po is not a valid catalogue"
for desktop in "$PREFIX"/share/applications/*.desktop; do
    desktop-file-validate "$desktop" || fail "$desktop is not a valid desktop file"
done
# "pedantic" notes do not fail the validation; the two known ones are the
# upper-case letter of the id and the missing release list.
appstreamcli validate --no-net "$PREFIX/share/metainfo/io.github.vertours.Emporium.metainfo.xml" > "$LOG_DIR/metainfo.log" 2>&1 \
    || { cat "$LOG_DIR/metainfo.log"; fail "the metainfo file is not valid"; }
echo "OK"

# --- 2. qmllint --------------------------------------------------------------

step "qmllint on the QML files added or changed since $UPSTREAM_BASE"

QMLLINT=
for candidate in qmllint-qt6 qmllint6 qmllint /usr/lib64/qt6/bin/qmllint /usr/lib/qt6/bin/qmllint; do
    if command -v "$candidate" > /dev/null 2>&1; then
        QMLLINT=$(command -v "$candidate")
        break
    fi
done
[ -n "$QMLLINT" ] || fail "qmllint not found (Mageia: urpmi qtdeclarative6)"

cd "$ROOT"
mapfile -t QML_FILES < <(
    {
        git diff --name-only --diff-filter=AMR "$UPSTREAM_BASE" -- '*.qml'
        git ls-files --others --exclude-standard -- '*.qml'
    } | sort -u
)
[ "${#QML_FILES[@]}" -gt 0 ] || fail "no QML file differs from $UPSTREAM_BASE: wrong EMPORIUM_UPSTREAM_BASE?"

# Discover registers its C++ types at run time (no .qmltypes file) and its QML
# relies on context properties (i18n(), app, window…), so qmllint cannot
# resolve them. These categories are reported for information only; every
# other category, and any syntax error, fails the check.
LINT_LOG=$LOG_DIR/qmllint.log
if "$QMLLINT" --max-warnings 0 \
        --import info --unqualified info --unresolved-type info \
        --missing-property info --missing-type info --unresolved-alias info \
        "${QML_FILES[@]}" > "$LINT_LOG" 2>&1; then
    echo "qmllint OK: ${#QML_FILES[@]} files, $(grep -c '^Info:' "$LINT_LOG" || true) informational notes in $LINT_LOG"
else
    grep -v '^Info:' "$LINT_LOG" | grep -B1 -A3 -E '^(Warning|Error):' | head -n 80 || true
    fail "qmllint (see $LINT_LOG)"
fi

# --- 3. Unit tests and headless runs --------------------------------------------------------

# prefix.sh is generated by ECM and reads variables that may be unset
set +u
# shellcheck disable=SC1091
source "$BUILD_DIR/prefix.sh"
set -u

RUN_HOME=$BUILD_DIR/check-home
rm -rf "$RUN_HOME"
# "emporium --test" switches Qt to its test mode, which keeps its
# settings in ~/.qttest instead of XDG_CONFIG_HOME: use a private HOME too.
mkdir -p "$RUN_HOME"/{config,cache,data,runtime,home/.qttest/config}
chmod 700 "$RUN_HOME/runtime"

export QT_QPA_PLATFORM=offscreen
export QT_QUICK_BACKEND=software
export QT_QPA_PLATFORMTHEME=kde
export QT_QUICK_CONTROLS_STYLE=org.kde.desktop
export HOME=$RUN_HOME/home
export XDG_CONFIG_HOME=$RUN_HOME/config
export XDG_CACHE_HOME=$RUN_HOME/cache
export XDG_DATA_HOME=$RUN_HOME/data
export XDG_RUNTIME_DIR=$RUN_HOME/runtime
export QT_LOGGING_RULES="qt.qpa.*=false;qml.debug=true"
# Qt wants a UTF-8 locale. EMPORIUM_LOCALE picks the language of the interface,
# e.g. EMPORIUM_LOCALE=fr_FR.UTF-8 (Mageia: urpmi locales-fr).
if [ -n "${EMPORIUM_LOCALE:-}" ]; then
    export LC_ALL=$EMPORIUM_LOCALE LANG=$EMPORIUM_LOCALE LANGUAGE=${EMPORIUM_LOCALE%%.*}
elif ! locale charmap 2> /dev/null | grep -qi 'utf-8'; then
    utf8_locale=$(locale -a 2> /dev/null | grep -i -m 1 -E '\.utf-?8$' || true)
    [ -n "$utf8_locale" ] && export LC_ALL=$utf8_locale
fi
# Qt may be built to log to the journal when stderr is not a terminal; the
# checks below read the log, so force it to stderr.
export QT_FORCE_STDERR_LOGGING=1

# Unit tests (they need the environment set above: no display, UTF-8 locale)

# The upstream tests that pass without services (PackageKit, Flatpak, a
# network connection); the other ones fail or time out on a pristine Discover
# too in a mageia:10 container.
EMPORIUM_TESTS='^(CategoriesTest|listbackends|listmodes)$'

step "Unit tests of Emporium"
TEST_LOG=$LOG_DIR/tests.log
if dbus-run-session -- ctest --test-dir "$BUILD_DIR" -R "$EMPORIUM_TESTS" --output-on-failure > "$TEST_LOG" 2>&1 \
        && ! grep -q 'No tests were found' "$TEST_LOG"; then
    grep -E 'tests passed' "$TEST_LOG"
else
    tail -n 40 "$TEST_LOG"
    fail "unit tests (see $TEST_LOG)"
fi

# Anything Qt reports about a QML file, or a failure to create the window.
QML_ERROR_PATTERN='\.qml:[0-9]+|is not a type|is not installed|Failed to create main window|Failed to import|QQmlComponent|Component is not ready'

# Warnings that unmodified Discover 6.5.5 also prints on Plasma 6.5 / KF 6.22
# (checked by running the pristine v6.5.5 build the same way). They come from
# Kirigami itself or from the sandbox, not from the Emporium QML.
KNOWN_WARNINGS=(
    # Kirigami.Dialog and Kirigami.OverlaySheet (ReviewsPage and AddonsView
    # are overlay sheets) position and size themselves with bindings that Qt
    # reports as loops; the second line of the message is the location
    # inside Kirigami.
    'QML (Dialog|OverlaySheet|ReviewsPage|AddonsView): Binding loop detected for property "(y|implicitHeight)"'
    'kirigami/private/PrivateActionToolButton\.qml:[0-9]+:[0-9]+: QML Binding: Binding loop detected for property "value"'
    '^qrc:/qt/qml/org/kde/kirigami/(dialogs/Dialog|templates/OverlaySheet|private/PrivateActionToolButton)\.qml:[0-9]+(:[0-9]+)?$'
    # Kirigami.PageRow says this when a page is replaced right after being pushed.
    'QML [A-Za-z]+Page: Created graphical object was not placed in the graphics scene'
    # Screenshots of applications and avatars of contributors are downloaded;
    # there may be no network.
    '(CarouselDelegate|kirigamiaddons/components/Avatar)\.qml:[0-9]+:[0-9]+: QML QQuickImage'
    # Kirigami Addons dialogs of the About page complain when the page is left.
    "kirigamiaddons/(formcard/AboutPage|components/MessageDialog)\\.qml:[0-9]+: TypeError: Cannot read property '(width|height)' of null"
)

# check_log <log file> <what was run>
check_log() {
    local known
    known=$(printf '%s\n' "${KNOWN_WARNINGS[@]}")
    if grep -E "$QML_ERROR_PATTERN" "$1" | grep -v -E -f <(echo "$known") > "$1.errors"; then
        cat "$1.errors"
        fail "QML errors while running $2 (full log: $1)"
    fi
}

# color_scheme <BreezeLight|BreezeDark>: make KDE applications started next use it
color_scheme() {
    local scheme
    scheme=/usr/share/color-schemes/$1.colors
    [ -f "$scheme" ] || fail "colour scheme $1 not found (Mageia: urpmi breeze)"
    cp "$scheme" "$XDG_CONFIG_HOME/kdeglobals"
    cp "$scheme" "$HOME/.qttest/config/kdeglobals"
}

color_scheme BreezeLight

# The featured applications normally come from autoconfig.kde.org. Seed the
# cache with applications of the dummy backend so that the banner and the
# "Editor's Choice" row have something to show when there is no network.
FEATURED='["dummy://dummy.1","dummy://dummy.2","dummy://dummy.3","dummy://dummy.4","dummy://dummy.5","dummy://dummy.6","dummy://dummy.7","dummy://dummy.8"]'
for cache in "$XDG_CACHE_HOME/emporium" "$HOME/.qttest/cache/emporium"; do
    mkdir -p "$cache"
    echo "$FEATURED" > "$cache/featured-5.9.json"
done

step "Headless start of every top-level page (${RUN_SECONDS}s each)"
for mode in browsing installed update sources about search; do
    log=$LOG_DIR/run-$mode.log
    rc=0
    timeout "$RUN_SECONDS" dbus-run-session -- \
        "$PREFIX/bin/emporium" --backends dummy-backend --mode "$mode" > "$log" 2>&1 || rc=$?
    # 124: still running when the time was up, which is what we expect
    [ "$rc" = 124 ] || { tail -n 20 "$log"; fail "emporium --mode $mode exited with code $rc (log: $log)"; }
    check_log "$log" "--mode $mode"
    echo "  $mode: OK"
done

# --- Documented upstream changes ----------------------------------------------

step "Modified upstream files are listed in docs/internal/STATE.md"
missing=0
while IFS= read -r file; do
    if ! grep -q -F "\`$file\`" "$ROOT/docs/internal/STATE.md"; then
        echo "  not in the table of \"Moving to a newer Discover\": $file"
        missing=1
    fi
done < <(git -C "$ROOT" diff --name-only --diff-filter=M "$UPSTREAM_BASE" -- . ':!po' ':!README.md' ':!.gitignore')
[ "$missing" = 0 ] || fail "upstream files were modified without being documented"
echo "OK"

# --- 5. Identity -------------------------------------------------------------

# Emporium must be able to live next to the Discover of the distribution: its own
# program, desktop file, metainfo, D-Bus name, configuration and cache.
step "Identity of the application"
for file in bin/emporium share/applications/io.github.vertours.Emporium.desktop share/metainfo/io.github.vertours.Emporium.metainfo.xml; do
    [ -e "$PREFIX/$file" ] || fail "$PREFIX/$file is not installed"
done
[ -e "$PREFIX/share/icons/hicolor/scalable/apps/io.github.vertours.Emporium.svg" ] || fail "the icon of Emporium is not installed"
for file in bin/plasma-discover bin/souk share/applications/org.kde.discover.desktop share/metainfo/org.kde.discover.appdata.xml; do
    [ ! -e "$PREFIX/$file" ] || fail "$PREFIX/$file is installed: it belongs to Discover or to an older name"
done
# No icon of Discover, no handler for links Emporium cannot open, no notifier, no settings module
# (ki18n_install still installs the translations of the last two: kcm_updates.mo, plasma-discover-notifier.mo)
unwanted=$(cd "$PREFIX" && find . \( -name '*plasmadiscover*.png' -o -name '*plasmadiscover*.svg' -o -name '*.snap.desktop' -o -name '*apt.urlhandler.desktop' \
    -o -name '*otifier*.desktop' -o -name 'kcm_updates*' -o -iname '*souk*' \) ! -name '*.mo')
[ -z "$unwanted" ] || fail "installed although Emporium must not ship them: $unwanted"
if grep -r -l -E 'Icon(Name)?=plasmadiscover' "$PREFIX/share" > "$LOG_DIR/icon-users.log" 2> /dev/null; then
    cat "$LOG_DIR/icon-users.log"
    fail "these installed files still use the icon of Discover"
fi
log=$LOG_DIR/run-identity.log
# shellcheck disable=SC2016
names=$(timeout 30 dbus-run-session -- bash -c '
    "$0" --backends dummy-backend > "$1" 2>&1 &
    sleep 8
    dbus-send --session --print-reply --dest=org.freedesktop.DBus / org.freedesktop.DBus.ListNames
    kill $!' "$PREFIX/bin/emporium" "$log" 2> "$LOG_DIR/run-identity-dbus.log") || { tail -n 20 "$log"; fail "could not list the D-Bus names (log: $log)"; }
grep -q '"io.github.vertours.emporium"' <<< "$names" || fail "the D-Bus name io.github.vertours.emporium is not taken"
! grep -q '"org.kde.discover"' <<< "$names" || fail "the D-Bus name of Discover, org.kde.discover, is taken"
for path in "$XDG_CONFIG_HOME/discoverrc" "$XDG_CACHE_HOME/discover" "$XDG_DATA_HOME/discover" \
        "$XDG_CONFIG_HOME/soukrc" "$XDG_CACHE_HOME/souk"; do
    [ ! -e "$path" ] || fail "$path was created: it belongs to Discover or to an older name"
done
# No usage statistics (KUserFeedback keeps its state in files named UserFeedback.<product>)
feedback=$(find "$RUN_HOME" -name 'UserFeedback*' 2> /dev/null)
[ -z "$feedback" ] || fail "telemetry state was created: $feedback"
[ -e "$XDG_CONFIG_HOME/emporiumrc" ] || [ -e "$HOME/.qttest/config/emporiumrc" ] || [ -d "$XDG_CACHE_HOME/emporium" ] \
    || fail "neither emporiumrc nor the emporium cache was created: is the component name still emporium?"
echo "Identity OK: emporium, io.github.vertours.Emporium, D-Bus name io.github.vertours.emporium"

# --- 6. Screenshots ----------------------------------------------------------

if [ "$DO_SCREENSHOTS" = 1 ]; then
    step "Screenshots in docs/screenshots/"
    mkdir -p "$ROOT/docs/screenshots"
    for scheme in BreezeLight BreezeDark; do
        suffix=light
        [ "$scheme" = BreezeDark ] && suffix=dark
        color_scheme "$scheme"
        log=$LOG_DIR/screenshots-$suffix.log
        rc=0
        timeout 180 dbus-run-session -- \
            "$PREFIX/bin/emporium" --test "$ROOT/tools/screenshots.qml" > "$log" 2>&1 || rc=$?
        # With --test the exit code is the number of QML warnings, known ones
        # included, so judge the run on its log instead.
        check_log "$log" "the screenshots ($suffix)"
        grep -q 'screenshots: done' "$log" || { tail -n 30 "$log"; fail "screenshots ($suffix) did not finish, exit code $rc (log: $log)"; }
        if grep -q 'screenshots: could not' "$log"; then
            grep 'screenshots: could not' "$log"
            fail "some screenshots ($suffix) are missing (log: $log)"
        fi
        rm -f "$ROOT/docs/screenshots"/.part-*.png
        ls "$ROOT/docs/screenshots"/*-"$suffix".png > /dev/null 2>&1 || fail "no $suffix screenshot was written: is the $scheme colour scheme applied?"
        echo "  $suffix: OK"
    done
fi

printf '\nAll checks passed.\n'
