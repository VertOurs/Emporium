#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# The acceptance test of Emporium that a machine can do, on the real
# backends: PackageKit (dnf5) and Flatpak with Flathub. It
#   1. sets up the bench: system bus, polkitd with a rule that logs every
#      request and answers yes to the test user, an unprivileged user,
#   2. for each scenario, prepares the starting state (package installed or
#      not, Flathub present or not, for the user or the whole computer), runs
#      a script of tools/tests/real/ as that user, and compares what the
#      script and the system say with what docs/TESTING.md expects ("Scripts
#      on the real backends"),
#   3. counts what polkit was asked where docs/TESTING.md expects a number,
#   4. with --vm or the names "vm-…", plays the scenarios of tools/tests/vm/
#      (written for tools/vm-acceptance.sh, in the owner's VM) as the host of
#      that script does, a password window replaced by a polkit rule that
#      waits for the answer of this script (see "The host of the VM
#      scenarios" below). Not in the run without arguments; the CI has a
#      job for them ("vm").
#
# It installs and removes packages, turns repositories on and off, and adds
# and removes Flatpak remotes: it only runs as root inside a throw-away
# container (mageia:10), and refuses anything else.
#
# Usage: tools/check-real.sh [--list] [--vm] [SCENARIO...]
#   no argument: every scenario of tools/tests/real/, in order; --vm: every
#   scenario of tools/tests/vm/, in order. Needs a build made by
#   tools/check.sh (or any build with an install prefix, see below).
#
# Environment:
#   EMPORIUM_BUILD_DIR   build directory (default: <repo>/build-check); the
#                        program is $EMPORIUM_BUILD_DIR/prefix/bin/emporium
#   EMPORIUM_REAL_USER   the unprivileged user (default: the owner of the
#                        build, or "tester" when root owns it)
# The file $EMPORIUM_BUILD_DIR/run-env, written by tools/check.sh, holds the
# VARIABLE=value lines an instrumented build needs (the options of the
# sanitizers): they are added to the environment of every run.

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BUILD_DIR=${EMPORIUM_BUILD_DIR:-$ROOT/build-check}
PREFIX=$BUILD_DIR/prefix
LOG_DIR=$BUILD_DIR/real-logs
RUN_HOME=$BUILD_DIR/real-home
REAL=$ROOT/tools/tests/real
FLATHUB=https://dl.flathub.org/repo/flathub.flatpakrepo
FLATHUB_BETA=https://dl.flathub.org/beta-repo/flathub-beta.flatpakrepo
KCOLORCHOOSER=org.kde.kcolorchooser

SCENARIOS=(
    pages
    selection-without-flathub
    installed-icon
    whats-new
    group-switch
    rpm-install
    rpm-remove
    rpm-remove-required
    rpm-install-cancel-pressed
    rpm-remove-cancel-pressed
    rpm-cancel-at-once
    rpm-cancel-password
    rpm-update
    flathub-for-me
    installed-source
    installed-firefox
    firefox-after-flathub
    french-comment
    source-button-logo
    preferred-source
    selection-with-flathub
    flatpak-cancel
    flatpak-install
    flatpak-update-listed
    flatpak-remove-data
    flatpak-add-repo
    flatpak-add-repo-simple
    source-menu-flathub-beta
    flathub-for-all
    flathub-from-terminal
    first-launch
    refresh-offline
    busy-at-start
    loading-explore
    loading-sources
    updates-during-refresh
    updates-at-start
    updates-busy
    updates-flatpak-alone
    urpmi-warning
    refresh-hangs
    updates-list-hangs
    group-slow
    group-catalog
    group-long-change
    group-refused
)
# The scenarios of tools/tests/vm/, in the order of tools/vm-acceptance.sh
VM_SCENARIOS=(
    vm-pages-light
    vm-pages-dark
    vm-updates-applet
    vm-password-install-remove
    vm-password-cancel
    vm-group-nonfree
    vm-maximized-remove
    vm-lot14-buttons
    vm-flathub-scope
    vm-lot14-add-beta
    vm-lot14-source-menu
    vm-polkit-keep
    # Not in the VM: the setting of polkit-keep after the start of every
    # scenario, then left behind, with the guest part of the tool alone
    vm-polkit-keep-left
    # Not in the VM: the same scenario, the authorisation made to look old
    vm-group-nonfree-late
)

if [ "${1:-}" = "--list" ]; then
    printf '%s\n' "${SCENARIOS[@]}" "${VM_SCENARIOS[@]}"
    exit 0
fi
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
    sed -n '4,/^$/{/^$/!p}' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 0
fi

# --- Only in a throw-away container -------------------------------------------

refuse() {
    printf 'tools/check-real.sh: %s\n' "$*" >&2
    echo "It installs and removes packages and changes the repositories: it only runs as root in a throw-away mageia:10 container (docs/TESTING.md)." >&2
    exit 2
}
# /.dockerenv: written by Docker in every container (GitHub Actions included);
# /run/.containerenv: the same for Podman.
[ -e /.dockerenv ] || [ -e /run/.containerenv ] || refuse "this is not a container"
[ "$(id -u)" = 0 ] || refuse "not run as root"
command -v dnf > /dev/null || refuse "no dnf here"
[ -x "$PREFIX/bin/emporium" ] || { echo "$PREFIX/bin/emporium not found: run tools/check.sh first" >&2; exit 2; }

WANTED=("$@")
if [ "${1:-}" = "--vm" ]; then
    WANTED=("${VM_SCENARIOS[@]}")
fi
[ "${#WANTED[@]}" -gt 0 ] || WANTED=("${SCENARIOS[@]}")
for name in "${WANTED[@]}"; do
    # No "printf | grep -q": grep stops at the name, and with pipefail the error of printf made
    # a known name unknown, 2 times in 1000 on a busy machine
    [[ " ${SCENARIOS[*]} ${VM_SCENARIOS[*]} " == *" $name "* ]] || { echo "Unknown scenario: $name (see --list)" >&2; exit 2; }
done

# shellcheck source=tools/qml-log.sh
source "$ROOT/tools/qml-log.sh"
# Seen with the real backends only, on top of the warnings of tools/qml-log.sh
REAL_KNOWN_WARNINGS=(
    # From Discover, a file Emporium does not change: CarouselInlineView.qml
    # sets the model of its list two turns of the event loop after it is
    # created ("HACK: Layout polish loop…"), and prints this when the page is
    # already gone by then. Seen now and then when the page of an application
    # with screenshots is replaced right after it opens (scenario
    # installed-firefox: once on the bench, once in the CI, lot 13).
    'qml/CarouselInlineView\.qml:[0-9]+: Error: Invalid write to global property "model"'
    # From Discover, a file Emporium does not change: FlatpakEolReason.qml,
    # the message of a Flatpak application that is no longer maintained,
    # binds its text to FlatpakResource::eolReason(), which asks the remote
    # the first time it is read and says "changed" when the answer comes.
    # Seen once, on a page that was replaced right after it opened (scenario
    # source-menu-flathub-beta, the page of GIMP, bench of 2026-12-17, while
    # another build used the processors); not in the two runs that followed.
    # Two lines: the message, then the place of the binding.
    'qml/FlatpakEolReason\.qml:[0-9]+:[0-9]+: QML FlatpakEolReason: Binding loop detected for property "text"'
    '^qrc:/qml/FlatpakEolReason\.qml:[0-9]+:[0-9]+$'
)

step() { printf '\n==> %s\n' "$*"; }

# --- 1. The bench -------------------------------------------------------------

step "Bench: packages, user, system bus, polkitd"

BENCH_USER=${EMPORIUM_REAL_USER:-$(stat -c %U "$PREFIX/bin/emporium")}
[ "$BENCH_USER" != root ] || BENCH_USER=tester
id "$BENCH_USER" > /dev/null 2>&1 || useradd --create-home "$BENCH_USER"

# What the scenarios need on top of the build dependencies. plasma-integration
# is the KDE platform theme: without it no icon of the theme is found
# (docs/internal/STATE.md, lot 12, point 6).
# createrepo_c and python3: the repositories served slowly (slow-repo.py).
# desktop-common-data: the menu of the applications of a Mageia desktop
# (/etc/xdg/menus/applications.menu); without it KDE knows no installed
# application and "Launch" starts nothing (vm-lot14-buttons: "Cannot launch
# KMines", until a scenario with Firefox had brought the package; lot 17).
# sudo: the guest part of the VM tool runs it (guest_bench_on).
BENCH_PACKAGES=(flatpak plasma-integration polkit dbus curl procps-ng locales-fr locales-en createrepo_c python3 desktop-common-data sudo)
rpm -q "${BENCH_PACKAGES[@]}" > /dev/null 2>&1 || dnf install -y "${BENCH_PACKAGES[@]}" > "$BUILD_DIR/real-dnf.log" 2>&1 \
    || { tail -n 20 "$BUILD_DIR/real-dnf.log"; echo "could not install the packages of the bench" >&2; exit 1; }
# The image ships the locales packages without their files
for wanted_locale in fr_FR en_US; do
    if ! locale -a 2> /dev/null | grep -q -i -E "^$wanted_locale\.utf-?8$"; then
        dnf reinstall -y locales locales-fr locales-en >> "$BUILD_DIR/real-dnf.log" 2>&1 || true
        break
    fi
done
locale -a | grep -q -i -E '^fr_FR\.utf-?8$' || { echo "no fr_FR.UTF-8 locale (dnf reinstall locales locales-fr)" >&2; exit 1; }

rm -rf "$LOG_DIR" "$RUN_HOME"
mkdir -p "$LOG_DIR" "$RUN_HOME"/{config,cache,data,runtime,home/.qttest/config}
chmod 700 "$RUN_HOME/runtime"
# The runs write their own logs
chown -R "$BENCH_USER": "$RUN_HOME" "$LOG_DIR"

# The system bus. Services it starts (packagekitd, the system helper of
# Flatpak) inherit its environment, a proxy included. packagekitd is left to
# D-Bus activation: started by hand it crashed (docs/internal/STATE.md).
system_bus_answers() {
    dbus-send --system --dest=org.freedesktop.DBus --type=method_call --print-reply \
        /org/freedesktop/DBus org.freedesktop.DBus.GetId > /dev/null 2>&1
}
if ! system_bus_answers; then
    mkdir -p /run/dbus
    # What a bus that is gone may have left (a container started again)
    rm -f /run/dbus/system_bus_socket /run/dbus/pid /run/dbus/messagebus.pid
    [ -s /etc/machine-id ] || dbus-uuidgen --ensure=/etc/machine-id
    dbus-daemon --system --fork
    system_bus_answers || { echo "the system bus did not start" >&2; exit 1; }
fi

# polkit: there is no logind session in a container, so polkit would ask a
# password nobody can type. This rule answers yes to the test user and logs
# every request, which is how the requests are counted.
POLKIT_LOG=$LOG_DIR/polkitd.log
cat > /etc/polkit-1/rules.d/00-emporium-bench.rules << EOF
// Written by tools/check-real.sh of Emporium, for a throw-away test container.
polkit.addRule(function(action, subject) {
    polkit.log("emporium-bench check action=" + action.id + " user=" + subject.user);
    if (subject.user == "$BENCH_USER") {
        return polkit.Result.YES;
    }
});
EOF
chmod 644 /etc/polkit-1/rules.d/00-emporium-bench.rules
# A polkitd started earlier writes somewhere else: this one takes its place
/usr/lib/polkit-1/polkitd --replace > "$POLKIT_LOG" 2>&1 &
POLKITD_PID=$!
for _ in $(seq 1 50); do
    grep -q 'Connected to the system bus' "$POLKIT_LOG" 2> /dev/null && break
    sleep 0.2
done
grep -q 'Connected to the system bus' "$POLKIT_LOG" || { cat "$POLKIT_LOG"; echo "polkitd did not start" >&2; exit 1; }

# polkit_hold ACTION SECONDS: from now on polkit waits that long before it
# answers the test user about ACTION, as it does while a password window is
# open. The rule decides nothing: the one above then says yes.
# polkit.spawn() gives a command 10 seconds at most (polkit 127,
# polkitbackendduktapeauthority.c).
POLKIT_HOLD_RULES=/etc/polkit-1/rules.d/00-emporium-bench-hold.rules
polkit_hold() {
    cat > "$POLKIT_HOLD_RULES" << EOF
// Written by tools/check-real.sh of Emporium, for a throw-away test container.
polkit.addRule(function(action, subject) {
    if (subject.user == "$BENCH_USER" && action.id == "$1") {
        polkit.log("emporium-bench hold action=" + action.id + " seconds=$2");
        polkit.spawn(["/usr/bin/sleep", "$2"]);
    }
});
EOF
    chmod 644 "$POLKIT_HOLD_RULES"
    # polkitd watches the directory and reads the rules again
    sleep 2
}
polkit_release() {
    rm -f "$POLKIT_HOLD_RULES"
    sleep 2
}

# polkit_refuse ACTION NUMBER...: from now on polkit says no to the test user
# about ACTION at the requests of those numbers (1: the first one after this
# call), as when the password window is closed or a wrong password is typed;
# the other requests go on to the rule of the bench, which says yes. Each
# request writes a line "emporium-bench request action=… number=N" (and
# "refused" at its end). polkitd runs the counter as its own user, in a
# directory every user can write. The file sorts before the rule of the bench.
POLKIT_REFUSE_RULES=/etc/polkit-1/rules.d/00-emporium-bench-refuse.rules
POLKIT_REFUSE_DIR=/run/emporium-bench-refuse
polkit_refuse() {
    local action=$1
    shift
    rm -rf "$POLKIT_REFUSE_DIR"
    mkdir -p "$POLKIT_REFUSE_DIR"
    chmod 0777 "$POLKIT_REFUSE_DIR"
    cat > "$POLKIT_REFUSE_RULES" << EOF
// Written by tools/check-real.sh of Emporium, for a throw-away test container.
polkit.addRule(function(action, subject) {
    if (subject.user == "$BENCH_USER" && action.id == "$action") {
        var number = polkit.spawn(["/bin/sh", "-c", "n=\$((\$(cat $POLKIT_REFUSE_DIR/count 2> /dev/null || echo 0) + 1)); echo \$n > $POLKIT_REFUSE_DIR/count; echo \$n"]).trim();
        var refused = " $* ".indexOf(" " + number + " ") >= 0;
        polkit.log("emporium-bench request action=" + action.id + " number=" + number + (refused ? " refused" : ""));
        if (refused) {
            return polkit.Result.NO;
        }
    }
});
EOF
    chmod 644 "$POLKIT_REFUSE_RULES"
    # polkitd watches the directory and reads the rules again
    sleep 2
}
polkit_refuse_off() {
    rm -f "$POLKIT_REFUSE_RULES"
    sleep 2
}
# The requests counted by polkit_refuse since the mark, and those it refused
polkit_requests() { tail -n +"$((POLKIT_MARK + 1))" "$POLKIT_LOG" | grep -c '^emporium-bench request action=' || true; }
polkit_refusals() { tail -n +"$((POLKIT_MARK + 1))" "$POLKIT_LOG" | grep -c '^emporium-bench request action=.* refused$' || true; }
# How many times polkit held its answer since the mark
polkit_holds() {
    tail -n +"$((POLKIT_MARK + 1))" "$POLKIT_LOG" | grep -c '^emporium-bench hold action=' || true
}

# For the scenario rpm-update: what dnf (hence PackageKit) sees of the
# repository of updates is narrowed to one package (dnf5 reads
# /etc/dnf/repos.override.d after the files of /etc/yum.repos.d).
DNF_OVERRIDE=/etc/dnf/repos.override.d/99-emporium-bench.repo
# The repositories served slowly (slow_repo_start): an extra repository that
# is on, for the scenarios about the refresh, and the four non-free
# repositories moved to the same server, for group-slow
SLOW_REPO_FILE=/etc/yum.repos.d/emporium-bench-slow.repo
SLOW_OVERRIDE=/etc/dnf/repos.override.d/98-emporium-bench-slow.repo
# The catalogue of applications that group-catalog adds
CATALOG_EXTRA=/var/cache/swcatalog/xml/emporium-bench.xml
# What whats-new chose in the catalogue (whats-new.qml reads it)
WHATS_NEW_CHOICE=/run/emporium-bench-whats-new.json
# The report of the last offline update, a file of packagekitd (lot 20)
OFFLINE_RESULTS=/var/lib/PackageKit/offline-update-competed
# The password windows of the scenarios of tools/tests/vm/ (vm_bench_setup)
WINDOW_RULES=/etc/polkit-1/rules.d/00-emporium-bench-window.rules
WINDOW_HELPER=/usr/local/libexec/emporium-bench-window

# The guest part of the VM tool (tools/vm-acceptance-guest.sh), run here for
# the scenario polkit-keep in the order of tools/vm-acceptance.sh: prepare,
# start, host-check, stop. The script, sudo, polkitd and /run are the real
# ones. The container has no systemd: two stand-ins in /usr/local/bin, first
# in the PATH of the guest, take the place of systemctl (a reload is the
# signal systemd sends to it; what polkitd is about to read is written down)
# and of systemd-run (nothing is started: run_vm_script starts Emporium).
GUEST_SUDOERS=/etc/sudoers.d/emporium-bench
GUEST_SYSTEMCTL=/usr/local/bin/systemctl
GUEST_SYSTEMD_RUN=/usr/local/bin/systemd-run
GUEST_RELOADS=/run/emporium-bench-reloads
# As KEEP_LINK and KEEP_DIR of tools/vm-acceptance-guest.sh
GUEST_KEEP_LINK=/run/polkit-1/polkitd.conf
GUEST_KEEP_DIR=/run/emporium-polkit-keep
guest_bench_on() {
    printf 'Defaults:%s secure_path="/usr/local/bin:/usr/bin:/usr/sbin"\n%s ALL=(root) NOPASSWD: ALL\n' "$BENCH_USER" "$BENCH_USER" > "$GUEST_SUDOERS"
    chmod 440 "$GUEST_SUDOERS"
    : > "$GUEST_RELOADS"
    cat > "$GUEST_SYSTEMCTL" << EOF
#!/bin/bash
# Written by tools/check-real.sh of Emporium, for a throw-away test container
case "\$*" in
    "reload polkit.service")
        seconds=\$(sed -n 's/^ExpirationSeconds=//p' "$GUEST_KEEP_LINK" 2> /dev/null)
        echo "\${seconds:-none}" >> "$GUEST_RELOADS"
        kill -HUP $POLKITD_PID
        ;;
    "show polkit.service --property=MainPID --value") if [ -d /proc/$POLKITD_PID ]; then echo $POLKITD_PID; else echo 0; fi ;;
esac
EOF
    printf '#!/bin/bash\n# Written by tools/check-real.sh of Emporium, for a throw-away test container\nexit 0\n' > "$GUEST_SYSTEMD_RUN"
    chmod 755 "$GUEST_SYSTEMCTL" "$GUEST_SYSTEMD_RUN"
}
guest_bench_off() {
    rm -f "$GUEST_SUDOERS" "$GUEST_SYSTEMCTL" "$GUEST_SYSTEMD_RUN" "$GUEST_RELOADS"
    # What a failure left
    if guest_keep_link; then rm -f "$GUEST_KEEP_LINK"; fi
    rm -rf "$GUEST_KEEP_DIR"
}
# guest COMMAND [ARGUMENT...]: as guest() of tools/vm-acceptance.sh; what it
# says is in $GUEST_OUT, and shown
GUEST_OUT=$LOG_DIR/vm-guest.txt
guest() {
    local rc=0
    as_user /bin/bash "$ROOT/tools/vm-acceptance-guest.sh" "$@" > "$GUEST_OUT" 2>&1 || rc=$?
    sed "s/^/    guest $1: /" "$GUEST_OUT"
    [ "$rc" = 0 ] || bad "the guest: $* (code $rc)"
}
guest_keep_link() { [ "$(readlink "$GUEST_KEEP_LINK")" = "$GUEST_KEEP_DIR/polkitd.conf" ]; }
# guest_expect_reloads "SECONDS|none ...": what polkitd read at each reload.
# 300 comes before "none": without the key polkitd keeps the last value it read
guest_expect_reloads() {
    local read
    read=$(tr '\n' ' ' < "$GUEST_RELOADS")
    read=${read% }
    if [ "$read" = "$1" ]; then good "polkitd read, one reload after the other: ${1:-nothing}"; else bad "polkitd read, one reload after the other: ${read:-nothing}, expected ${1:-nothing}"; fi
}

URPMI_CFG=/etc/urpmi/urpmi.cfg
URPMI_BACKUP=$RUN_HOME/urpmi.cfg.before
cleanup() {
    # A packagekitd that a scenario stopped by a signal
    pkill -CONT -x packagekitd 2> /dev/null || true
    kill "$POLKITD_PID" 2> /dev/null || true
    [ -z "${SLOW_PID:-}" ] || kill "$SLOW_PID" 2> /dev/null || true
    guest_bench_off
    rm -f /etc/polkit-1/rules.d/00-emporium-bench.rules "$POLKIT_HOLD_RULES" "$POLKIT_REFUSE_RULES" "$DNF_OVERRIDE" "$WINDOW_RULES" "$WINDOW_HELPER" "$SLOW_REPO_FILE" "$SLOW_OVERRIDE" "$CATALOG_EXTRA" "$WHATS_NEW_CHOICE" "$OFFLINE_RESULTS"
    if [ -e "$URPMI_BACKUP" ]; then
        cp "$URPMI_BACKUP" "$URPMI_CFG"
        rm -f "$URPMI_BACKUP"
    fi
}
trap cleanup EXIT

# The environment of tools/check.sh: no display, its own home, logs on stderr.
# The info lines of libdiscover are the decisions the scenarios read.
RUN_ENV=(
    "HOME=$RUN_HOME/home"
    "XDG_CONFIG_HOME=$RUN_HOME/config"
    "XDG_CACHE_HOME=$RUN_HOME/cache"
    "XDG_DATA_HOME=$RUN_HOME/data"
    "XDG_RUNTIME_DIR=$RUN_HOME/runtime"
    QT_QPA_PLATFORM=offscreen
    QT_QUICK_BACKEND=software
    QT_QPA_PLATFORMTHEME=kde
    QT_QUICK_CONTROLS_STYLE=org.kde.desktop
    QT_FORCE_STDERR_LOGGING=1
    "QT_LOGGING_RULES=qt.qpa.*=false;qml.debug=true;org.kde.plasma.libdiscover*.info=true"
)
if [ -s "$BUILD_DIR/run-env" ]; then
    # Written by tools/check.sh in its build directory: VARIABLE=value lines,
    # the options of the sanitizers. Anything else is left out.
    while IFS= read -r line; do
        if [[ $line =~ ^[A-Z_]+_OPTIONS=[A-Za-z0-9_=:./-]*$ ]] && [ "${#RUN_ENV[@]}" -lt 32 ]; then
            RUN_ENV+=("$line")
            echo "  from run-env: $line"
        fi
    done < "$BUILD_DIR/run-env"
fi

# as_user COMMAND...: run as the test user, in the environment of the runs
# and with the variables of the install prefix (prefix.sh)
as_user() {
    # shellcheck disable=SC2016  # $0 and $@ are for the inner bash
    runuser -u "$BENCH_USER" -- env "${RUN_ENV[@]}" "LC_ALL=${RUN_LOCALE:-en_US.UTF-8}" "LANG=${RUN_LOCALE:-en_US.UTF-8}" \
        "LANGUAGE=${RUN_LOCALE_LANGUAGE:-en_US}" \
        bash -c 'set +u; source "$0/prefix.sh"; exec "$@"' "$BUILD_DIR" "$@"
}

# --- Results --------------------------------------------------------------------

CURRENT=
FAILED=()
PASSED=()
SCENARIO_OK=1

good() { printf '  ok: %s\n' "$*"; }
bad() {
    printf '  MISMATCH: %s\n' "$*"
    SCENARIO_OK=0
}
# expect DESCRIPTION COMMAND...: the command must succeed
expect() {
    local what=$1
    shift
    if "$@" > /dev/null 2>&1; then good "$what"; else bad "$what"; fi
}
# expect_not DESCRIPTION COMMAND...: the command must fail
expect_not() {
    local what=$1
    shift
    if "$@" > /dev/null 2>&1; then bad "$what"; else good "$what"; fi
}
# expect_log DESCRIPTION FIXED-TEXT: the log of the last run has the text
expect_log() { expect "$1" grep -a -q -F -- "$2" "$LAST_LOG"; }
expect_no_log() { expect_not "$1" grep -a -q -F -- "$2" "$LAST_LOG"; }

# --- polkit ---------------------------------------------------------------------

POLKIT_MARK=0
polkit_mark() { POLKIT_MARK=$(wc -l < "$POLKIT_LOG"); }
# The actions polkit was asked about since the mark, one per line
polkit_actions() {
    tail -n +"$((POLKIT_MARK + 1))" "$POLKIT_LOG" | sed -n 's/^emporium-bench check action=\([A-Za-z0-9._-]*\) user=.*/\1/p'
}
# Those that ask for a password on a real session: the ones whose answer for
# an active session is not a plain "yes" in the policy files of the system
polkit_password_actions() {
    local action
    while IFS= read -r action; do
        if ! pkaction --verbose --action-id "$action" 2> /dev/null | grep -q -E '^ *implicit active: +yes$'; then
            echo "$action"
        fi
    done < <(polkit_actions)
}
# expect_polkit DESCRIPTION ACTION COUNT: polkit was asked COUNT times about ACTION
expect_polkit() {
    local count
    count=$(polkit_actions | grep -c -x -F -- "$2" || true)
    if [ "$count" = "$3" ]; then good "$1: $count"; else bad "$1: $count, expected $3 (asked: $(polkit_actions | sort | uniq -c | tr -s ' \n' ' '))"; fi
}
expect_no_password() {
    local asked
    asked=$(polkit_password_actions | sort | uniq -c | tr -s ' \n' ' ')
    if [ -z "$asked" ]; then good "polkit was asked nothing that needs a password"; else bad "polkit was asked for a password:$asked"; fi
}

# --- Running a script -----------------------------------------------------------

LAST_LOG=
# run_script NAME SCRIPT.qml BACKENDS [VARIABLE=value...]
# Runs the script and judges it: code 0, "RESULT: PASS" and no QML error.
run_script() {
    local name=$1 script=$2 backends=$3 rc=0
    shift 3
    LAST_LOG=$LOG_DIR/$name.log
    as_user env "$@" timeout "${SCRIPT_TIMEOUT:-600}" dbus-run-session -- bash -c "$SESSION_SHELL" "$LAST_LOG" \
        "$PREFIX/bin/emporium" --test "$REAL/$script" --backends "$backends" > "$LAST_LOG.session" 2>&1 || rc=$?
    judge_script "$script" "$rc"
}

judge_script() {
    local script=$1 rc=$2 known
    grep -a -E '^qml: [a-z-]+: (RESULT|MISMATCH)' "$LAST_LOG" | sed 's/^qml: /    /' || true
    if [ "$rc" = 0 ] && grep -a -q -E '^qml: [a-z-]+: RESULT: PASS' "$LAST_LOG"; then
        good "$script checked itself: PASS"
    else
        bad "$script: exit code $rc, $(grep -a -c ' MISMATCH: ' "$LAST_LOG" || true) mismatch(es) (log: $LAST_LOG)"
        tail -n 15 "$LAST_LOG" | sed 's/^/    | /'
    fi
    if sanitizer_reports "$LAST_LOG" > "$LAST_LOG.sanitizers"; then
        bad "a sanitizer reported an error while running $script:"
        head -n 30 "$LAST_LOG.sanitizers" | sed 's/^/    | /'
    fi
    known=$(printf '%s\n' "${KNOWN_WARNINGS[@]}" "${REAL_KNOWN_WARNINGS[@]}")
    if grep -a -E "$QML_ERROR_PATTERN" "$LAST_LOG" | grep -v -E -f <(echo "$known") > "$LAST_LOG.errors"; then
        bad "QML errors in the log of $script:"
        head -n 10 "$LAST_LOG.errors" | sed 's/^/    | /'
    else
        good "no QML error in the log"
    fi
}

# --- Starting states ------------------------------------------------------------

# PackageKit keeps what it knows of the packages: after dnf changed them
# behind its back, let D-Bus start a new daemon.
restart_packagekit() {
    pkill -x packagekitd 2> /dev/null || true
    for _ in $(seq 1 20); do
        pgrep -x packagekitd > /dev/null || return 0
        sleep 0.5
    done
}
rpm_installed() {
    local changed=0 package
    for package in "$@"; do
        if ! rpm -q "$package" > /dev/null 2>&1; then
            dnf install -y "$package" >> "$LOG_DIR/dnf.log" 2>&1 || { echo "dnf install $package failed (see $LOG_DIR/dnf.log)" >&2; exit 1; }
            changed=1
        fi
    done
    [ "$changed" = 0 ] || restart_packagekit
}
rpm_absent() {
    local changed=0 package
    for package in "$@"; do
        if rpm -q "$package" > /dev/null 2>&1; then
            dnf remove -y "$package" >> "$LOG_DIR/dnf.log" 2>&1 || { echo "dnf remove $package failed (see $LOG_DIR/dnf.log)" >&2; exit 1; }
            changed=1
        fi
    done
    [ "$changed" = 0 ] || restart_packagekit
}
user_flatpak() { as_user flatpak --user "$@"; }
flathub_for_user() { user_flatpak remotes --columns=name 2> /dev/null | grep -q -x flathub; }
flathub_beta_for_user() { user_flatpak remotes --columns=name 2> /dev/null | grep -q -x flathub-beta; }
flathub_for_system() { flatpak --system remotes --columns=name 2> /dev/null | grep -q -x flathub; }
# flathub_state none|user|system
flathub_state() {
    case $1 in
        none)
            if flathub_for_user; then user_flatpak remote-delete --force flathub; fi
            if flathub_for_system; then flatpak --system remote-delete --force flathub; fi
            ;;
        user)
            if flathub_for_system; then flatpak --system remote-delete --force flathub; fi
            flathub_for_user || user_flatpak remote-add flathub "$FLATHUB"
            ;;
        system)
            if flathub_for_user; then user_flatpak remote-delete --force flathub; fi
            flathub_for_system || flatpak --system remote-add flathub "$FLATHUB"
            ;;
    esac
}
kcolorchooser_flatpak_installed() { user_flatpak list --app --columns=application 2> /dev/null | grep -q -x "$KCOLORCHOOSER"; }
kcolorchooser_flatpak_absent() {
    if kcolorchooser_flatpak_installed; then user_flatpak uninstall -y --noninteractive "$KCOLORCHOOSER" >> "$LOG_DIR/flatpak.log" 2>&1; fi
}

# --- 2. The scenarios -----------------------------------------------------------
# Each one says which points of the owner's acceptance tests of 12 and 15 Dec.
# 2026 it stands for (docs/TESTING.md has the table).

# Points 7, 8 and 10: Explore, About, and the line of the log about urpmi
scenario_pages() {
    flathub_state none
    # The file a Mageia 10 installed from the ISO has: the media of the
    # installation disc, Nonfree among them (UrpmiMediaTest::testInstallerMedia)
    cp "$URPMI_CFG" "$URPMI_BACKUP"
    cat > "$URPMI_CFG" << 'EOF'
{
}
Core\ Release\ (Installer) cdrom://x86_64/media/core/release {
  key-ids: 80420f66
}
Nonfree\ Release\ (Installer) cdrom://x86_64/media/nonfree/release {
  key-ids: 80420f66
}
EOF
    RUN_LOCALE=fr_FR.UTF-8 RUN_LOCALE_LANGUAGE=fr run_script pages pages.qml packagekit-backend,flatpak-backend
    cp "$URPMI_BACKUP" "$URPMI_CFG"
    rm -f "$URPMI_BACKUP"
    # The version of Discover is written in one place (tools/upstream-base.sh)
    local base
    base=$("$ROOT/tools/upstream-base.sh")
    expect_log "About says \"Basé sur KDE Discover ${base#v}\"" "pages: About says: Basé sur KDE Discover ${base#v}"
    expect_log 'About names the authors of Discover in French' 'pages: About copyright: © 2026 VertOurs | © 2010-2025 les auteurs de KDE Discover'
    expect_log 'the log names the medium of the installation disc that urpmi never updates' \
        'urpmi alignment: urpmi uses no online Tainted or Nonfree medium (left out: 1 medium/media of the installation disc, which urpmi never updates: Nonfree Release (Installer))'
}

# Point 6, without Flathub
scenario_selection-without-flathub() {
    rpm_installed firefox
    # No catalog of Flathub on the disk either: PackageKit would read it (lot 13, point 3)
    flathub_state none
    run_script selection-without-flathub selection-cards.qml packagekit-backend
}

# Lot 13, point 8 (acceptance test of 15 Dec.): KColorChooser installed from
# Mageia showed the generic icon of a package. Without Flathub: with its
# catalog on the disk, the icon can come from there instead.
scenario_installed-icon() {
    rpm_installed kcolorchooser
    flathub_state none
    run_script installed-icon installed-icon.qml packagekit-backend
    # The metainfo file of the RPM names no icon; the installed desktop file does
    expect_log 'the icon is the one of the installed desktop file' \
        'InstalledDesktopIcon: the metadata of "kcolorchooser" has no icon - using "kcolorchooser" of "org.kde.kcolorchooser.desktop"'
}

# Lot 21, part A: "What's New" on the page of an application, for two
# applications of the catalogue of the day: one whose last release has a text,
# one without any. No name nor text is written here: the catalogue changes.
scenario_whats-new() {
    flathub_state none
    if ! python3 "$REAL/whats-new-choice.py" "$WHATS_NEW_CHOICE" /var/cache/swcatalog/xml/*.xml > "$LOG_DIR/whats-new-choice.txt" 2>&1; then
        bad "could not prepare the scenario: no two such applications in the catalogue: $(tail -n 1 "$LOG_DIR/whats-new-choice.txt")"
        return
    fi
    chmod 644 "$WHATS_NEW_CHOICE"
    echo "  chosen in the catalogue: $(cat "$LOG_DIR/whats-new-choice.txt")"
    run_script whats-new whats-new.qml packagekit-backend QML_XHR_ALLOW_FILE_READ=1
    rm -f "$WHATS_NEW_CHOICE"
}

# Point 3: the switch of the non-free repositories
scenario_group-switch() {
    local before after
    before=$(dnf5 repolist 2> /dev/null | sort)
    polkit_mark
    run_script group-switch group-switch.qml packagekit-backend
    after=$(dnf5 repolist 2> /dev/null | sort)
    if [ "$before" = "$after" ]; then good "dnf5 repolist is the same before and after"; else bad "dnf5 repolist changed: $(echo "$after" | tr '\n' ' ')"; fi
    # 4 repositories turned on, then off: one request each. On a real session
    # the answer is kept (auth_admin_keep): the owner typed 1 password.
    expect_polkit "requests to polkit to configure the repositories" org.freedesktop.packagekit.system-sources-configure 8
}

# Points 1 and 11: an RPM installed, then removed, with Cancel as Mageia 10 has it
scenario_rpm-install() {
    rpm_absent kmines
    polkit_mark
    run_script rpm-install cancel-late.qml packagekit-backend
    expect "rpm says kmines is installed" rpm -q kmines
    expect_polkit "requests to polkit to install" org.freedesktop.packagekit.package-install 1
}
scenario_rpm-remove() {
    rpm_installed kmines
    polkit_mark
    run_script rpm-remove cancel-late.qml packagekit-backend
    expect_not "rpm says kmines is not installed" rpm -q kmines
    expect_polkit "requests to polkit to remove" org.freedesktop.packagekit.package-remove 1
}

# Lot 16, point 3 (V1 audit, V1-CPP-12): an RPM that another installed
# package requires. PackageKit 1.3.5 (dnf5) asked the password, then failed
# with "Transaction failed: " and no reason. Yakuake requires Konsole.
scenario_rpm-remove-required() {
    rpm_installed konsole yakuake
    polkit_mark
    run_script rpm-remove-required remove-required.qml packagekit-backend
    expect "rpm says konsole is still installed" rpm -q konsole
    expect "rpm says yakuake is still installed" rpm -q yakuake
    expect_polkit "requests to polkit to remove (no password)" org.freedesktop.packagekit.package-remove 0
    # konsole-doc is installed with konsole and requires it: named after
    # Yakuake, which is "yakuake", its package name, when the backend does
    # not know the application yet (seen in a full run, the click 2.8 s
    # after the start)
    expect 'the backend logged its decision' grep -a -q -i -E 'is required by 2 installed package\(s\): QList\("yakuake", "konsole-doc"\) - not removed, no password asked' "$LAST_LOG"
    expect_no_log 'PackageKit was not asked to remove anything' 'Transaction failed'
    # Not left behind: the scenarios after this one count the installed applications
    rpm_absent yakuake konsole
}

# Point 1, the owner's case of 12 Dec.: Cancel pressed while rpm works
scenario_rpm-install-cancel-pressed() {
    rpm_absent kmines
    run_script rpm-install-cancel-pressed cancel-late-trusting.qml packagekit-backend EMPORIUM_TRUST_ALLOW_CANCEL=1
    expect "rpm says kmines is installed" rpm -q kmines
    expect_log 'the backend logged its decision' 'it was done anyway: not reported as cancelled'
}
scenario_rpm-remove-cancel-pressed() {
    rpm_installed kmines
    run_script rpm-remove-cancel-pressed cancel-late-trusting.qml packagekit-backend EMPORIUM_TRUST_ALLOW_CANCEL=1
    expect_not "rpm says kmines is not installed" rpm -q kmines
    expect_log 'the backend logged its decision' 'it was done anyway: not reported as cancelled'
}

# Point 1: before the package manager works, Cancel cancels
scenario_rpm-cancel-at-once() {
    rpm_absent kmines
    run_script rpm-cancel-at-once cancel-early.qml packagekit-backend
    expect_not "rpm says kmines is not installed" rpm -q kmines
}

# Lot 13, point 1 (acceptance test of 15 Dec.): Cancel pressed while the
# password window was open left the window open, then packagekitd aborted.
# Here polkit holds its answer for 8 seconds: Cancel must be off meanwhile.
scenario_rpm-cancel-password() {
    local holds
    rpm_absent kmines
    polkit_hold org.freedesktop.packagekit.package-install 8
    polkit_mark
    run_script rpm-cancel-password cancel-password.qml packagekit-backend
    holds=$(polkit_holds)
    polkit_release
    if [ "$holds" = 1 ]; then good "polkit held its answer once"; else bad "polkit held its answer $holds time(s), expected 1"; fi
    expect "rpm says kmines is installed" rpm -q kmines
}

# Lot 13, point 2 (acceptance test of 15 Dec.): during an update of RPMs the
# line of the tasks said "0 %" from the start to the end. One update is left
# pending, always the same: rootcerts (the image has the version of the
# release; without one, the package is put back to it).
scenario_rpm-update() {
    local pending=0
    # Without Flathub, as the other scenarios of PackageKit alone: with a
    # catalog of Flathub left on the disk and PackageKit alone, the Updates
    # page sometimes says "Up to date" although the update is known
    # (docs/internal/STATE.md, lot 13, point 2, "Found, not fixed")
    flathub_state none
    mkdir -p "$(dirname "$DNF_OVERRIDE")"
    printf '[updates-x86_64]\nincludepkgs=rootcerts\n' > "$DNF_OVERRIDE"
    # dnf5 check-upgrade: code 100 when an update is pending
    dnf5 check-upgrade rootcerts > /dev/null 2>&1 || pending=$?
    if [ "$pending" != 100 ]; then
        dnf5 downgrade -y rootcerts >> "$LOG_DIR/dnf.log" 2>&1 || true
        pending=0
        dnf5 check-upgrade rootcerts > /dev/null 2>&1 || pending=$?
    fi
    restart_packagekit
    if [ "$pending" != 100 ]; then
        bad "could not prepare the scenario: no update of rootcerts is pending (see $LOG_DIR/dnf.log)"
    else
        run_script rpm-update update-rpm.qml packagekit-backend
        expect "dnf5 says no update of rootcerts is pending" dnf5 check-upgrade rootcerts
    fi
    rm -f "$DNF_OVERRIDE"
    restart_packagekit
}

# Points 4 and 12: Flathub is one switch; "for me only" asks no password
scenario_flathub-for-me() {
    flathub_state none
    polkit_mark
    run_script flathub-for-me flathub-switch.qml flatpak-backend
    expect '"flatpak remotes --user" lists flathub' flathub_for_user
    expect_not '"flatpak remotes --system" does not' flathub_for_system
    expect_no_password
}

# Point 5: kcolorchooser installed as an RPM, Flathub added
scenario_installed-source() {
    rpm_installed kcolorchooser
    kcolorchooser_flatpak_absent
    flathub_state user
    run_script installed-source installed-source.qml packagekit-backend,flatpak-backend
}

# Lot 13, point 3 (acceptance test of 15 Dec.): Firefox, whose RPM has no
# AppStream metadata, had two pages
scenario_installed-firefox() {
    rpm_installed firefox
    flathub_state user
    # The catalog of Flathub must be on the disk when the program starts: PackageKit reads it
    # once, at the start (docs/internal/STATE.md, lot 13, point 3, "Limits")
    user_flatpak update --appstream flathub >> "$LOG_DIR/flatpak.log" 2>&1 || bad "could not download the catalog of Flathub (see $LOG_DIR/flatpak.log)"
    run_script installed-firefox installed-firefox.qml packagekit-backend,flatpak-backend
}

# Lot 14, point 6: the same when Flathub is added while Emporium runs (the
# limit lot 13 left: one entry only after a restart)
scenario_firefox-after-flathub() {
    rpm_installed firefox
    flathub_state none
    SCRIPT_TIMEOUT=900 run_script firefox-after-flathub firefox-after-flathub.qml packagekit-backend,flatpak-backend
    expect '"flatpak remotes --user" lists flathub' flathub_for_user
}

# Lot 14, point 11: Firefox has no French description; the page shows the
# translated comment of the desktop file its RPM installs, above it
scenario_french-comment() {
    local comment
    rpm_installed firefox
    flathub_state user
    user_flatpak update --appstream flathub >> "$LOG_DIR/flatpak.log" 2>&1 || bad "could not download the catalog of Flathub (see $LOG_DIR/flatpak.log)"
    # What the desktop file of the package says in French
    comment=$(sed -n 's/^Comment\[fr\]=//p' /usr/share/applications/firefox.desktop | head -n 1)
    if [ -z "$comment" ]; then
        bad "could not prepare the scenario: /usr/share/applications/firefox.desktop has no Comment[fr]"
        return
    fi
    RUN_LOCALE=fr_FR.UTF-8 RUN_LOCALE_LANGUAGE=fr run_script french-comment french-comment.qml packagekit-backend,flatpak-backend
    expect_log "the line is the Comment[fr] of the desktop file: $comment" "french-comment: the line says: $comment"
}

# Lot 14, point 2 (log of the acceptance test of 16 Dec.): the logo of
# Flathub on the button of the source was looked for as a file of the
# current directory
scenario_source-button-logo() {
    # KMines: in the catalog of Mageia and in the one of Flathub, so its page has two sources
    rpm_absent kmines
    # Flathub added again, by the flatpak command: it copies the address of the logo ("Icon=" of
    # the .flatpakrepo file) into the remote. A remote added by Emporium has no logo
    # (populateRemote() of FlatpakBackend.cpp only sets its title, address and key), and an
    # earlier scenario may have left such a one.
    flathub_state none
    flathub_state user
    user_flatpak update --appstream flathub >> "$LOG_DIR/flatpak.log" 2>&1 || bad "could not download the catalog of Flathub (see $LOG_DIR/flatpak.log)"
    run_script source-button-logo source-button-logo.qml packagekit-backend,flatpak-backend
    expect_no_log 'no "qt.svg: Cannot open file" in the log' 'qt.svg: Cannot open file'
}

# Lot 14, point 3 (acceptance test of 16 Dec.): three applications that
# Mageia and Flathub both have were listed from Mageia, or twice
scenario_preferred-source() {
    rpm_absent 0ad aisleriot solarus
    flathub_state user
    user_flatpak update --appstream flathub >> "$LOG_DIR/flatpak.log" 2>&1 || bad "could not download the catalog of Flathub (see $LOG_DIR/flatpak.log)"
    # In French: the word "jeu" is in the summaries Mageia translated
    RUN_LOCALE=fr_FR.UTF-8 RUN_LOCALE_LANGUAGE=fr run_script preferred-source preferred-source.qml packagekit-backend,flatpak-backend
    expect_log 'a list of several hundred applications of Mageia asks Flathub about 256 of them, not more' 'the preferred source was asked about 256 rows of this list'
}

# Point 6, with Flathub
scenario_selection-with-flathub() {
    rpm_installed firefox
    flathub_state user
    user_flatpak update --appstream flathub >> "$LOG_DIR/flatpak.log" 2>&1 || bad "could not download the catalog of Flathub (see $LOG_DIR/flatpak.log)"
    run_script selection-with-flathub selection-cards.qml packagekit-backend,flatpak-backend
}

# Point 2: the installation of a Flatpak cancelled during the download
scenario_flatpak-cancel() {
    flathub_state user
    kcolorchooser_flatpak_absent
    run_script flatpak-cancel cancel-flatpak.qml flatpak-backend
    expect_not '"flatpak list --user --app" does not list KColorChooser' kcolorchooser_flatpak_installed
    expect_no_log 'no "TypeError" in the log' 'TypeError'
    expect_no_log "no \"Cannot read property 'isInstalled' of undefined\"" "Cannot read property 'isInstalled'"
}

# Point 12: a Flatpak installed for the user, without a password
scenario_flatpak-install() {
    flathub_state user
    kcolorchooser_flatpak_absent
    polkit_mark
    SCRIPT_TIMEOUT=1200 run_script flatpak-install install-flatpak.qml flatpak-backend
    expect '"flatpak list --user --app" lists KColorChooser' kcolorchooser_flatpak_installed
    expect_not '"flatpak list --system --app" does not' bash -c "flatpak --system list --app --columns=application | grep -q -x $KCOLORCHOOSER"
    expect_no_password
}

# Lot 14, point 7: an update of a Flatpak application is listed on the
# Updates page, with its badge. KColorChooser is put back to the commit
# before the last one of Flathub; nothing is updated by the scenario.
scenario_flatpak-update-listed() {
    local commit
    flathub_state user
    if ! kcolorchooser_flatpak_installed; then
        user_flatpak install -y --noninteractive flathub "$KCOLORCHOOSER" >> "$LOG_DIR/flatpak.log" 2>&1 \
            || { bad "could not install KColorChooser to prepare the scenario (see $LOG_DIR/flatpak.log)"; return; }
    fi
    # "flatpak remote-info --log" lists the commits, the last one first
    commit=$(user_flatpak remote-info --log flathub "$KCOLORCHOOSER" 2>> "$LOG_DIR/flatpak.log" | sed -n 's/^ *Commit: *\([0-9a-f]\{64\}\)$/\1/p' | sed -n 2p)
    if [ -z "$commit" ]; then
        bad "could not prepare the scenario: Flathub lists no older commit of KColorChooser (see $LOG_DIR/flatpak.log)"
        return
    fi
    user_flatpak update -y --noninteractive --commit="$commit" "$KCOLORCHOOSER" >> "$LOG_DIR/flatpak.log" 2>&1 \
        || { bad "could not put KColorChooser back to the commit $commit (see $LOG_DIR/flatpak.log)"; return; }
    echo "  KColorChooser put back to the commit ${commit:0:12} of Flathub"
    run_script flatpak-update-listed update-flatpak-listed.qml packagekit-backend,flatpak-backend
    expect '"flatpak list --user --app" still lists KColorChooser' kcolorchooser_flatpak_installed
}

# Point 9: what the page says once a Flatpak that left data is removed
scenario_flatpak-remove-data() {
    local data=$RUN_HOME/home/.var/app/$KCOLORCHOOSER
    flathub_state user
    if ! kcolorchooser_flatpak_installed; then
        user_flatpak install -y --noninteractive flathub "$KCOLORCHOOSER" >> "$LOG_DIR/flatpak.log" 2>&1 \
            || { bad "could not install KColorChooser to prepare the scenario (see $LOG_DIR/flatpak.log)"; return; }
    fi
    # What the application leaves once it was started (it cannot be started
    # here: no display)
    as_user mkdir -p "$data/config"
    as_user touch "$data/config/kcolorchooserrc"
    RUN_LOCALE=fr_FR.UTF-8 RUN_LOCALE_LANGUAGE=fr run_script flatpak-remove-data remove-flatpak-data.qml flatpak-backend
    expect_log 'the message is the French sentence of the acceptance test' \
        "remove-data: the message says: KColorChooser n'est plus installé, mais ses réglages et ses données sont encore sur cet ordinateur."
    expect_log 'its button says "Supprimer"' 'remove-data: its button says: Supprimer'
    expect_not "the directory of the settings is gone" test -e "$data"
    expect_not '"flatpak list --user --app" no longer lists KColorChooser' kcolorchooser_flatpak_installed
}

# Point 13: another Flatpak repository, from an address or a file
scenario_flatpak-add-repo() {
    flathub_state user
    if user_flatpak remotes --columns=name | grep -q -x flathub-beta; then user_flatpak remote-delete --force flathub-beta; fi
    as_user curl --silent --show-error --fail --location --max-time 60 -o /tmp/flathub-beta.flatpakrepo "$FLATHUB_BETA" \
        || { bad "could not download $FLATHUB_BETA"; return; }
    polkit_mark
    run_script flatpak-add-repo add-flatpak-repo.qml flatpak-backend
    expect_no_password
    rm -f /tmp/flathub-beta.flatpakrepo
}

# Lot 14, point 1 (acceptance test of 16 Dec.): the same from "Add Source…"
# of the simple Sources page, whose list only showed the new repository
# after a restart
scenario_flatpak-add-repo-simple() {
    flathub_state user
    if user_flatpak remotes --columns=name | grep -q -x flathub-beta; then user_flatpak remote-delete --force flathub-beta; fi
    as_user curl --silent --show-error --fail --location --max-time 60 -o /tmp/flathub-beta.flatpakrepo "$FLATHUB_BETA" \
        || { bad "could not download $FLATHUB_BETA"; return; }
    polkit_mark
    run_script flatpak-add-repo-simple add-repo-simple-page.qml packagekit-backend,flatpak-backend
    expect_no_password
    expect_not 'at the end "flatpak remotes --user" does not list flathub-beta' flathub_beta_for_user
    rm -f /tmp/flathub-beta.flatpakrepo
}

# Lot 14 fixes, point 1 (acceptance test of 17 Dec.): "Flathub Beta a disparu
# de la fiche alors qu'il était présent avant". The state of the owner's VM:
# Flathub added for the user from the Sources page ("For me only"), Flathub
# Beta added from "Add Source…" of the same page, then Emporium started
# again. The menu of the sources of a page must have one entry per source
# that has the application. What each remote has is asked on the day
# ("flatpak remote-ls"), and written to the log of the scenario.
scenario_source-menu-flathub-beta() {
    local had_user=0 had_system=0 had_beta=0 where id name remote title lists wanted count
    local -A titles=() names=([org.mozilla.firefox]=Firefox [org.gimp.GIMP]=GIMP [org.kde.kmines]=KMines)
    local -A packages=([org.mozilla.firefox]=firefox [org.gimp.GIMP]=gimp [org.kde.kmines]=kmines)
    # The remotes as they are found: they are put back at the end
    if flathub_for_user; then had_user=1; fi
    if flathub_for_system; then had_system=1; fi
    if flathub_beta_for_user; then had_beta=1; fi
    rpm_installed firefox
    rpm_absent gimp
    flathub_state none
    if flathub_beta_for_user; then user_flatpak remote-delete --force flathub-beta; fi
    if flatpak --system remotes --columns=name 2> /dev/null | grep -q -x flathub-beta; then flatpak --system remote-delete --force flathub-beta; fi

    # The gestures of the owner, in a first run of the program
    polkit_mark
    SCRIPT_TIMEOUT=900 run_script source-menu-flathub-beta-add add-flathub-beta-simple.qml packagekit-backend,flatpak-backend
    expect_no_password
    expect '"flatpak remotes --user" lists flathub' flathub_for_user
    expect_not '"flatpak remotes --system" does not' flathub_for_system
    # Where "Add Source…" of the simple page put Flathub Beta
    where=
    if flathub_beta_for_user; then where="user"; fi
    if flatpak --system remotes --columns=name 2> /dev/null | grep -q -x flathub-beta; then where="$where system"; fi
    if [ "$where" = user ]; then
        good "the simple page put flathub-beta in the installation of the user, not of the system"
    else
        bad "the simple page put flathub-beta in: ${where:-no installation}, expected the one of the user"
    fi
    user_flatpak remotes --show-details 2>&1 | sed 's/^/    flatpak remotes --user --show-details: /'

    # What each remote has today, and the title its entries carry
    for remote in flathub flathub-beta; do
        if ! user_flatpak remote-ls "$remote" --app --columns=application > "$LOG_DIR/remote-ls-$remote.txt" 2>> "$LOG_DIR/flatpak.log"; then
            bad "could not list the applications of $remote (flatpak remote-ls, see $LOG_DIR/flatpak.log)"
            : > "$LOG_DIR/remote-ls-$remote.txt"
        fi
        titles[$remote]=$(user_flatpak remotes --columns=name,title 2> /dev/null | sed -n "s/^$remote\t//p" | head -n 1)
        echo "  flatpak remote-ls $remote --app: $(wc -l < "$LOG_DIR/remote-ls-$remote.txt") applications; title of the remote: ${titles[$remote]:-none}"
    done

    # The program started again
    SCRIPT_TIMEOUT=900 run_script source-menu-flathub-beta source-menu.qml packagekit-backend,flatpak-backend
    for id in org.mozilla.firefox org.gimp.GIMP org.kde.kmines; do
        name=${names[$id]}
        count=0
        lists=
        # Mageia: its repositories have the package of the application, with
        # AppStream metadata (KMines) or without (Firefox and GIMP, which the
        # program knows by the name of their package, PackageAliases.h)
        if [ -n "$(dnf5 repoquery --quiet "${packages[$id]}" 2>> "$LOG_DIR/dnf.log" | head -n 1)" ]; then
            count=$((count + 1))
            lists="Mageia"
            expect_log "the menu of $name has an entry of Mageia" "source-menu: $id: entry: Mageia ["
        fi
        for remote in flathub flathub-beta; do
            title=${titles[$remote]:-$remote}
            if grep -q -x -F -- "$id" "$LOG_DIR/remote-ls-$remote.txt"; then
                count=$((count + 1))
                lists="$lists $remote"
                expect_log "the menu of $name has an entry of $title" "source-menu: $id: entry: $title (user) ["
            else
                expect_no_log "the menu of $name has no entry of $title, which does not have it" "source-menu: $id: entry: $title (user) ["
            fi
        done
        echo "  today $id is in:${lists:+ $lists}"
        wanted="source-menu: $id: $count entries"
        expect_log "the menu of $name has one entry per source that has it: $count" "$wanted"
    done
    # Lot 15 (owner's decision of 2026-12-18): Flathub Beta was added after
    # Flathub; the page of an application both have, not installed, opens on
    # Flathub, and the beta stays in the menu (the entries above)
    if grep -q -x -F -- org.gimp.GIMP "$LOG_DIR/remote-ls-flathub.txt" && grep -q -x -F -- org.gimp.GIMP "$LOG_DIR/remote-ls-flathub-beta.txt"; then
        expect_log "the page of GIMP, which Flathub and Flathub Beta have, opens on ${titles[flathub]:-flathub}" \
            "source-menu: org.gimp.GIMP: page of \"GNU Image Manipulation Program\", shown from \"${titles[flathub]:-flathub} (user)\", installed: false"
    else
        bad "GIMP is no longer in both Flathub and Flathub Beta: the scenario says nothing of which one its page opens on"
    fi
    # Why the scenario exists: without one of the two, it says nothing of Flathub Beta
    expect 'Flathub Beta has Firefox or GIMP today' \
        grep -q -x -e org.mozilla.firefox -e org.gimp.GIMP "$LOG_DIR/remote-ls-flathub-beta.txt"

    # The remotes as they were found
    if [ "$had_beta" = 0 ] && flathub_beta_for_user; then user_flatpak remote-delete --force flathub-beta; fi
    if [ "$had_beta" = 1 ] && ! flathub_beta_for_user; then user_flatpak remote-add flathub-beta "$FLATHUB_BETA"; fi
    if flatpak --system remotes --columns=name 2> /dev/null | grep -q -x flathub-beta; then flatpak --system remote-delete --force flathub-beta; fi
    if [ "$had_user" = 0 ] && flathub_for_user; then user_flatpak remote-delete --force flathub; fi
    if [ "$had_system" = 1 ] && ! flathub_for_system; then flatpak --system remote-add flathub "$FLATHUB"; fi
    if [ "$had_user" = 1 ] && ! flathub_for_user; then user_flatpak remote-add flathub "$FLATHUB"; fi
}

# Point 12, to compare: "for the whole computer" asks for the password
scenario_flathub-for-all() {
    local rc=0 seen=0
    flathub_state none
    polkit_mark
    LAST_LOG=$LOG_DIR/flathub-for-all.log
    as_user touch "$LAST_LOG"
    as_user timeout 600 dbus-run-session -- bash -c "$SESSION_SHELL" "$LAST_LOG" \
        "$PREFIX/bin/emporium" --test "$REAL/flathub-switch-system.qml" --backends flatpak-backend > "$LAST_LOG.session" 2>&1 &
    local pid=$!
    # After its first click the script leaves Flathub on for 20 seconds
    while kill -0 "$pid" 2> /dev/null; do
        if [ "$seen" = 0 ] && grep -a -q 'flathub-switch-system: .* switch ON, idle' "$LAST_LOG"; then
            seen=1
            expect '"flatpak remotes --system" lists flathub while the switch is on' flathub_for_system
            expect_not '"flatpak remotes --user" does not' flathub_for_user
        fi
        sleep 1
    done
    wait "$pid" || rc=$?
    judge_script flathub-switch-system.qml "$rc"
    [ "$seen" = 1 ] || bad "the switch was never seen on"
    expect_not 'at the end "flatpak remotes --system" no longer lists flathub' flathub_for_system
    if [ -n "$(polkit_password_actions)" ]; then
        good "polkit was asked for an authorisation that is a password on a real session: $(polkit_password_actions | sort | uniq -c | tr -s ' \n' ' ')"
    else
        bad "polkit was asked for no password, although the remote went to the whole computer"
    fi
}

# Point 4: Flathub removed and added from a terminal while Emporium runs
scenario_flathub-from-terminal() {
    local rc=0 typed=0 command
    flathub_state system
    LAST_LOG=$LOG_DIR/flathub-from-terminal.log
    as_user touch "$LAST_LOG"
    as_user timeout 600 dbus-run-session -- bash -c "$SESSION_SHELL" "$LAST_LOG" \
        "$PREFIX/bin/emporium" --test "$REAL/flatpak-remotes-watch.qml" --backends flatpak-backend > "$LAST_LOG.session" 2>&1 &
    local pid=$!
    while kill -0 "$pid" 2> /dev/null; do
        # The log is written by the program under test. Only the four commands
        # the script may ask for are run, and each line once.
        mapfile -t asked < <(grep -a 'remotes-watch: NOW: ' "$LAST_LOG" | sed 's/.*remotes-watch: NOW: //' | head -n 8)
        while [ "$typed" -lt "${#asked[@]}" ]; do
            command=${asked[$typed]}
            typed=$((typed + 1))
            case $command in
                "flatpak remote-delete --force flathub") flatpak --system remote-delete --force flathub ;;
                "flatpak remote-add flathub $FLATHUB") flatpak --system remote-add flathub "$FLATHUB" ;;
                "flatpak remote-modify --disable flathub") flatpak --system remote-modify --disable flathub ;;
                "flatpak remote-modify --enable flathub") flatpak --system remote-modify --enable flathub ;;
                *) bad "the script asked for a command that is not one of its four: $command" ;;
            esac
            echo "    typed: $command"
        done
        sleep 1
    done
    wait "$pid" || rc=$?
    judge_script flatpak-remotes-watch.qml "$rc"
    [ "$typed" = 4 ] || bad "$typed of the 4 commands were asked for"
    flathub_state none
}

# --- A repository served slowly (first-launch refresh lot) ---------------------
# On PackageKit 1.3.5 (dnf5) a refresh of the lists runs in the main loop of
# packagekitd, which answers no D-Bus call until it is over; a call that
# waits more than 25 s fails with "Did not receive a reply". On the network of
# the day a refresh may last less than that and show nothing: slow-repo.py
# makes repomd.xml of its repositories last as long as a scenario asks.

SLOW_PORT=18765
SLOW_ROOT=/run/emporium-bench-slow
SLOW_CONTROL=$SLOW_ROOT/control
SLOW_PID=
SLOW_NONFREE=(mageia-x86_64-nonfree updates-x86_64-nonfree mageia-x86_64-tainted updates-x86_64-tainted)

slow_repo_start() {
    local id
    [ -z "$SLOW_PID" ] || return 0
    rm -rf "$SLOW_ROOT"
    mkdir -p "$SLOW_ROOT"
    # Empty repositories: the time is in repomd.xml, not in the packages
    for id in emporium-bench-slow "${SLOW_NONFREE[@]}"; do
        mkdir -p "$SLOW_ROOT/$id"
        createrepo_c --quiet "$SLOW_ROOT/$id" || { echo "createrepo_c failed" >&2; exit 1; }
    done
    echo fast > "$SLOW_CONTROL"
    python3 "$REAL/slow-repo.py" "$SLOW_ROOT" "$SLOW_PORT" "$SLOW_CONTROL" >> "$LOG_DIR/slow-repo.log" 2>&1 &
    SLOW_PID=$!
    for _ in $(seq 1 50); do
        curl --silent --fail --noproxy '*' -o /dev/null "http://127.0.0.1:$SLOW_PORT/emporium-bench-slow/repodata/repomd.xml" && return 0
        sleep 0.2
    done
    echo "slow-repo.py did not answer (see $LOG_DIR/slow-repo.log)" >&2
    exit 1
}
# slow_repo_mode fast | slow SECONDS | fail
slow_repo_mode() {
    echo "$*" > "$SLOW_CONTROL"
    echo "  the slow repository: $*"
}
# The cache of dnf for the repositories of the server, made at full speed: a
# packagekitd that starts loads every repository that is on, in its main
# loop, and an empty cache would make its own start slow
slow_repo_cache() {
    local attempt
    slow_repo_mode fast
    restart_packagekit
    # Up to three times, as the refresh before the scenarios: on a busy runner
    # of the CI, D-Bus once gave up starting packagekitd ("Error calling
    # StartServiceByName for org.freedesktop.PackageKit: Timeout was
    # reached", job "coverage", 19 Dec.)
    for attempt in 1 2 3; do
        if env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY pkgcli refresh >> "$LOG_DIR/pkgcli-refresh.log" 2>&1; then
            return 0
        fi
        echo "  pkgcli refresh at full speed failed (attempt $attempt of 3): $(tail -n 1 "$LOG_DIR/pkgcli-refresh.log")"
        sleep 10
    done
    bad "pkgcli refresh with the slow repository at full speed failed 3 times (see $LOG_DIR/pkgcli-refresh.log)"
}
# The extra repository, on; its cache made
slow_repo_on() {
    slow_repo_start
    cat > "$SLOW_REPO_FILE" << EOF
# Written by tools/check-real.sh of Emporium, for a throw-away test container.
[emporium-bench-slow]
name=Emporium bench: a repository served slowly
baseurl=http://127.0.0.1:$SLOW_PORT/emporium-bench-slow/
enabled=1
gpgcheck=0
repo_gpgcheck=0
skip_if_unavailable=0
proxy=
EOF
    slow_repo_cache
}
# The four non-free repositories (off), served by the same server
slow_nonfree_on() {
    local id
    slow_repo_start
    mkdir -p "$(dirname "$SLOW_OVERRIDE")"
    {
        echo "# Written by tools/check-real.sh of Emporium, for a throw-away test container."
        for id in "${SLOW_NONFREE[@]}"; do
            printf '[%s]\nbaseurl=http://127.0.0.1:%s/%s/\nmirrorlist=\nmetalink=\nproxy=\nskip_if_unavailable=0\n' "$id" "$SLOW_PORT" "$id"
        done
    } > "$SLOW_OVERRIDE"
    restart_packagekit
    packagekitd_up || bad "packagekitd did not answer within 60 s once the non-free repositories were moved"
}
slow_repo_off() {
    slow_repo_mode fast
    rm -f "$SLOW_REPO_FILE" "$SLOW_OVERRIDE"
    restart_packagekit
}
# The files of the repositories, kept before a scenario that switches them and
# put back after it when they differ: a switch PackageKit did not answer in
# time may still be done later by packagekitd (seen in the owner's VM, 19 Dec.:
# Nonfree on at the end of a group stopped at "2 of 4")
REPOS_KEPT=$RUN_HOME/repos-kept
repos_keep() {
    rm -rf "$REPOS_KEPT"
    mkdir -p "$REPOS_KEPT"
    cp -p /etc/yum.repos.d/*.repo "$REPOS_KEPT/"
}
repos_put_back() {
    local file changed=0
    for file in "$REPOS_KEPT"/*.repo; do
        if ! cmp -s "$file" "/etc/yum.repos.d/$(basename "$file")"; then
            cp -p "$file" /etc/yum.repos.d/
            echo "  put back as it was: /etc/yum.repos.d/$(basename "$file")"
            changed=1
        fi
    done
    [ "$changed" = 0 ] || restart_packagekit
}
# How many times the server sent repomd.xml slowly since the mark
SLOW_MARK=0
slow_mark() { SLOW_MARK=$(wc -l < "$LOG_DIR/slow-repo.log"); }
slow_sent() { tail -n +"$((SLOW_MARK + 1))" "$LOG_DIR/slow-repo.log" | grep -c 'repomd.xml: [0-9]* bytes in .* (slow)$' || true; }
# Whether packagekitd answers a call that its main loop handles, within 2 s
packagekitd_answers() {
    busctl --system --timeout=2 call org.freedesktop.PackageKit /org/freedesktop/PackageKit org.freedesktop.PackageKit GetTransactionList > /dev/null 2>&1
}
# Waits (60 s at most) until packagekitd runs and answers; it is started by D-Bus if needed
packagekitd_up() {
    for _ in $(seq 1 30); do
        packagekitd_answers && return 0
        sleep 2
    done
    return 1
}

# The date of the last forced refresh Emporium asked for (PackageKitBackend.cpp,
# LastForcedRefresh in the group PackageKit of its state file): "none" forgets
# it, so that the next start forces a refresh; "now" keeps the next start from
# forcing one; "ago SECONDS" sets it that long ago. "emporium --test" runs in
# the test mode of Qt, whose state
# directory is ~/.qttest/state; KConfig writes a date as
# "2026,12,19,14,55,20.384,UTC" (read in that file on the bench, 19 Dec.).
STATE_FILE=$RUN_HOME/home/.qttest/state/emporiumstaterc
forced_refresh() {
    as_user mkdir -p "$(dirname "$STATE_FILE")"
    as_user touch "$STATE_FILE"
    sed -i '/^LastForcedRefresh=/d' "$STATE_FILE"
    if [ "$1" != none ]; then
        local when=now
        [ "$1" != ago ] || when="$2 seconds ago"
        grep -q '^\[PackageKit\]$' "$STATE_FILE" || printf '\n[PackageKit]\n' >> "$STATE_FILE"
        sed -i "/^\[PackageKit\]\$/a LastForcedRefresh=$(date -u -d "$when" +%Y,%-m,%-d,%-H,%-M,%-S.000,UTC)" "$STATE_FILE"
    fi
}

# Criteria 1 and 2: the first start after more than an hour. Emporium forces a
# refresh, which the slow repository makes last 60 s.
scenario_first-launch() {
    slow_repo_on
    forced_refresh none
    slow_repo_mode slow 60
    slow_mark
    SCRIPT_TIMEOUT=1200 run_script first-launch first-launch.qml packagekit-backend
    expect_log "Emporium forced a refresh at its start" 'Refreshing the package lists, forced: true'
    if [ "$(slow_sent)" -ge 1 ]; then good "the refresh downloaded the slow repomd.xml ($(slow_sent) time(s))"; else bad "the slow repository was not refreshed during the run (see $LOG_DIR/slow-repo.log)"; fi
    slow_repo_off
}

# Lot 16, point 7 (V1 audit, V1-UI-05; the owner's decision): the first
# start after more than an hour, without network, with one update known
# before (rootcerts, as rpm-update). Every download of dnf goes to a port
# nobody listens on (proxy= in dnf.conf, as the review did). The refresh of
# the start fails: no error window, the known update stays listed, and the
# page says it could not check; a refresh that is asked for shows its error.
# It replaces "refresh-error" (first-launch refresh lot, criterion 3: the
# error of the refresh of the start was shown).
scenario_refresh-offline() {
    local pending=0 conf=/etc/dnf/dnf.conf kept=$RUN_HOME/dnf.conf.kept
    flathub_state none
    mkdir -p "$(dirname "$DNF_OVERRIDE")"
    printf '[updates-x86_64]\nincludepkgs=rootcerts\n' > "$DNF_OVERRIDE"
    dnf5 check-upgrade rootcerts > /dev/null 2>&1 || pending=$?
    if [ "$pending" != 100 ]; then
        dnf5 downgrade -y rootcerts >> "$LOG_DIR/dnf.log" 2>&1 || true
        pending=0
        dnf5 check-upgrade rootcerts > /dev/null 2>&1 || pending=$?
    fi
    if [ "$pending" != 100 ]; then
        bad "could not prepare the scenario: no update of rootcerts is pending (see $LOG_DIR/dnf.log)"
        rm -f "$DNF_OVERRIDE"
        restart_packagekit
        return
    fi
    # The lists PackageKit knows, made while the network is there
    restart_packagekit
    env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY pkgcli refresh >> "$LOG_DIR/pkgcli-refresh.log" 2>&1 || bad "pkgcli refresh before the scenario failed (see $LOG_DIR/pkgcli-refresh.log)"
    forced_refresh none
    # No network for dnf from here on
    cp -p "$conf" "$kept"
    sed -i '/^proxy[[:space:]]*=/d' "$conf"
    echo 'proxy=http://127.0.0.1:9' >> "$conf"
    restart_packagekit
    SCRIPT_TIMEOUT=1200 run_script refresh-offline refresh-offline.qml packagekit-backend
    cp -p "$kept" "$conf"
    rm -f "$kept" "$DNF_OVERRIDE"
    restart_packagekit
    expect_log "Emporium forced a refresh at its start" 'Refreshing the package lists, forced: true'
    expect_log "the updates the lists on the disk know were listed first" 'RefreshOutcome: at the start, the updates the lists on the disk know first, then the refresh'
    expect_log "the backend logged that nobody asked for the refresh that failed" 'RefreshOutcome: the refresh of the lists failed - nobody asked for this check: no error window'
    expect_log "and that the known list stays" 'RefreshOutcome: the refresh failed - the list of updates known before stays'
    # Lot 21, part C3 (V1 audit, CPP-05): the refresh of the start failed, so it
    # does not count: the one asked for a moment later is forced too
    if [ "$(grep -a -c -F 'Refreshing the package lists, forced: true' "$LAST_LOG" || true)" = 2 ]; then
        good "the refresh asked for right after the one that failed was forced too"
    else
        bad "the refreshes were: $(grep -a -o -E 'Refreshing the package lists, forced: (true|false)' "$LAST_LOG" | tr '\n' ';')"
    fi
    if grep -q '^LastForcedRefresh=' "$STATE_FILE"; then
        bad "two refreshes failed and a date is left: $(grep '^LastForcedRefresh=' "$STATE_FILE")"
    else
        good "no date of a forced refresh is left by two that failed"
    fi
    expect_log "the error of the refresh that was asked for is shown" 'RefreshOutcome: the refresh of the lists failed - asked for by the user: the error is shown'
}

# Criteria 7 and 6: another program (pkgcli) forces a refresh, which lasts
# 60 s; Emporium starts while packagekitd is busy with it, without a refresh of
# its own; then the switch of the non-free repositories
scenario_busy-at-start() {
    local pkgcli_pid busy=0 rc=0 first_refresh first_click
    rpm_installed kmines
    repos_keep
    slow_repo_on
    forced_refresh now
    # packagekitd running first: the forced refresh of pkgcli must not be
    # the call that starts it
    packagekitd_up || bad "packagekitd did not answer within 60 s before \"pkgcli refresh force\""
    slow_repo_mode slow 60
    slow_mark
    env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY pkgcli refresh force > "$LOG_DIR/pkgcli-refresh-force.log" 2>&1 &
    pkgcli_pid=$!
    for _ in $(seq 1 20); do
        if ! packagekitd_answers; then
            busy=1
            break
        fi
        sleep 1
    done
    if [ "$busy" = 1 ]; then good "packagekitd does not answer: busy with the refresh of pkgcli when Emporium starts"; else bad "packagekitd still answered 20 s after \"pkgcli refresh force\""; fi
    SCRIPT_TIMEOUT=1200 run_script busy-at-start busy-at-start.qml packagekit-backend
    wait "$pkgcli_pid" || rc=$?
    if [ "$rc" = 0 ]; then good "pkgcli refresh force succeeded"; else bad "pkgcli refresh force failed, code $rc (see $LOG_DIR/pkgcli-refresh-force.log)"; fi
    # At its start: before the first click; the refresh the page starts once the
    # repositories are on may be forced, when the scenario lasted more than 5 minutes
    first_refresh=$(grep -a -n -m 1 -F 'Refreshing the package lists, forced: true' "$LAST_LOG" | cut -d: -f1 || true)
    first_click=$(grep -a -n -m 1 -F 'step 4: click 1' "$LAST_LOG" | cut -d: -f1 || true)
    if [ -z "$first_refresh" ] || { [ -n "$first_click" ] && [ "$first_refresh" -gt "$first_click" ]; }; then
        good "Emporium did not force a refresh of its own at its start"
    else
        bad "Emporium forced a refresh of its own at its start (line $first_refresh of the log, before the first click)"
    fi
    if [ "$(slow_sent)" -ge 1 ]; then good "the refresh of pkgcli downloaded the slow repomd.xml"; else bad "the slow repository was not refreshed during the run (see $LOG_DIR/slow-repo.log)"; fi
    slow_repo_off
    repos_put_back
}

# Lot 16, point 6 (V1 audit, V1-UI-04): a sign of loading while the
# selection of Explore, then the repositories of Sources, are not there yet.
# As busy-at-start: another program (pkgcli) forces a refresh that lasts
# 30 s, and Emporium starts while packagekitd is busy with it: nothing of
# PackageKit can come before, and the sign has that long to be seen (on a
# packagekitd that is free, the selection came 1.4 s after the script
# started looking).
loading_sign() {
    local name=$1 pkgcli_pid busy=0 rc=0
    flathub_state none
    repos_keep
    slow_repo_on
    forced_refresh now
    packagekitd_up || bad "packagekitd did not answer within 60 s before \"pkgcli refresh force\""
    slow_repo_mode slow 30
    env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY pkgcli refresh force > "$LOG_DIR/pkgcli-refresh-force.log" 2>&1 &
    pkgcli_pid=$!
    for _ in $(seq 1 20); do
        if ! packagekitd_answers; then
            busy=1
            break
        fi
        sleep 1
    done
    if [ "$busy" = 1 ]; then good "packagekitd does not answer: busy with the refresh of pkgcli when Emporium starts"; else bad "packagekitd still answered 20 s after \"pkgcli refresh force\""; fi
    SCRIPT_TIMEOUT=900 run_script "$name" "$name.qml" packagekit-backend
    wait "$pkgcli_pid" || rc=$?
    if [ "$rc" = 0 ]; then good "pkgcli refresh force succeeded"; else bad "pkgcli refresh force failed, code $rc (see $LOG_DIR/pkgcli-refresh-force.log)"; fi
    slow_repo_off
    repos_put_back
}
scenario_loading-explore() { loading_sign loading-explore; }
scenario_loading-sources() { loading_sign loading-sources; }

# Lot 20 (the owner, 25 Dec. 2026: "Emporium freezes until the search is over,
# then the tab appears"): the Updates page opened while updates are searched
# for. First start after more than an hour: Emporium forces a refresh, which
# the slow repository makes last 40 s.
# The Updates page also tidies up the report of the last offline update
# (OfflineResults.h), as Discover does: a report that says "failed" is
# cleared, once packagekitd answers; the one of a success is kept.
offline_report() {
    mkdir -p "$(dirname "$OFFLINE_RESULTS")"
    printf '[PackageKit Offline Update Results]\nSuccess=%s\n' "$1" > "$OFFLINE_RESULTS"
}
updates_opening() {
    local name=$1
    offline_report false
    flathub_state none
    slow_repo_on
    forced_refresh none
    slow_repo_mode slow 40
    slow_mark
    SCRIPT_TIMEOUT=900 run_script "$name" "$name.qml" packagekit-backend
    expect_log "Emporium forced a refresh at its start" 'Refreshing the package lists, forced: true'
    if [ "$(slow_sent)" -ge 1 ]; then good "the refresh downloaded the slow repomd.xml ($(slow_sent) time(s))"; else bad "the slow repository was not refreshed during the run (see $LOG_DIR/slow-repo.log)"; fi
    if [ ! -e "$OFFLINE_RESULTS" ]; then good "the report of an offline update that failed was cleared"; else bad "the report of an offline update that failed is still there: $OFFLINE_RESULTS"; fi
    rm -f "$OFFLINE_RESULTS"
    slow_repo_off
}
scenario_updates-during-refresh() { updates_opening updates-during-refresh; }
scenario_updates-at-start() { updates_opening updates-at-start; }

# Lot 20: the same page while another program (pkgcli) forces a refresh that
# lasts 40 s, started before Emporium, as busy-at-start
scenario_updates-busy() {
    local pkgcli_pid busy=0 rc=0
    offline_report true
    flathub_state none
    slow_repo_on
    forced_refresh now
    packagekitd_up || bad "packagekitd did not answer within 60 s before \"pkgcli refresh force\""
    slow_repo_mode slow 40
    env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY pkgcli refresh force > "$LOG_DIR/pkgcli-refresh-force.log" 2>&1 &
    pkgcli_pid=$!
    for _ in $(seq 1 20); do
        if ! packagekitd_answers; then
            busy=1
            break
        fi
        sleep 1
    done
    if [ "$busy" = 1 ]; then good "packagekitd does not answer: busy with the refresh of pkgcli when Emporium starts"; else bad "packagekitd still answered 20 s after \"pkgcli refresh force\""; fi
    SCRIPT_TIMEOUT=900 run_script updates-busy updates-busy.qml packagekit-backend
    wait "$pkgcli_pid" || rc=$?
    if [ "$rc" = 0 ]; then good "pkgcli refresh force succeeded"; else bad "pkgcli refresh force failed, code $rc (see $LOG_DIR/pkgcli-refresh-force.log)"; fi
    expect_no_log "Emporium did not force a refresh of its own" 'Refreshing the package lists, forced: true'
    if [ -e "$OFFLINE_RESULTS" ]; then good "the report of an offline update that succeeded is kept"; else bad "the report of an offline update that succeeded was cleared"; fi
    rm -f "$OFFLINE_RESULTS"
    slow_repo_off
}

# Lot 20: Flatpak alone, without any remote: the page must not search for
# ever. Lot 22, part E: the progress of the search, which stayed at 0 there
# (docs/internal/STATE.md, lot 20), is 100 at the end.
scenario_updates-flatpak-alone() {
    flathub_state none
    run_script updates-flatpak-alone updates-flatpak-alone.qml flatpak-backend
}

# Lot 21, part B (V1 audit, CPP-08): the warning about the repositories that
# are on for urpmi and off for Emporium. An urpmi.cfg with one Nonfree and one
# Tainted medium, as a mirror list writes them (UrpmiMedia.h); the four non-free
# repositories off, on the local server; a refresh forced at the start. polkit
# refuses the second repository of the first "Enable for Emporium".
scenario_urpmi-warning() {
    local on requests refusals
    flathub_state none
    repos_keep
    slow_nonfree_on
    slow_repo_mode fast
    forced_refresh none
    cp "$URPMI_CFG" "$URPMI_BACKUP"
    cat > "$URPMI_CFG" << 'EOF'
{
}
Nonfree\ Release\ (bench1) {
  key-ids: 80420f66
  mirrorlist: $MIRRORLIST
  with-dir: media/nonfree/release
}
Tainted\ Updates\ (bench2) {
  key-ids: 80420f66
  mirrorlist: $MIRRORLIST
  update
  with-dir: media/tainted/updates
}
EOF
    polkit_mark
    polkit_refuse org.freedesktop.packagekit.system-sources-configure 2
    SCRIPT_TIMEOUT=500 run_script urpmi-warning urpmi-warning.qml packagekit-backend
    requests=$(polkit_requests)
    refusals=$(polkit_refusals)
    polkit_refuse_off
    cp "$URPMI_BACKUP" "$URPMI_CFG"
    rm -f "$URPMI_BACKUP"
    expect_log "Emporium forced a refresh at its start" 'Refreshing the package lists, forced: true'
    if [ "$requests" = 3 ] && [ "$refusals" = 1 ]; then
        good "polkit was asked 3 times to configure the repositories and refused 1 (1 + 1 refused, then 1)"
    else
        bad "polkit was asked $requests time(s) to configure the repositories and refused $refusals; expected 3 and 1"
    fi
    on=$(dnf5 repolist 2> /dev/null | awk '{ print $1 }' | grep -E 'nonfree|tainted' | sort | tr '\n' ' ' || true)
    if [ "$on" = "mageia-x86_64-nonfree updates-x86_64-tainted " ]; then
        good "dnf5 repolist: the two repositories urpmi uses are on, no other"
    else
        bad "dnf5 repolist, nonfree and tainted: ${on:-none}"
    fi
    slow_repo_off
    repos_put_back
}

# Lot 21, part C1 (V1 audit, CPP-01): packagekitd accepts a search, then says
# nothing more: SIGSTOP, in the place of a packagekitd that hangs. The limit of
# a search, 15 minutes, is 10 s here (EMPORIUM_SEARCH_LIMIT_S, SearchLimit.h).
# Stopped before it has accepted the search, the call fails by itself after
# 25 s: not the case to test, so the host waits for the proof that it was.
SEARCH_LIMIT_S=10
# wait_for SECONDS PATTERN FILE
wait_for() {
    for _ in $(seq 1 $(($1 * 20))); do
        grep -a -q -E -- "$2" "$3" 2> /dev/null && return 0
        sleep 0.05
    done
    return 1
}
search_hangs_host() {
    local kind=$1 log=$2 bus=$LOG_DIR/$1-hangs-bus.txt monitor before accepted=0
    if [ "$kind" = refresh ]; then
        # The refresh runs once it asks the local server for its repomd.xml
        wait_for 120 'Refreshing the package lists, forced: true' "$log" || return 1
        for _ in $(seq 1 400); do
            [ "$(wc -l < "$LOG_DIR/slow-repo.log")" -gt "$SLOW_MARK" ] && break
            sleep 0.05
        done
        [ "$(wc -l < "$LOG_DIR/slow-repo.log")" -gt "$SLOW_MARK" ] || return 1
    else
        # What is said on the system bus: the list packagekitd is asked for, then its answer to
        # that call (it took it). The first list, the one of the start, is over by then.
        stdbuf -oL busctl --system monitor --match="type='method_call',member='GetUpdates'" \
            --match="type='method_return',sender='org.freedesktop.PackageKit'" > "$bus" 2>&1 &
        monitor=$!
        wait_for 120 'stage 1: search under way' "$log" || { kill "$monitor"; return 1; }
        before=$(wc -l < "$bus")
        for _ in $(seq 1 1200); do
            if tail -n +"$((before + 1))" "$bus" | sed -n '/Member=GetUpdates/,$p' | grep -q 'Type=method_return'; then
                accepted=1
                break
            fi
            sleep 0.02
        done
        kill "$monitor"
        [ "$accepted" = 1 ] || return 1
    fi
    pkill -STOP -x packagekitd || return 1
    echo "packagekitd stopped"
    wait_for 180 'packagekitd may go on' "$log" || true
    pkill -CONT -x packagekitd
    echo "packagekitd continued"
}
search_hangs() {
    local kind=$1 name=$2 host_pid host_log=$LOG_DIR/$2-host.txt
    flathub_state none
    slow_repo_on
    if [ "$kind" = refresh ]; then forced_refresh none; else forced_refresh now; fi
    slow_mark
    search_hangs_host "$kind" "$LOG_DIR/$name.log" > "$host_log" 2>&1 &
    host_pid=$!
    SCRIPT_TIMEOUT=400 run_script "$name" "$name.qml" packagekit-backend "EMPORIUM_SEARCH_LIMIT_S=$SEARCH_LIMIT_S"
    kill "$host_pid" 2> /dev/null || true
    wait "$host_pid" 2> /dev/null || true
    # Never left stopped, whatever happened
    pkill -CONT -x packagekitd || true
    if [ "$(tr '\n' ',' < "$host_log")" = "packagekitd stopped,packagekitd continued," ]; then
        good "packagekitd was stopped in the middle of the search, then went on"
    else
        bad "the starting state was not made: $(tr '\n' ',' < "$host_log")"
    fi
    expect_log "the log says that the limit is the one of a test bench" "EMPORIUM_SEARCH_LIMIT_S is set, for a test bench: a search is given up after $SEARCH_LIMIT_S s"
    slow_repo_off
}
scenario_refresh-hangs() {
    search_hangs refresh refresh-hangs
    expect_log "the refresh was given up at the limit" "SearchLimit: the refresh of the lists has not ended after $SEARCH_LIMIT_S s: given up"
    expect_log "the calls that waited were made" 'packagekitd did not end in time what was asked: the'
    expect_log "its late end was seen" 'SearchLimit: what was given up has ended'
}
scenario_updates-list-hangs() {
    search_hangs list updates-list-hangs
    expect_log "the list was given up at the limit" "SearchLimit: the list of the updates has not ended after $SEARCH_LIMIT_S s: given up"
    expect_log "its late end was seen" 'SearchLimit: what was given up has ended'
}

# Criteria 6, 1 and 5: the switch of the non-free repositories, each
# repository served in 35 s: turning one on makes PackageKit download its
# lists. Once the four are on, the page refreshes the lists as F5 does, forced
# (the last forced refresh was 10 minutes ago, more than the 5 minutes of F5),
# and with the extra slow repository it lasts a minute: the second click
# (off) comes during that refresh.
scenario_group-slow() {
    local before after
    repos_keep
    slow_repo_on
    slow_nonfree_on
    forced_refresh ago 600
    slow_repo_mode slow 35
    slow_mark
    before=$(dnf5 repolist 2> /dev/null | sort)
    SCRIPT_TIMEOUT=1500 run_script group-slow group-slow.qml packagekit-backend
    after=$(dnf5 repolist 2> /dev/null | sort)
    if [ "$before" = "$after" ]; then good "dnf5 repolist is the same before and after"; else bad "dnf5 repolist changed: $(echo "$after" | tr '\n' ' ')"; fi
    expect_log "the page refreshed the lists, forced, once the four were on" 'Refreshing the package lists, forced: true'
    if [ "$(slow_sent)" -ge 5 ]; then good "the repositories were downloaded slowly $(slow_sent) times"; else bad "the slow repositories were downloaded $(slow_sent) time(s), expected 5 at least: the four, then the refresh (see $LOG_DIR/slow-repo.log)"; fi
    # Once packagekitd is idle: a switch that got no answer may still be done
    for _ in $(seq 1 60); do
        packagekitd_answers && break
        sleep 2
    done
    after=$(dnf5 repolist 2> /dev/null | sort)
    if [ "$before" = "$after" ]; then good "dnf5 repolist is still the same once packagekitd is idle"; else bad "dnf5 repolist changed once packagekitd was idle: $(echo "$after" | tr '\n' ' ')"; fi
    slow_repo_off
    repos_put_back
}

# Lot 20: the error window of group-nonfree in the VM (25 Dec. 2026, run
# 20261225-195043). As group-slow, and:
#   - the catalogue of applications changes during the forced refresh (a file
#     more in /var/cache/swcatalog/xml), so that Emporium loads it again at
#     the end of the refresh and looks up the selection of Explore;
#   - packagekitd says nothing for 38 s, from 1.5 s after the first repository
#     is turned off: SIGSTOP, then SIGCONT, in the place of what it does by
#     itself after a refresh or a change of a repository (it reads its
#     repositories again in its main loop);
#   - polkit takes 8 s to answer about a repository, as a password window:
#     the first change is still running when packagekitd stops.
# The calls made meanwhile got no answer within 25 s ("Did not receive a
# reply") and opened the window "Update Issue".
group_catalog_host() {
    local log=$1
    # Each step waits 15 minutes at most
    wait_log() { for _ in $(seq 1 4500); do grep -a -q -E -- "$1" "$log" 2> /dev/null && return 0; sleep 0.2; done; return 1; }
    wait_log 'Refreshing the package lists, forced: true' || return 1
    mkdir -p "$(dirname "$CATALOG_EXTRA")"
    printf '<?xml version="1.0" encoding="UTF-8"?>\n<components version="0.16" origin="emporium-bench">\n</components>\n' > "$CATALOG_EXTRA"
    echo "catalogue added"
    wait_log 'repository .* turned off now' || return 1
    sleep 1.5
    # By name: the packagekitd of an earlier bus of the bench may still be there
    pkill -STOP -x packagekitd || return 1
    echo "packagekitd stopped"
    sleep 38
    pkill -CONT -x packagekitd
    echo "packagekitd continued"
}
scenario_group-catalog() {
    local before after host_pid host_log=$LOG_DIR/group-catalog-host.txt
    flathub_state none
    repos_keep
    slow_repo_on
    slow_nonfree_on
    forced_refresh ago 600
    slow_repo_mode slow 15
    polkit_hold org.freedesktop.packagekit.system-sources-configure 8
    before=$(dnf5 repolist 2> /dev/null | sort)
    rm -f "$CATALOG_EXTRA"
    group_catalog_host "$LOG_DIR/group-catalog.log" > "$host_log" 2>&1 &
    host_pid=$!
    SCRIPT_TIMEOUT=1500 run_script group-catalog group-catalog.qml packagekit-backend
    kill "$host_pid" 2> /dev/null || true
    wait "$host_pid" 2> /dev/null || true
    # Never left stopped, whatever happened
    pkill -CONT -x packagekitd || true
    polkit_release
    if [ "$(tr '\n' ',' < "$host_log")" = "catalogue added,packagekitd stopped,packagekitd continued," ]; then
        good "the catalogue changed during the refresh, and packagekitd was silent for 38 s after the first repository was turned off"
    else
        bad "the starting state was not made: $(tr '\n' ',' < "$host_log")"
    fi
    expect_log "the page refreshed the lists, forced, once the four were on" 'Refreshing the package lists, forced: true'
    after=$(dnf5 repolist 2> /dev/null | sort)
    if [ "$before" = "$after" ]; then good "dnf5 repolist is the same before and after"; else bad "dnf5 repolist changed: $(echo "$after" | tr '\n' ' ')"; fi
    rm -f "$CATALOG_EXTRA"
    slow_repo_off
    repos_put_back
}

# Group switch lot, criteria 1 and 2: one change of the group lasts longer
# than the two minutes after which SoukSourcesPage.qml gave up (Main at
# e979e44d4): the four non-free repositories on the local server, at full
# speed, except the first repomd.xml of updates-x86_64-nonfree, sent in 150 s.
# Turning a repository on makes PackageKit download its lists in the
# transaction, so that change lasts 150 s at least, whatever the order of the
# four and the speed of the runner. No refresh is forced (the last one was a
# moment ago): the other downloads are at once.
scenario_group-long-change() {
    local before after
    repos_keep
    slow_nonfree_on
    forced_refresh now
    slow_repo_mode once 150 updates-x86_64-nonfree
    slow_mark
    before=$(dnf5 repolist 2> /dev/null | sort)
    SCRIPT_TIMEOUT=1200 run_script group-long-change group-long-change.qml packagekit-backend
    after=$(dnf5 repolist 2> /dev/null | sort)
    if [ "$before" = "$after" ]; then good "dnf5 repolist is the same before and after"; else bad "dnf5 repolist changed: $(echo "$after" | tr '\n' ' ')"; fi
    if tail -n +"$((SLOW_MARK + 1))" "$LOG_DIR/slow-repo.log" | grep -q -E '/updates-x86_64-nonfree/repodata/repomd\.xml: [0-9]+ bytes in 1[5-9][0-9]\.[0-9] s \(slow\)$'; then
        good "the change of updates-x86_64-nonfree downloaded its repomd.xml in 150 s at least"
    else
        bad "repomd.xml of updates-x86_64-nonfree was not sent in 150 s (see $LOG_DIR/slow-repo.log)"
    fi
    slow_repo_off
    repos_put_back
}

# Group switch lot, criterion 3: a change of the group refused (the password
# window closed, a wrong password). polkit says no to the second change of
# the first click (on) and to the second change of the third click (off);
# each time the group stops there, its line says how far it went, and the
# next click goes on with the rest, in the same direction. The four
# repositories on the local server, at full speed.
scenario_group-refused() {
    local before after requests refusals
    repos_keep
    slow_nonfree_on
    slow_repo_mode fast
    before=$(dnf5 repolist 2> /dev/null | sort)
    polkit_mark
    polkit_refuse org.freedesktop.packagekit.system-sources-configure 2 7
    run_script group-refused group-refused.qml packagekit-backend
    requests=$(polkit_requests)
    refusals=$(polkit_refusals)
    polkit_refuse_off
    if [ "$requests" = 10 ] && [ "$refusals" = 2 ]; then
        good "polkit was asked 10 times to configure the repositories and refused 2 (1 + 1 refused + 3, then 1 + 1 refused + 3)"
    else
        bad "polkit was asked $requests time(s) to configure the repositories and refused $refusals; expected 10 and 2"
    fi
    after=$(dnf5 repolist 2> /dev/null | sort)
    if [ "$before" = "$after" ]; then good "dnf5 repolist is the same before and after"; else bad "dnf5 repolist changed: $(echo "$after" | tr '\n' ' ')"; fi
    slow_repo_off
    repos_put_back
}

# --- The host of the VM scenarios ---------------------------------------------------
# The scenarios of tools/tests/vm/ ask their host for pictures, for the
# password window and for a few checks (tools/tests/vm/VmHost.qml), as
# tools/vm-acceptance.sh answers them in the owner's VM. Here:
#   - a picture is not taken (no screen): the request is answered "ok";
#   - a password window is a polkit rule that calls WINDOW_HELPER for every
#     request of the test user: an action whose answer for an active session
#     is "yes" passes at once, as one already granted to the same program in
#     the last 5 minutes (auth_admin_keep); for the others the helper writes
#     one line in windows.log (a window opens) and waits until this script
#     writes the answer, "yes" (password typed) or "no" (Escape), 8 seconds
#     at most (polkit.spawn() gives a command 10 seconds, polkit 127,
#     polkitbackendduktapeauthority.c), then says "yes"; after a "no", the
#     checks polkit makes of the actions that imply the one denied get "no"
#     without a window, as on a real session;
#   - the checks of the host are made here (kmines-running, flathub-system,
#     rootcerts-up-to-date); polkit-keep-one-hour is answered "none": a rule
#     stands for the password, there is nothing to see; polkit-keep-off is
#     answered by the guest part of the tool itself (guest_bench_on).
# The log is written by the program under test: only the lines of the
# protocol are read, with fixed verbs and checked names; nothing in them is run.

VM_ACK=$ROOT/build-vm-acceptance/ack
WINDOW_DIR=/run/emporium-bench
VM_READY=0
VM_PROTOCOL='^qml: vm: (SHOT|PASSWORD|HOST|WINDOWS|LATE-PASSWORD|RESULT): (.{1,2000})$'
# Set by a scenario for its own run: a function called with the name of each
# picture before it is answered, and one called with each line of the log
VM_ON_SHOT=
VM_ON_LINE=

vm_bench_setup() {
    [ "$VM_READY" = 0 ] || return 0
    mkdir -p "$WINDOW_DIR"
    # polkitd runs the helper as its own user, which writes there
    chmod 0777 "$WINDOW_DIR"
    # The answer of each action for an active session, read here: the helper
    # cannot ask polkitd (pkaction) while polkitd waits for it
    pkaction --verbose 2> /dev/null | awk '/^[^ ].*:$/ { id = substr($0, 1, length($0) - 1) } /^ *implicit active:/ { print id, $3 }' > "$WINDOW_DIR/implicit"
    mkdir -p "$(dirname "$WINDOW_HELPER")"
    cat > "$WINDOW_HELPER" << 'HELPER'
#!/bin/bash
# Written by tools/check-real.sh of Emporium, for a throw-away test container:
# a password window of a real session, for polkit. ACTION PID
dir=/run/emporium-bench
action=$1
pid=$2
implicit=$(awk -v a="$action" '$1 == a { print $2 }' "$dir/implicit")
case $implicit in
    yes | "") echo yes; exit 0 ;;
esac
now=$(date +%s)
# Once a window was answered "no", polkit asks the rules about the actions that
# imply the one denied (polkit 127, check_authorization_sync(): "then see if
# implied by another action"), without a window: package-downgrade after
# package-install. The same program gets "no" for 3 seconds, without a window.
if awk -v p="$pid" -v n="$now" '$1 == p && n - $2 <= 3 { found = 1 } END { exit !found }' "$dir/denied" 2> /dev/null; then
    echo no
    exit 0
fi
if [[ $implicit == *_keep ]] && awk -v p="$pid" -v a="$action" -v n="$now" '$1 == p && $2 == a && n - $3 < 300 { found = 1 } END { exit !found }' "$dir/kept" 2> /dev/null; then
    echo yes
    exit 0
fi
number=$(flock "$dir/windows.log" bash -c 'echo "$1 $2" >> "$0"; wc -l < "$0"' "$dir/windows.log" "$action" "$pid")
answer=
for _ in $(seq 1 80); do
    if [ -s "$dir/answer-$number" ]; then
        answer=$(head -c 3 "$dir/answer-$number")
        break
    fi
    sleep 0.1
done
[ "$answer" = no ] || answer=yes
if [ "$answer" = no ]; then
    echo "$pid $(date +%s)" >> "$dir/denied"
fi
if [ "$answer" = yes ] && [[ $implicit == *_keep ]]; then
    echo "$pid $action $now" >> "$dir/kept"
fi
echo "$answer"
HELPER
    chmod 0755 "$WINDOW_HELPER"
    cat > "$WINDOW_RULES" << RULES
// Written by tools/check-real.sh of Emporium, for a throw-away test container.
polkit.addRule(function(action, subject) {
    if (subject.user == "$BENCH_USER") {
        var answer = polkit.spawn(["$WINDOW_HELPER", action.id, String(subject.pid)]).trim();
        polkit.log("emporium-bench window action=" + action.id + " answer=" + answer);
        if (answer == "no") {
            return polkit.Result.NO;
        }
    }
});
RULES
    chmod 644 "$WINDOW_RULES"
    # polkitd watches the directory and reads the rules again
    sleep 2
    VM_READY=1
}

# A window that no request waits for: right, and answered "yes", when the
# scenario said "LATE-PASSWORD: N" and N seconds went by since the last
# password, as late_window of tools/vm-acceptance.sh; else it is left to the
# helper, and counted as one too many
vm_late_window() {
    [ -n "$VM_LATE" ] && [ -n "$VM_TYPED_AT" ] && [ "$(vm_windows)" -gt "$VM_SEEN" ] || return 0
    [ $((SECONDS - VM_TYPED_AT)) -ge "$VM_LATE" ] || return 0
    VM_SEEN=$((VM_SEEN + 1))
    VM_HANDLED=$((VM_HANDLED + 1))
    echo yes > "$WINDOW_DIR/answer-$VM_SEEN"
    echo "    window $VM_SEEN opened $((SECONDS - VM_TYPED_AT)) s after the last password (kept $VM_LATE s): typed again, one window more expected"
    VM_TYPED_AT=$SECONDS
    VM_MAX=$((VM_MAX + 1))
}
# The answer to request NUMBER: one word in the file the scenario reads
vm_ack() {
    printf '%s\n' "$2" > "$VM_ACK/.$1"
    chmod 644 "$VM_ACK/.$1"
    mv "$VM_ACK/.$1" "$VM_ACK/$1"
    echo "    answered $1: $2"
}
vm_windows() { wc -l < "$WINDOW_DIR/windows.log"; }
# Waits (30 s at most) for a window not seen yet
vm_wait_window() {
    for _ in $(seq 1 60); do
        if [ "$(vm_windows)" -gt "$VM_SEEN" ]; then
            VM_SEEN=$((VM_SEEN + 1))
            return 0
        fi
        sleep 0.5
    done
    return 1
}
vm_line() {
    local line=$1 verb argument
    [ -z "$VM_ON_LINE" ] || "$VM_ON_LINE" "$line"
    [[ $line =~ $VM_PROTOCOL ]] || return 0
    verb=${BASH_REMATCH[1]}
    argument=${BASH_REMATCH[2]}
    case $verb in
        SHOT | PASSWORD | HOST)
            VM_REQUESTS=$((VM_REQUESTS + 1))
            [ "$VM_REQUESTS" -le 100 ] || return 0
            ;;
    esac
    case $verb in
        SHOT)
            # "<name> sheet": an error window of Emporium is open (VmHost.qml)
            if [[ $argument =~ ^[a-z0-9-]{1,40}( sheet)?$ ]]; then
                echo "    picture asked: $argument (no screen on the bench)"
                [ -z "$VM_ON_SHOT" ] || "$VM_ON_SHOT" "$argument"
                vm_ack "$VM_REQUESTS" ok
            else
                bad "a picture with a name that is not allowed was asked for"
                vm_ack "$VM_REQUESTS" none
            fi
            ;;
        PASSWORD)
            case $argument in
                wait)
                    if vm_wait_window; then vm_ack "$VM_REQUESTS" open; else vm_ack "$VM_REQUESTS" none; fi
                    ;;
                type | cancel)
                    if [ "$VM_SEEN" -le "$VM_HANDLED" ] && ! vm_wait_window; then
                        vm_ack "$VM_REQUESTS" none
                        return 0
                    fi
                    VM_HANDLED=$((VM_HANDLED + 1))
                    if [ "$argument" = type ]; then
                        VM_TYPED_AT=$SECONDS
                        echo yes > "$WINDOW_DIR/answer-$VM_SEEN"
                        vm_ack "$VM_REQUESTS" typed
                    else
                        echo no > "$WINDOW_DIR/answer-$VM_SEEN"
                        vm_ack "$VM_REQUESTS" cancelled
                    fi
                    ;;
                *) bad "PASSWORD with an unknown word"; vm_ack "$VM_REQUESTS" none ;;
            esac
            ;;
        HOST)
            case $argument in
                kmines-running)
                    local found=no
                    for _ in $(seq 1 30); do
                        if pgrep -u "$BENCH_USER" -x kmines > /dev/null; then found=yes; break; fi
                        sleep 1
                    done
                    pkill -u "$BENCH_USER" -x kmines 2> /dev/null || true
                    vm_ack "$VM_REQUESTS" "$found"
                    ;;
                flathub-system)
                    if flathub_for_system && ! flathub_for_user; then vm_ack "$VM_REQUESTS" yes; else vm_ack "$VM_REQUESTS" no; fi
                    ;;
                rootcerts-up-to-date)
                    if dnf5 check-upgrade rootcerts > /dev/null 2>&1; then vm_ack "$VM_REQUESTS" yes; else vm_ack "$VM_REQUESTS" no; fi
                    ;;
                polkit-keep-one-hour)
                    echo "    $argument: not seen on the bench, a polkit rule stands for the password"
                    vm_ack "$VM_REQUESTS" none
                    ;;
                polkit-keep-off)
                    guest host-check polkit-keep polkit-keep-off
                    if [ "$(cat "$GUEST_OUT")" = yes ]; then vm_ack "$VM_REQUESTS" yes; else vm_ack "$VM_REQUESTS" no; fi
                    ;;
                *) bad "unknown host check: $argument"; vm_ack "$VM_REQUESTS" none ;;
            esac
            ;;
        WINDOWS)
            if [[ $argument =~ ^([0-9]{1,2})-([0-9]{1,2})$ ]]; then
                VM_MIN=${BASH_REMATCH[1]}
                VM_MAX=${BASH_REMATCH[2]}
            fi
            ;;
        LATE-PASSWORD)
            if [[ $argument =~ ^[1-9][0-9]{0,3}$ ]]; then VM_LATE=$argument; fi
            ;;
    esac
}

# The colours of the next runs, as tools/check.sh writes them
vm_color_scheme() {
    local scheme=/usr/share/color-schemes/$1.colors file
    [ -f "$scheme" ] || { bad "colour scheme $1 not found"; return; }
    for file in "$RUN_HOME/config/kdeglobals" "$RUN_HOME/home/.qttest/config/kdeglobals"; do
        cp "$scheme" "$file"
        printf '\n[KDE]\nCursorBlinkRate=0\n' >> "$file"
        chown "$BENCH_USER": "$file"
    done
}

# run_vm_script NAME: runs tools/tests/vm/NAME.qml as the host of the VM would,
# then judges it as run_script does, and compares the password windows with
# the number the scenario expects
run_vm_script() {
    local name=$1 rc=0 processed=0 total pid line windows
    vm_bench_setup
    LAST_LOG=$LOG_DIR/vm-$name.log
    rm -rf "$VM_ACK"
    as_user mkdir -p "$VM_ACK"
    : > "$WINDOW_DIR/windows.log"
    rm -f "$WINDOW_DIR"/answer-* "$WINDOW_DIR/kept" "$WINDOW_DIR/denied"
    chmod 666 "$WINDOW_DIR/windows.log"
    VM_REQUESTS=0 VM_SEEN=0 VM_HANDLED=0 VM_MIN='' VM_MAX='' VM_LATE='' VM_TYPED_AT=''
    as_user touch "$LAST_LOG"
    as_user env QML_XHR_ALLOW_FILE_READ=1 timeout "${SCRIPT_TIMEOUT:-1800}" dbus-run-session -- bash -c "$SESSION_SHELL" "$LAST_LOG" \
        "$PREFIX/bin/emporium" --test "$ROOT/tools/tests/vm/$name.qml" --backends packagekit-backend,flatpak-backend > "$LAST_LOG.session" 2>&1 &
    pid=$!
    while :; do
        total=$(wc -l < "$LAST_LOG")
        if [ "$total" -gt "$processed" ]; then
            mapfile -t lines < <(sed -n "$((processed + 1)),${total}p" "$LAST_LOG")
            processed=$total
            for line in "${lines[@]}"; do
                vm_line "$line"
            done
        fi
        vm_late_window
        kill -0 "$pid" 2> /dev/null || break
        sleep 0.5
    done
    wait "$pid" || rc=$?
    judge_script "vm/$name.qml" "$rc"
    windows=$(vm_windows)
    if [ -z "$VM_MIN" ]; then
        bad "the scenario did not say how many password windows it expects"
    elif [ "$windows" -ge "$VM_MIN" ] && [ "$windows" -le "$VM_MAX" ]; then
        good "password windows: $windows, expected $VM_MIN to $VM_MAX ($(cut -d' ' -f1 "$WINDOW_DIR/windows.log" | tr '\n' ' '))"
    else
        bad "password windows: $windows, expected $VM_MIN to $VM_MAX ($(cut -d' ' -f1 "$WINDOW_DIR/windows.log" | tr '\n' ' '))"
    fi
}

# The starting states, as tools/vm-acceptance-guest.sh prepares them in the VM
scenario_vm-pages-light() {
    rpm_installed kcolorchooser
    flathub_state none
    vm_color_scheme BreezeLight
    run_vm_script pages-light
}
scenario_vm-pages-dark() {
    rpm_installed kcolorchooser
    flathub_state none
    vm_color_scheme BreezeDark
    run_vm_script pages-dark
    vm_color_scheme BreezeLight
}
scenario_vm-updates-applet() {
    local pending=0
    flathub_state none
    # One update, always the same, as the scenario rpm-update
    mkdir -p "$(dirname "$DNF_OVERRIDE")"
    printf '[updates-x86_64]\nincludepkgs=rootcerts\n' > "$DNF_OVERRIDE"
    dnf5 check-upgrade rootcerts > /dev/null 2>&1 || pending=$?
    if [ "$pending" != 100 ]; then
        dnf5 downgrade -y rootcerts >> "$LOG_DIR/dnf.log" 2>&1 || true
        pending=0
        dnf5 check-upgrade rootcerts > /dev/null 2>&1 || pending=$?
    fi
    restart_packagekit
    if [ "$pending" != 100 ]; then
        bad "could not prepare the scenario: no update of rootcerts is pending (see $LOG_DIR/dnf.log)"
    else
        run_vm_script updates-applet
    fi
    rm -f "$DNF_OVERRIDE"
    restart_packagekit
}
scenario_vm-password-install-remove() {
    rpm_absent kmines
    flathub_state none
    run_vm_script password-install-remove
    expect_not "rpm says kmines is not installed" rpm -q kmines
}
scenario_vm-password-cancel() {
    rpm_absent kmines
    flathub_state none
    run_vm_script password-cancel
    expect_not "rpm says kmines is not installed" rpm -q kmines
}
scenario_vm-group-nonfree() {
    run_vm_script group-nonfree
}
# The answer of polkit 300 s old when the second click comes, without waiting:
# between the two clicks (the switch is on, SwitchWatch.qml waits 3 s), the
# answers kept by the helper are dropped and the password is 300 s older. The
# second click then opens a window, which is right (lot 17, point 4).
scenario_vm-group-nonfree-late() {
    VM_ON_LINE=vm_age_password
    run_vm_script group-nonfree
    VM_ON_LINE=
    if [ "$(vm_windows)" = 2 ]; then good "a window opened for each click"; else bad "windows for the two clicks, 300 s apart: $(vm_windows), expected 2"; fi
}
vm_age_password() {
    if [[ $1 =~ ^qml:\ vm:\ [0-9.]+\ switch\ ON,\ idle ]] && [ -s "$WINDOW_DIR/kept" ]; then
        rm -f "$WINDOW_DIR/kept"
        VM_TYPED_AT=$((VM_TYPED_AT - 300))
        echo "    the password is made 300 s older: polkit would ask again"
    fi
}
# The refresh Emporium does at its start lasts 30 s (a repository served
# slowly) and ends while the first picture is taken, with a new file in the
# AppStream catalog: Emporium loads its catalog and makes its lists again, as
# in the VM on 22 Dec., where packagekitd took 26 s to start (lot 17, point
# 5). The buttons of the Installed page are destroyed and made again.
VM_BENCH_CATALOG=/var/cache/swcatalog/xml/emporium-bench.xml
vm_rebuild_lists() {
    [ "$1" = installed-maximized ] || return 0
    if grep -a -q -F 'packagekitd: the refresh of the lists is over' "$LAST_LOG"; then
        bad "the refresh of the start was over before the picture: nothing makes the lists again"
        return 0
    fi
    printf '<?xml version="1.0" encoding="UTF-8"?>\n<components version="1.0" origin="emporium-bench"/>\n' > "$VM_BENCH_CATALOG"
    for _ in $(seq 1 180); do
        if grep -a -q -F 'The AppStream catalog of the system or of a Flatpak remote changed' "$LAST_LOG"; then
            # The lists are made again once the catalog is loaded
            sleep 3
            good "the lists were made again while the picture was taken"
            return 0
        fi
        sleep 0.5
    done
    bad "the lists were not made again while the picture was taken"
}
scenario_vm-maximized-remove() {
    rpm_installed kmines
    flathub_state none
    slow_repo_on
    forced_refresh none
    slow_repo_mode slow 30
    VM_ON_SHOT=vm_rebuild_lists
    run_vm_script maximized-remove
    VM_ON_SHOT=
    rm -f "$VM_BENCH_CATALOG"
    slow_repo_off
    expect_not "rpm says kmines is not installed" rpm -q kmines
}
scenario_vm-lot14-buttons() {
    rpm_installed kmines
    if flathub_beta_for_user; then user_flatpak remote-delete --force flathub-beta; fi
    flathub_state user
    user_flatpak update --appstream flathub >> "$LOG_DIR/flatpak.log" 2>&1 || bad "could not download the catalog of Flathub (see $LOG_DIR/flatpak.log)"
    run_vm_script lot14-buttons
}
scenario_vm-flathub-scope() {
    flathub_state none
    run_vm_script flathub-scope
    flathub_state none
}
scenario_vm-lot14-add-beta() {
    rpm_installed firefox
    rpm_absent gimp
    flathub_state none
    if flathub_beta_for_user; then user_flatpak remote-delete --force flathub-beta; fi
    run_vm_script lot14-add-beta
    expect '"flatpak remotes --user" lists flathub' flathub_for_user
    expect '"flatpak remotes --user" lists flathub-beta' flathub_beta_for_user
}
scenario_vm-lot14-source-menu() {
    # The state lot14-add-beta leaves, made by hand when it was not run just before
    rpm_installed firefox
    flathub_state user
    flathub_beta_for_user || user_flatpak remote-add flathub-beta "$FLATHUB_BETA"
    run_vm_script lot14-source-menu
    user_flatpak remote-delete --force flathub-beta || true
    flathub_state none
}
# The order of tools/vm-acceptance.sh (play_scenario), with the guest part of
# the tool. In the owner's VM (23 Dec.) its "start" erased what its "prepare"
# had kept, and the setting was never taken away.
scenario_vm-polkit-keep() {
    rpm_absent kmines
    rpm_absent klines
    flathub_state none
    # Its rule is in /etc/polkit-1: there before the guest looks at the start
    vm_bench_setup
    guest_bench_on
    guest prepare polkit-keep
    expect "the setting is on: $GUEST_KEEP_LINK" guest_keep_link
    guest start polkit-keep
    run_vm_script polkit-keep
    guest stop polkit-keep
    expect_not "the setting is taken away: no $GUEST_KEEP_LINK" guest_keep_link
    expect_not "nor $GUEST_KEEP_DIR" test -e "$GUEST_KEEP_DIR"
    guest_expect_reloads "3600 300 none"
    guest_bench_off
    expect "rpm says kmines is installed" rpm -q kmines
    expect "rpm says klines is installed" rpm -q klines
    rpm_absent klines
}
scenario_vm-polkit-keep-left() {
    local script
    rpm_absent kmines
    rpm_absent klines
    vm_bench_setup
    # No start of a scenario, whatever its name, erases what is kept
    guest_bench_on
    guest prepare polkit-keep
    for script in "$ROOT"/tools/tests/vm/*.qml; do
        script=$(basename "$script" .qml)
        # The parts the scenarios share begin with a capital: not scenarios
        if [[ $script =~ ^[a-z0-9-]+$ ]]; then guest start "$script"; fi
    done
    guest host-check polkit-keep polkit-keep-off
    expect "after the start of every scenario, the guest still takes the setting away" grep -q -x yes "$GUEST_OUT"
    guest_expect_reloads "3600 300 none"
    guest_bench_off
    # The setting is there, what was kept of the start is gone: the next
    # scenario takes it away all the same, and says so
    guest_bench_on
    guest prepare polkit-keep
    rm -rf "$ROOT"/build-vm-acceptance/polkit-keep*
    guest prepare lot14-source-menu
    expect "the guest says that the setting was left behind" grep -q '^WARNING: polkit' "$GUEST_OUT"
    expect_not "the setting left behind is taken away: no $GUEST_KEEP_LINK" guest_keep_link
    expect_not "nor $GUEST_KEEP_DIR" test -e "$GUEST_KEEP_DIR"
    guest_expect_reloads "3600 300 none"
    guest_bench_off
    # The file of someone else (the package emporium-polkit-keep) is left alone
    guest_bench_on
    mkdir -p "$(dirname "$GUEST_KEEP_LINK")"
    ln -sfn "$ROOT/packaging/rpm/polkit-keep/polkitd.conf" "$GUEST_KEEP_LINK"
    guest prepare lot14-source-menu
    expect "a link to another file is left alone" test "$(readlink "$GUEST_KEEP_LINK")" = "$ROOT/packaging/rpm/polkit-keep/polkitd.conf"
    guest_expect_reloads ""
    rm -f "$GUEST_KEEP_LINK"
    guest_bench_off
}

# --- Run ------------------------------------------------------------------------

# The package lists and the catalog of applications, before the first start
step "Refreshing the package lists (pkgcli refresh)"
# Without the proxy variables: pkgcli hands them to PackageKit, which wants a
# logind session for that ("setting the proxy failed: failed to get the
# session"); dnf has its own proxy setting.
# Up to three times: the first call starts packagekitd through D-Bus, which
# gives a service 25 seconds to start; on a busy runner of the CI that was
# not enough once ("Error calling StartServiceByName for
# org.freedesktop.PackageKit: Timeout was reached", lot 13, job "coverage").
refreshed=0
for attempt in 1 2 3; do
    if env -u http_proxy -u https_proxy -u ftp_proxy -u HTTP_PROXY -u HTTPS_PROXY -u FTP_PROXY -u no_proxy -u NO_PROXY \
        pkgcli refresh > "$LOG_DIR/pkgcli-refresh.log" 2>&1; then
        refreshed=1
        break
    fi
    echo "  pkgcli refresh failed (attempt $attempt of 3): $(tail -n 1 "$LOG_DIR/pkgcli-refresh.log")"
    sleep 10
done
[ "$refreshed" = 1 ] || { tail -n 5 "$LOG_DIR/pkgcli-refresh.log"; echo "pkgcli refresh failed" >&2; exit 1; }
appstreamcli status 2> /dev/null | grep -E 'Catalog XML|Summary|components' | sed 's/^/  /' || true

for CURRENT in "${WANTED[@]}"; do
    step "Scenario: $CURRENT"
    SCENARIO_OK=1
    started=$SECONDS
    "scenario_$CURRENT"
    if [ "$SCENARIO_OK" = 1 ]; then
        PASSED+=("$CURRENT")
        echo "  PASS ($((SECONDS - started)) s)"
    else
        FAILED+=("$CURRENT")
        echo "  FAIL ($((SECONDS - started)) s)"
    fi
done

step "Scenarios on the real backends: ${#PASSED[@]} passed, ${#FAILED[@]} failed"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    {
        echo "### Scenarios on the real backends: ${#PASSED[@]} passed, ${#FAILED[@]} failed"
        echo
        for name in "${PASSED[@]}"; do echo "- $name: pass"; done
        for name in "${FAILED[@]}"; do echo "- $name: **FAIL**"; done
    } >> "$GITHUB_STEP_SUMMARY"
fi
if [ "${#FAILED[@]}" -gt 0 ]; then
    printf '  failed: %s\n' "${FAILED[@]}"
    echo "Logs: $LOG_DIR"
    exit 1
fi
echo "All scenarios passed."
