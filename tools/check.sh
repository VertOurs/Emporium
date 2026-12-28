#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# Single check for the Emporium interface. It
#   1. checks, before any build, that the copyright lines written for
#      Emporium name VertOurs (tools/check-copyright.sh), and runs the tool of
#      the acceptance test in a VM against a fake VBoxManage
#      (tools/tests/vm-acceptance-mock.sh), and the script of the RPM
#      package against a fake rpmbuild (tools/tests/build-rpm-mock.sh), and
#      compares the .spec of the RPM package with EmporiumVersion.cmake and
#      tools/build-mageia.sh,
#   2. builds and installs into a private prefix inside the build directory,
#   3. runs qmllint on every QML file added or changed since the upstream base,
#   4. runs the unit tests that need no service,
#   5. starts the application without a display, once per page, and fails if
#      the log contains a QML error; then runs the keyboard paths of
#      tools/tests/interactions.qml, with one application whose name holds a
#      tag that names an image on a local web server, which must not be
#      asked for it (tools/tests/markup-listener.py),
#   6. checks that the application has its own identity (program, desktop file,
#      D-Bus name, configuration and cache), separate from Discover,
#   7. with --screenshots, also renders every page in Breeze light and dark
#      into docs/screenshots/.
#
# With --sanitizers the build is made with the address and undefined
# behaviour sanitizers (ECM_ENABLE_SANITIZERS, module ECMEnableSanitizers of
# extra-cmake-modules; Mageia: dnf install libasan-devel libubsan-devel), into
# build-asan, and every run above stops at the first report. The detection
# of leaks is off (docs/internal/STATE.md, quality lot, point 4). The options
# of the runs are written to <build directory>/run-env, which
# tools/check-real.sh reads: EMPORIUM_BUILD_DIR=build-asan tools/check-real.sh
# then plays the real scenarios on that build.
#
# With --coverage the build counts the lines that run (GCC's --coverage),
# into build-cov. tools/coverage.sh then measures the files of Emporium,
# after this script and, if wanted, EMPORIUM_BUILD_DIR=build-cov
# tools/check-real.sh.
#
# Usage: tools/check.sh [--screenshots] [--no-build] [--sanitizers | --coverage] [--update-qmllint-baseline]
#
# Environment:
#   EMPORIUM_BUILD_DIR      build directory (default: <repo>/build-check,
#                           <repo>/build-asan with --sanitizers,
#                           <repo>/build-cov with --coverage)
#   EMPORIUM_UPSTREAM_BASE  upstream tag the fork is based on (default: the
#                           one tools/upstream-base.sh prints)
#   EMPORIUM_RUN_SECONDS    how long each headless run lasts (default: 12)
#   EMPORIUM_LOCALE         locale of the headless runs, e.g. fr_FR.UTF-8

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
UPSTREAM_BASE=${EMPORIUM_UPSTREAM_BASE:-$("$ROOT/tools/upstream-base.sh")}
RUN_SECONDS=${EMPORIUM_RUN_SECONDS:-12}

DO_BUILD=1
DO_SCREENSHOTS=0
UPDATE_LINT_BASELINE=0
SANITIZERS=0
COVERAGE=0
for arg in "$@"; do
    case $arg in
        --screenshots) DO_SCREENSHOTS=1 ;;
        --update-qmllint-baseline) UPDATE_LINT_BASELINE=1 ;;
        --no-build) DO_BUILD=0 ;;
        --sanitizers) SANITIZERS=1 ;;
        --coverage) COVERAGE=1 ;;
        -h|--help) sed -n '4,/^$/{/^$/!p}' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; exit 2 ;;
    esac
done

DEFAULT_BUILD_DIR=$ROOT/build-check
CMAKE_VARIANT=()
# How long the keyboard paths may take; instrumented code is slower. 61
# paths take about 5 minutes since lot 22 (49 took 3 min 34 s).
PATHS_TIMEOUT=480
if [ "$SANITIZERS" = 1 ]; then
    DEFAULT_BUILD_DIR=$ROOT/build-asan
    CMAKE_VARIANT=('-DECM_ENABLE_SANITIZERS=address;undefined')
    PATHS_TIMEOUT=1440
fi
if [ "$COVERAGE" = 1 ]; then
    [ "$SANITIZERS" = 0 ] || { echo "--sanitizers and --coverage are two builds: one at a time" >&2; exit 2; }
    DEFAULT_BUILD_DIR=$ROOT/build-cov
    # CMake gives CMAKE_CXX_FLAGS to the link too, which --coverage needs
    CMAKE_VARIANT=('-DCMAKE_CXX_FLAGS=--coverage')
    PATHS_TIMEOUT=960
fi
BUILD_DIR=${EMPORIUM_BUILD_DIR:-$DEFAULT_BUILD_DIR}
PREFIX=$BUILD_DIR/prefix
LOG_DIR=$BUILD_DIR/check-logs

step() { printf '\n==> %s\n' "$*"; }
fail() { printf '\nFAILED: %s\n' "$*" >&2; exit 1; }

mkdir -p "$LOG_DIR"

# --- Copyright lines (no build needed) ----------------------------------------

step "Copyright lines written for Emporium"
EMPORIUM_UPSTREAM_BASE=$UPSTREAM_BASE "$ROOT/tools/check-copyright.sh" \
    || fail "a copyright line written for Emporium does not name VertOurs (tools/check-copyright.sh)"

step "The acceptance test in a VM, against a fake VBoxManage"
"$ROOT/tools/tests/vm-acceptance-mock.sh" > "$LOG_DIR/vm-acceptance-mock.log" 2>&1 \
    || { grep -E 'FAIL|==>' "$LOG_DIR/vm-acceptance-mock.log" | tail -n 30; fail "tools/vm-acceptance.sh (see $LOG_DIR/vm-acceptance-mock.log)"; }
tail -n 1 "$LOG_DIR/vm-acceptance-mock.log"

step "The script of the RPM package, against a fake rpmbuild"
"$ROOT/tools/tests/build-rpm-mock.sh" > "$LOG_DIR/build-rpm-mock.log" 2>&1 \
    || { grep -E 'FAIL|==>' "$LOG_DIR/build-rpm-mock.log" | tail -n 30; fail "tools/build-rpm.sh (see $LOG_DIR/build-rpm-mock.log)"; }
tail -n 1 "$LOG_DIR/build-rpm-mock.log"

# The .spec of the RPM package (tools/build-rpm.sh) says what the build
# says: one version, the one of EmporiumVersion.cmake, and the dependencies
# of tools/build-mageia.sh (what "deps" installs is what rpmbuild asks for).
step "The .spec of the RPM package: version and dependencies"
SPEC=$ROOT/packaging/rpm/emporium.spec
EMPORIUM_VERSION=$(sed -n 's/^set(EMPORIUM_VERSION "\([0-9][0-9.]*\)")$/\1/p' "$ROOT/EmporiumVersion.cmake")
SPEC_VERSION=$(sed -n 's/^Version:[[:space:]]*\([0-9][0-9.]*\)$/\1/p' "$SPEC")
[ -n "$EMPORIUM_VERSION" ] || fail "no EMPORIUM_VERSION in EmporiumVersion.cmake"
[ "$SPEC_VERSION" = "$EMPORIUM_VERSION" ] \
    || fail "packaging/rpm/emporium.spec says version '$SPEC_VERSION', EmporiumVersion.cmake says '$EMPORIUM_VERSION'"
grep -q -E "^\* .* $EMPORIUM_VERSION-[0-9]+(\.mga[0-9]+)?\$" "$SPEC" || fail "the %changelog of packaging/rpm/emporium.spec has no entry for $EMPORIUM_VERSION"
wanted=$(grep -o -E "'(cmake|pkgconfig)\([A-Za-z0-9_+.-]+\)'" "$ROOT/tools/build-mageia.sh" | tr -d "'" | sort -u)
asked=$(sed -n 's/^BuildRequires:[[:space:]]*\(\(cmake\|pkgconfig\)([^)]*)\).*$/\1/p' "$SPEC" | sort -u)
[ -n "$wanted" ] && [ "$wanted" = "$asked" ] \
    || { diff <(echo "$wanted") <(echo "$asked") || true; fail "the BuildRequires of packaging/rpm/emporium.spec are not the BUILD_REQUIRES of tools/build-mageia.sh"; }
read -r -a runtime <<< "$(sed -n 's/^RUNTIME=(\(.*\))$/\1/p' "$ROOT/tools/build-mageia.sh")"
[ "${#runtime[@]}" -gt 0 ] || fail "no RUNTIME=(…) line in tools/build-mageia.sh"
for package in "${runtime[@]}"; do
    grep -q -E "^Requires:[[:space:]]*$package\$" "$SPEC" || fail "packaging/rpm/emporium.spec does not require $package (RUNTIME of tools/build-mageia.sh)"
done
echo "OK: version $EMPORIUM_VERSION, $(echo "$asked" | wc -l) build dependencies"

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
        -DCMAKE_EXPORT_COMPILE_COMMANDS=ON \
        "${CMAKE_VARIANT[@]}" \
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
# "pedantic" notes do not fail the validation; the known one is the
# upper-case letter of the id.
appstreamcli validate --no-net "$PREFIX/share/metainfo/io.github.vertours.Emporium.metainfo.xml" > "$LOG_DIR/metainfo.log" 2>&1 \
    || { cat "$LOG_DIR/metainfo.log"; fail "the metainfo file is not valid"; }
echo "OK"

# --- 2. qmllint --------------------------------------------------------------

step "qmllint on the QML files added or changed since $UPSTREAM_BASE"

QMLLINT=
# The Qt 6 one first: a plain "qmllint" may be the one of Qt 5
for candidate in /usr/lib64/qt6/bin/qmllint /usr/lib/qt6/bin/qmllint qmllint-qt6 qmllint6 qmllint; do
    if command -v "$candidate" > /dev/null 2>&1; then
        QMLLINT=$(command -v "$candidate")
        break
    fi
done
[ -n "$QMLLINT" ] || fail "qmllint not found (Mageia: dnf install qtdeclarative6)"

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
# resolve them: these categories cannot be errors. They are demoted to notes,
# and the notes are compared with a reference file: a note that is not in
# tools/qmllint-baseline.txt fails the check. A note is identified by its
# file, its message and the line of code it points at, not by line numbers.
# After a change that adds notes on purpose (qmllint cannot know better),
# read them, then run tools/check.sh --no-build --update-qmllint-baseline.
LINT_LOG=$LOG_DIR/qmllint.log
LINT_BASELINE=$ROOT/tools/qmllint-baseline.txt
LINT_NOTES=$LOG_DIR/qmllint-notes.txt
if ! "$QMLLINT" --max-warnings 0 \
        --import info --unqualified info --unresolved-type info \
        --missing-property info --missing-type info --unresolved-alias info \
        "${QML_FILES[@]}" > "$LINT_LOG" 2>&1; then
    grep -v '^Info:' "$LINT_LOG" | grep -B1 -A3 -E '^(Warning|Error):' | head -n 80 || true
    fail "qmllint (see $LINT_LOG)"
fi
# "Info: file:line:col: message [category]", then the line of code
awk '
    /^Info: [^ ]+\.qml:[0-9]+:[0-9]+: / {
        file = $2; sub(/:[0-9]+:[0-9]+:$/, "", file)
        message = $0; sub(/^Info: [^ ]+ /, "", message)
        if ((getline code) > 0 && code !~ /^(Info|Warning|Error):|^---/) {
            gsub(/^[ \t]+|[ \t]+$/, "", code)
        } else {
            code = ""
        }
        print file " | " message " | " code
    }' "$LINT_LOG" | LC_ALL=C sort > "$LINT_NOTES"
# A line of the reference is a note, and since the quality lot (2026-12-15)
# " #reason: " and why the note is accepted: a line added from then on must
# have one. --update-qmllint-baseline keeps the reasons of the lines that
# stay and marks the new ones "TODO", which fails the check until someone
# writes the reason.
LINT_REASON_MARK=' #reason: '
if [ "$UPDATE_LINT_BASELINE" = 1 ]; then
    touch "$LINT_BASELINE"
    awk -v mark="$LINT_REASON_MARK" '
        NR == FNR {
            at = index($0, mark)
            note = at ? substr($0, 1, at - 1) : $0
            known[note] = 1
            if (at && !(note in reason)) reason[note] = substr($0, at)
            next
        }
        ($0 in reason) { print $0 reason[$0]; next }
        ($0 in known) { print; next }
        { print $0 mark "TODO" }' "$LINT_BASELINE" "$LINT_NOTES" > "$LINT_BASELINE.new"
    mv "$LINT_BASELINE.new" "$LINT_BASELINE"
    echo "tools/qmllint-baseline.txt rewritten: $(wc -l < "$LINT_BASELINE") notes, $(grep -c -F "${LINT_REASON_MARK}TODO" "$LINT_BASELINE" || true) new ones marked TODO"
fi
[ -f "$LINT_BASELINE" ] || fail "tools/qmllint-baseline.txt is missing (run with --update-qmllint-baseline)"
NEW_NOTES=$(LC_ALL=C comm -23 "$LINT_NOTES" <(sed "s/$LINT_REASON_MARK.*\$//" "$LINT_BASELINE" | LC_ALL=C sort))
if [ -n "$NEW_NOTES" ]; then
    echo "$NEW_NOTES"
    fail "qmllint has notes that are not in tools/qmllint-baseline.txt: fix them, or accept them with --update-qmllint-baseline and write why"
fi
if grep -q -E "${LINT_REASON_MARK}(TODO)?\$" "$LINT_BASELINE"; then
    grep -c -E "${LINT_REASON_MARK}(TODO)?\$" "$LINT_BASELINE"
    fail "lines of tools/qmllint-baseline.txt end with \"#reason: TODO\": replace TODO with why the note is accepted"
fi
echo "qmllint OK: ${#QML_FILES[@]} files, $(wc -l < "$LINT_NOTES") notes, none new"

# --- 3. Unit tests and headless runs --------------------------------------------------------

# prefix.sh is generated by ECM and reads variables that may be unset
set +u
# shellcheck disable=SC1091
source "$BUILD_DIR/prefix.sh"
set -u

RUN_HOME=$BUILD_DIR/check-home
# On a machine with a Plasma session, each private bus of the runs below
# starts xdg-desktop-portal and ksecretd, which outlive their bus: 42 of them
# were found running on the owner's machine (2026-12-08), still writing into
# $RUN_HOME. Stop the processes whose environment names $RUN_HOME, before
# and after the check. Only this user's processes; others are not readable.
reap_strays() {
    local pid
    for pid in $(pgrep -u "$(id -u)" 2> /dev/null); do
        [ "$pid" = "$$" ] && continue
        if tr '\0' '\n' 2> /dev/null < "/proc/$pid/environ" | grep -q -F "$RUN_HOME"; then
            kill "$pid" 2> /dev/null || true
        fi
    done
}
reap_strays
trap reap_strays EXIT
# Services started by an earlier run may still be writing there for a few
# seconds: try again before giving up
for attempt in 1 2 3 4 5; do
    rm -rf "$RUN_HOME" 2> /dev/null && break
    [ "$attempt" = 5 ] && { rm -rf "$RUN_HOME" || fail "cannot empty $RUN_HOME"; }
    sleep 3
done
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
# e.g. EMPORIUM_LOCALE=fr_FR.UTF-8 (Mageia: dnf install locales-fr).
if [ -n "${EMPORIUM_LOCALE:-}" ]; then
    export LC_ALL=$EMPORIUM_LOCALE LANG=$EMPORIUM_LOCALE LANGUAGE=${EMPORIUM_LOCALE%%.*}
elif ! locale charmap 2> /dev/null | grep -qi 'utf-8'; then
    utf8_locale=$(locale -a 2> /dev/null | grep -i -m 1 -E '\.utf-?8$' || true)
    [ -n "$utf8_locale" ] && export LC_ALL=$utf8_locale
fi
# Qt may be built to log to the journal when stderr is not a terminal; the
# checks below read the log, so force it to stderr.
export QT_FORCE_STDERR_LOGGING=1

# The options of an instrumented build, for every run below and, through the
# file run-env, for the runs of tools/check-real.sh.
: > "$BUILD_DIR/run-env"
if [ "$SANITIZERS" = 1 ]; then
    # detect_leaks=0: the detection of leaks is off for now (STATE.md, quality
    # lot, point 4). halt_on_error=1: a report of undefined behaviour ends
    # the program, as a report of the address sanitizer does, so that a run
    # with a report fails. Reports located in files of KDE or of a library
    # can be listed, with their reason, in tools/sanitizers/*.supp.
    export ASAN_OPTIONS="detect_leaks=0:suppressions=$ROOT/tools/sanitizers/asan.supp"
    export UBSAN_OPTIONS="halt_on_error=1:print_stacktrace=1:suppressions=$ROOT/tools/sanitizers/ubsan.supp"
    printf '%s\n' "ASAN_OPTIONS=$ASAN_OPTIONS" "UBSAN_OPTIONS=$UBSAN_OPTIONS" > "$BUILD_DIR/run-env"
fi

# The counts of an earlier run would be added to the ones of this run
if [ "$COVERAGE" = 1 ]; then
    find "$BUILD_DIR" -name '*.gcda' -delete
fi

# Unit tests (they need the environment set above: no display, UTF-8 locale)

# The upstream tests that pass without services (PackageKit, Flatpak, a
# network connection); the other ones fail or time out on a pristine Discover
# too in a mageia:10 container.
EMPORIUM_TESTS='^(CancelPolicyTest|CategoriesTest|DuplicateKeyTest|EmporiumPrefixTest|FlatpakBetaOrderTest|FlatpakProgressTest|FlatpakRemotesDiffTest|FlatpakRepoAddressTest|FlatpakScopeTest|ForcedRefreshTest|ForeignCatalogsTest|InlineMessagesTest|InstalledDesktopCommentTest|InstalledMetainfoTest|OfflineResultsTest|PackageKitBusyTest|ProgressPolicyTest|ProvidedIdsTest|RefreshOutcomeTest|RemovalBlockersTest|RemovalConfirmationTest|SelectionParserTest|UpdatesRecheckTest|UrpmiAlignmentTest|UrpmiMediaTest|listbackends|listmodes)$'

step "Unit tests of Emporium"
TEST_LOG=$LOG_DIR/tests.log
if dbus-run-session -- ctest --test-dir "$BUILD_DIR" -R "$EMPORIUM_TESTS" --output-on-failure > "$TEST_LOG" 2>&1 \
        && ! grep -q 'No tests were found' "$TEST_LOG"; then
    grep -E 'tests passed' "$TEST_LOG"
else
    tail -n 40 "$TEST_LOG"
    fail "unit tests (see $TEST_LOG)"
fi

# QML_ERROR_PATTERN, KNOWN_WARNINGS and unknown_qml_errors: shared with
# tools/check-real.sh
# shellcheck source=tools/qml-log.sh
source "$ROOT/tools/qml-log.sh"
# Lot 22: the keyboard paths now open the question "Proceed / Cancel" and the
# error of a distribution (SoukWindow.qml) and the question of a source
# (SoukSourcesPage.qml). They are Kirigami.OverlaySheet, which Qt reports as a
# binding loop when it opens, as it does for the sheets tools/qml-log.sh
# already knows (measured on 647a1e6 too: the sheets are as in Discover). The
# two lines are here and not in that file, which is the host part of the VM
# tool and does not change in this lot: move them there with its next change.
KNOWN_WARNINGS+=(
    'qml/SoukWindow\.qml:[0-9]+:[0-9]+: QML OverlaySheet: Binding loop detected for property "(y|implicitHeight)"'
    'qml/SoukSourcesPage\.qml:[0-9]+:[0-9]+: QML OverlaySheet: Binding loop detected for property "(y|implicitHeight)"'
)

# check_log <log file> <what was run>
check_log() {
    if unknown_qml_errors "$1" > "$1.errors"; then
        cat "$1.errors"
        fail "QML errors while running $2 (full log: $1)"
    fi
    if sanitizer_reports "$1" > "$1.sanitizers"; then
        head -n 40 "$1.sanitizers"
        fail "a sanitizer reported an error while running $2 (full log: $1)"
    fi
}

# color_scheme <BreezeLight|BreezeDark>: make KDE applications started next use it
color_scheme() {
    local scheme
    scheme=/usr/share/color-schemes/$1.colors
    [ -f "$scheme" ] || fail "colour scheme $1 not found (Mageia: dnf install breeze)"
    cp "$scheme" "$XDG_CONFIG_HOME/kdeglobals"
    cp "$scheme" "$HOME/.qttest/config/kdeglobals"
    # No blinking cursor: the search field has one, and it was on some
    # screenshots and not on others from one run to the next
    printf '\n[KDE]\nCursorBlinkRate=0\n' | tee -a "$XDG_CONFIG_HOME/kdeglobals" >> "$HOME/.qttest/config/kdeglobals"
}

color_scheme BreezeLight

# The selection of the Explore page normally is the file shipped with
# Emporium, which names real applications. For the check it is a list of
# applications of the dummy backend, set through the vendor file of Emporium
# (emporium/featuredurlrc in the data directory).
# dummy.markup only exists in the run of the keyboard paths (DummyMarkup.h).
# techie1 is no application (a "System" resource of the dummy backend, as a
# package of the distribution that no catalogue describes): it must make no
# card (lot 16, point 4).
FEATURED_LIST=$RUN_HOME/selection.txt
printf 'dummy://dummy.%s\n' 1 2 3 4 5 6 7 8 markup > "$FEATURED_LIST"
echo 'dummy://techie1' >> "$FEATURED_LIST"
for data in "$XDG_DATA_HOME/emporium" "$HOME/.qttest/share/emporium"; do
    mkdir -p "$data"
    printf '[Software]\nFeaturedListingURL=file://%s\n' "$FEATURED_LIST" > "$data/featuredurlrc"
done

step "Headless start of every page (${RUN_SECONDS}s each)"
# The top-level pages, then the two pages people spend most time on:
# an application and a category (with sub-categories).
RUNS=(
    "browsing|--mode browsing"
    "installed|--mode installed"
    "update|--mode update"
    "sources|--mode sources"
    "about|--mode about"
    "plasma|--mode plasma"
    "shortcuts|--mode shortcuts"
    "search|--mode search"
    "application|--application dummy://dummy.1"
    "category|--category dummy with stuff"
)
for run in "${RUNS[@]}"; do
    name=${run%%|*}
    option=${run#*|}
    log=$LOG_DIR/run-$name.log
    rc=0
    # shellcheck disable=SC2086  # the option and its value are two words; the value may hold spaces
    timeout "$RUN_SECONDS" dbus-run-session -- bash -c "$SESSION_SHELL" "$log" \
        "$PREFIX/bin/emporium" --backends dummy-backend ${option%% *} "${option#* }" > "$log.session" 2>&1 || rc=$?
    # 124: still running when the time was up, which is what we expect
    [ "$rc" = 124 ] || { tail -n 20 "$log"; fail "emporium $option exited with code $rc (log: $log)"; }
    check_log "$log" "$option"
    echo "  $name: OK"
done
step "Keyboard paths (tools/tests/interactions.qml)"
log=$LOG_DIR/interactions.log
rc=0
# EMPORIUM_DUMMY_MARKUP (lot 16, point 2): one application of the dummy
# backend has a name, and so a summary, that holds a tag naming an image on
# a web server of this machine, which writes down what it is asked
# (tools/tests/markup-listener.py). The name starts with "A": first in the
# lists sorted by name. A label that reads the name as rich text asks for
# the image; after the run, nothing must have been asked. The list of
# changes of its update names another image of that server,
# emporium-changelog.png (lot 17, point 7).
MARKUP_DIR=$RUN_HOME/markup
mkdir -p "$MARKUP_DIR"
python3 "$ROOT/tools/tests/markup-listener.py" "$MARKUP_DIR/port" "$MARKUP_DIR/requests" &
MARKUP_PID=$!
for _ in $(seq 50); do
    [ -s "$MARKUP_DIR/port" ] && break
    sleep 0.1
done
[ -s "$MARKUP_DIR/port" ] || { kill "$MARKUP_PID" 2> /dev/null || true; fail "tools/tests/markup-listener.py did not start"; }
MARKUP_NAME="A name <img src=\"http://127.0.0.1:$(cat "$MARKUP_DIR/port")/emporium-markup.png\"> with a tag"
# EMPORIUM_DUMMY_PHASE_MS: the transactions of the dummy backend last long
# enough for the path of the Cancel button (DummyHold.h)
# EMPORIUM_DUMMY_LAUNCHES (lot 17): "Launch" is written down by the dummy
# backend, where the path of that button reads it (DummyLaunch.h)
EMPORIUM_DUMMY_MARKUP=$MARKUP_NAME EMPORIUM_DUMMY_PHASE_MS=2800 EMPORIUM_DUMMY_LAUNCHES=1 timeout "$PATHS_TIMEOUT" dbus-run-session -- bash -c "$SESSION_SHELL" "$log" \
    "$PREFIX/bin/emporium" --test "$ROOT/tools/tests/interactions.qml" > "$log.session" 2>&1 || rc=$?
kill "$MARKUP_PID" 2> /dev/null || true
wait "$MARKUP_PID" 2> /dev/null || true
cp "$MARKUP_DIR/requests" "$LOG_DIR/markup-requests.log"
# With --test the exit code is the number of QML warnings, known ones
# included, so judge the run on its log instead.
check_log "$log" "the keyboard paths"
grep -E 'interactions: (PASS|FAIL)' "$log" | sed 's/^qml: interactions: /  /'
grep -q -E 'interactions: [0-9]+ passed, 0 failed' "$log" || { tail -n 15 "$log"; fail "keyboard paths (exit code $rc, log: $log)"; }
if [ -s "$LOG_DIR/markup-requests.log" ]; then
    sort "$LOG_DIR/markup-requests.log" | uniq -c
    fail "an image named by a tag was asked from the network $(wc -l < "$LOG_DIR/markup-requests.log") times: emporium-markup.png is in the name of an application (lot 16, point 2), emporium-changelog.png in the changes of its update (lot 17, point 7)"
fi
echo "  no image named by a tag in the name of an application, or in the changes of its update, was asked from the network"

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
# The names go to a file, not through $(...): on a machine with a Plasma
# session the private bus starts xdg-desktop-portal and the kwallet portal,
# which outlive the timeout and keep the output open, and $(...) then waited
# forever (owner's machine, 2026-12-08). Not seen in the mageia:10 container.
names_file=$LOG_DIR/run-identity-names.log
# shellcheck disable=SC2016  # $0, $1 and $! are for the inner bash
timeout 30 dbus-run-session -- bash -c '
    "$0" --backends dummy-backend > "$1" 2>&1 &
    sleep 8
    dbus-send --session --print-reply --dest=org.freedesktop.DBus / org.freedesktop.DBus.ListNames
    kill $!' "$PREFIX/bin/emporium" "$log" < /dev/null > "$names_file" 2> "$LOG_DIR/run-identity-dbus.log" \
    || { tail -n 20 "$log"; fail "could not list the D-Bus names (log: $log)"; }
names=$(cat "$names_file")
grep -q '"io.github.vertours.emporium"' <<< "$names" || fail "the D-Bus name io.github.vertours.emporium is not taken"
! grep -q '"org.kde.discover"' <<< "$names" || fail "the D-Bus name of Discover, org.kde.discover, is taken"
for path in "$XDG_CONFIG_HOME/discoverrc" "$XDG_CACHE_HOME/discover" "$XDG_DATA_HOME/discover" \
        "$XDG_CONFIG_HOME/soukrc" "$XDG_CACHE_HOME/souk"; do
    [ ! -e "$path" ] || fail "$path was created: it belongs to Discover or to an older name"
done
# No usage statistics (KUserFeedback keeps its state in files named UserFeedback.<product>)
# '|| true': services left by the identity run may remove files while find
# walks the tree, and find then fails; under set -e that ended the check
# without a message (owner's machine, 2026-12-08)
feedback=$(find "$RUN_HOME" -name 'UserFeedback*' 2> /dev/null || true)
[ -z "$feedback" ] || fail "telemetry state was created: $feedback"
[ -e "$XDG_CONFIG_HOME/emporiumrc" ] || [ -e "$HOME/.qttest/config/emporiumrc" ] || [ -d "$XDG_CACHE_HOME/emporium" ] \
    || fail "neither emporiumrc nor the emporium cache was created: is the component name still emporium?"
echo "Identity OK: emporium, io.github.vertours.Emporium, D-Bus name io.github.vertours.emporium"

# --- 6. Screenshots ----------------------------------------------------------

if [ "$DO_SCREENSHOTS" = 1 ]; then
    step "Screenshots in docs/screenshots/"
    mkdir -p "$ROOT/docs/screenshots"
    # The same order from one run to the next: the test backend lists its
    # applications in the order of a QHash, which Qt shuffles at each start
    # unless this is set (QHash documentation, "Algorithmic complexity
    # attacks")
    export QT_HASH_SEED=0
    for scheme in BreezeLight BreezeDark; do
        suffix=light
        [ "$scheme" = BreezeDark ] && suffix=dark
        color_scheme "$scheme"
        log=$LOG_DIR/screenshots-$suffix.log
        rc=0
        timeout 180 dbus-run-session -- bash -c "$SESSION_SHELL" "$log" \
            "$PREFIX/bin/emporium" --test "$ROOT/tools/screenshots.qml" > "$log.session" 2>&1 || rc=$?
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
