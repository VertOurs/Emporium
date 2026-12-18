#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# Checks tools/vm-acceptance.sh without VirtualBox: a fake VBoxManage, put
# first in PATH from a temporary directory, plays the VM, its guest
# additions and the helper of the guest (tools/vm-acceptance-guest.sh), with
# one short scenario that asks for a picture, the password and a check of
# the host. Run by tools/check.sh; needs bash, tar, base64 and coreutils.
#
# Cases: a full run to the report and the archive, with no file holding the
# password; a password that leaks into a log (the file is deleted and the
# report says so); a short password (3 letters) inside a word of a log (the
# log is kept) and alone in a log (deleted); "id -u" that prints three lines
# the first time (the uid is read on the next try), or always the whole line
# of "id" (stopped, the output in the report); origin reachable from the VM
# only at the fourth try, and a first git fetch that fails (the tool waits,
# fetches again and goes on to the report), or never reachable (stopped
# before the fetch, the network of the VM in the report); the refusals (VM running,
# password file readable by others, AZERTY keyboard with a password that
# moves on it, a failed build); Ctrl-C during a scenario. Each case checks
# that the VM is powered off when it was started, and that no command
# outside the allowed ones was run (never "snapshot take", "delete", "edit",
# "export" or "modifyvm").
#
# Usage: tools/tests/vm-acceptance-mock.sh

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
FAILURES=0
# A password made of the letters that are at the same place on AZERTY
PASSWORD=nbvcxkjhgfdlp
SHA=0123456789abcdef0123456789abcdef01234567

fail() {
    printf '  FAIL: %s\n' "$*"
    FAILURES=$((FAILURES + 1))
}
pass() { printf '  ok: %s\n' "$*"; }

mkdir -p "$WORK/bin"
cat > "$WORK/bin/VBoxManage" << 'FAKE'
#!/usr/bin/env bash
# The fake VBoxManage of tools/tests/vm-acceptance-mock.sh. Its state is in
# $MOCK_STATE; every call is written to calls.log (the verbs only).
set -uo pipefail
state=$MOCK_STATE
printf '%s\n' "$*" | sed -E 's/--passwordfile [^ ]+/--passwordfile FILE/' >> "$state/calls.log"
png() { printf '%s' 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==' | base64 -d > "$1"; }

case $1 in
    showvminfo)
        [ "$2" = Mageia-kde ] || { echo "VBoxManage: error: Could not find a registered machine named '$2'" >&2; exit 1; }
        printf 'name="%s"\nVMState="%s"\n' "$2" "$(cat "$state/vmstate")"
        ;;
    snapshot)
        case $3 in
            list) printf 'SnapshotName="recette-base-1"\nSnapshotName-1="recette-base-2"\nCurrentSnapshotName="recette-base-2"\n' ;;
            restore) [ "$4" = recette-base-2 ] || exit 1; echo saved > "$state/vmstate" ;;
            *) echo "the mock does not know: $*" >&2; exit 2 ;;
        esac
        ;;
    startvm) echo running > "$state/vmstate" ;;
    controlvm)
        [ "$(cat "$state/vmstate")" = running ] || { echo "VBoxManage: error: Machine is not running" >&2; exit 1; }
        case $3 in
            screenshotpng) png "$4" ;;
            keyboardputfile)
                # What a person would see typed: the mock only says that the file was typed
                [ "$(stat -c %a "$4")" = 600 ] || exit 1
                echo typed >> "$state/keyboard.log"
                ;;
            keyboardputscancode) echo "scancode ${*:4}" >> "$state/keyboard.log" ;;
            poweroff) echo poweroff > "$state/vmstate" ;;
            *) echo "the mock does not know: $*" >&2; exit 2 ;;
        esac
        ;;
    guestcontrol)
        [ "$(cat "$state/vmstate")" = running ] || exit 1
        shift 3
        passwordfile=
        while [ $# -gt 0 ] && [ "$1" != -- ]; do
            case $1 in
                --passwordfile) passwordfile=$2; shift 2 ;;
                --username | --putenv | --timeout) shift 2 ;;
                *) shift ;;
            esac
        done
        shift
        # The guest checks the password as the user logs in
        [ "$(head -n 1 "$passwordfile")" = "$MOCK_PASSWORD" ] || { echo "authentication failed" >&2; exit 1; }
        guest() {
            local count
            case $1 in
                /bin/true) return 0 ;;
                /usr/bin/id)
                    count=$(($(cat "$state/id-calls" 2> /dev/null || echo 0) + 1))
                    echo "$count" > "$state/id-calls"
                    # MOCK_ID: thrice-first, the first output three times
                    # (one guess of the first run of 18 Dec.); whole, "id"
                    # without its "-u" (the other guess)
                    case ${MOCK_ID:-} in
                        thrice-first) if [ "$count" = 1 ]; then printf '1000\n1000\n1000\n'; else echo 1000; fi ;;
                        whole) echo "uid=1000(vertours) gid=1000(vertours) groupes=1000(vertours),10(wheel)" ;;
                        *) if [ "${2:-}" = -u ]; then echo 1000; else echo "uid=1000(vertours) gid=1000(vertours) groupes=1000(vertours)"; fi ;;
                    esac
                    ;;
                /usr/bin/getent) echo "vertours:x:1000:1000::/home/vertours:/bin/bash" ;;
                /usr/bin/sudo | /usr/bin/pgrep) return 0 ;;
                /usr/bin/loginctl)
                    # show-user|show-session NAME --property=P... [--value]
                    local argument value=0 property answer properties=()
                    for argument in "${@:4}"; do
                        case $argument in
                            --property=*) properties+=("${argument#--property=}") ;;
                            --value) value=1 ;;
                        esac
                    done
                    for property in "${properties[@]}"; do
                        case $2/$property in
                            show-user/Display) answer=c2 ;;
                            show-session/Type) answer=wayland ;;
                            show-session/Active) answer=yes ;;
                            *) echo "the mock does not know: loginctl ${*:2}" >&2; return 1 ;;
                        esac
                        if [ "$value" = 1 ]; then echo "$answer"; else echo "$property=$answer"; fi
                    done
                    ;;
                /usr/bin/kreadconfig6) echo "${MOCK_LAYOUT:-fr}" ;;
                /usr/bin/env)
                    # env NAME=VALUE... PROGRAM ARGUMENT...
                    shift
                    while [ $# -gt 0 ] && [[ $1 == *=* ]]; do shift; done
                    guest "$@"
                    ;;
                /usr/bin/git)
                    case $4 in
                        log) echo "$MOCK_SHA test: the commit of the mock" ;;
                        ls-remote)
                            # MOCK_NETWORK: how many tries fail before origin
                            # answers, or "never"
                            count=$(($(cat "$state/ls-remote-calls" 2> /dev/null || echo 0) + 1))
                            echo "$count" > "$state/ls-remote-calls"
                            if [ "${MOCK_NETWORK:-0}" = never ] || [ "$count" -le "${MOCK_NETWORK:-0}" ]; then
                                echo "fatal: unable to access 'https://github.com/VertOurs/Emporium.git/': Could not resolve host: github.com" >&2
                                return 128
                            fi
                            if [ "$5" = --heads ]; then printf '%s\trefs/heads/%s\n' "$MOCK_SHA" "$7"; else printf '%s\tHEAD\n' "$MOCK_SHA"; fi
                            ;;
                        fetch)
                            # MOCK_FETCH_FAILS: how many tries of git fetch fail first
                            count=$(($(cat "$state/fetch-calls" 2> /dev/null || echo 0) + 1))
                            echo "$count" > "$state/fetch-calls"
                            if [ "$count" -le "${MOCK_FETCH_FAILS:-0}" ]; then
                                echo "fatal: unable to access 'https://github.com/VertOurs/Emporium.git/': Failed to connect to github.com port 443 after 20 ms: Could not connect to server" >&2
                                return 128
                            fi
                            ;;
                        *) return 0 ;;
                    esac
                    ;;
                # The network of a VM whose link is down: no IPv4 address, no route
                /usr/sbin/ip)
                    case "${*:2}" in
                        "-4 -br addr") printf 'lo               UNKNOWN        127.0.0.1/8 \n' ;;
                        "-4 route") ;;
                        *) echo "the mock does not know: ip ${*:2}" >&2; return 1 ;;
                    esac
                    ;;
                /bin/cat)
                    [ "$2" = /etc/resolv.conf ] || return 1
                    printf '# Generated by dhcpcd\n# /etc/resolv.conf.head can replace this line\n'
                    ;;
                /bin/bash) shift 2; helper "$@" ;;
                *) echo "the mock does not know the program $1" >&2; return 1 ;;
            esac
        }
        # The scenario of the mock: each line is given once the answer it waits for is there
        scenario_lines() {
            printf '%s\n' "0|qml: vm: WINDOWS: 1-1" "0|qml: vm: JUDGE: a point <judged> by a person" "0|qml: vm: SHOT: first" \
                "1|qml: vm: PASSWORD: type" "2|qml: vm: HOST: kmines-running" "3|qml: vm: ok: the answers came"
            if [ "${MOCK_LEAK:-0}" = 1 ]; then printf '%s\n' "3|qml: vm: the search field says: $MOCK_PASSWORD"; fi
            if [ "${MOCK_LEAK:-0}" = word ]; then printf '%s\n' "3|qml: vm: a longer word of the log: un${MOCK_PASSWORD}ed"; fi
            if [ "${MOCK_HANG:-0}" = 1 ]; then printf '%s\n' "99|never"; fi
            printf '%s\n' "3|qml: vm: RESULT: PASS (1 checks)"
        }
        helper() {
            local dir=$state/scenario-${2:-none}
            case $1 in
                version) echo "emporium-vm-acceptance-guest 1" ;;
                status) printf 'sudo: yes\nsession: 2 wayland active=yes\nemitted_finished: 0\n' ;;
                build) [ "${MOCK_BUILD_FAIL:-0}" = 0 ] || { echo "ninja: build stopped"; return 1; }; echo "build: OK" ;;
                show) echo "the log of the build" ;;
                state) echo "state: ready" ;;
                prepare) echo "prepared: $2" ;;
                start) rm -rf "$dir"; mkdir -p "$dir/ack"; echo "started: $2" ;;
                poll)
                    local released=0 total=0 windows=0 line gate text
                    : > "$dir/log"
                    while IFS= read -r line; do
                        gate=${line%%|*}
                        text=${line#*|}
                        total=$((total + 1))
                        if [ "$gate" = 0 ] || [ -f "$dir/ack/$gate" ]; then
                            printf '%s\n' "$text" >> "$dir/log"
                            released=$((released + 1))
                            [[ $text != *"PASSWORD:"* ]] || windows=$((windows + 1))
                            # A window that the scenario does not ask for
                            if [ "${MOCK_UNASKED:-0}" = 1 ] && [[ $text == *"SHOT: first"* ]]; then windows=$((windows + 1)); fi
                        else
                            break
                        fi
                    done < <(scenario_lines)
                    if [ "$released" = "$total" ]; then echo "STATE ended 0 $windows"; else echo "STATE running - $windows"; fi
                    tail -c +"$(($3 + 1))" "$dir/log"
                    ;;
                ack) echo "$4" > "$dir/ack/$3"; echo "answered $3: $4" ;;
                host-check) [ "$3" = kmines-stop ] && echo stopped || echo "yes (after 1 s)" ;;
                stop) echo "stopped: $2" ;;
                after)
                    printf '== password windows\norg.freedesktop.packagekit.package-install\n== polkitd since the start of the scenario\n'
                    printf 'Operator of unix-session:2 successfully authenticated as unix-user:vertours to gain TEMPORARY authorization\n'
                    printf '== packagekitd: assertion emitted_finished since the start of the boot\n0\n== crashes since the start of the scenario (coredumpctl)\nNo coredumps found.\n'
                    ;;
                theme) echo "colour scheme: restored" ;;
                *) echo "the mock does not know the command $1 of the helper" >&2; return 1 ;;
            esac
        }
        rc=0
        guest "$@" || rc=$?
        # Guest codes 1 to 93 come back as 33 to 125, 94 and above as 126
        if [ "$rc" -ge 94 ]; then exit 126; elif [ "$rc" != 0 ]; then exit $((rc + 32)); fi
        ;;
    *) echo "the mock does not know: $*" >&2; exit 2 ;;
esac
FAKE
chmod +x "$WORK/bin/VBoxManage"

# run CASE [VARIABLE=value...] -- [OPTIONS...]: one run of the script, in a state of its own.
# REF_ARGS: what to test (default: --commit SHA)
REF_ARGS=()
run() {
    local case=$1
    shift
    CASE_DIR=$WORK/$case
    mkdir -p "$CASE_DIR/state" "$CASE_DIR/out"
    echo "${VMSTATE:-poweroff}" > "$CASE_DIR/state/vmstate"
    : > "$CASE_DIR/state/calls.log"
    : > "$CASE_DIR/state/keyboard.log"
    local environment=()
    while [ "$1" != -- ]; do
        environment+=("$1")
        shift
    done
    shift
    RC=0
    local reference=(--commit "$SHA")
    [ "${#REF_ARGS[@]}" = 0 ] || reference=("${REF_ARGS[@]}")
    env PATH="$WORK/bin:$PATH" MOCK_STATE="$CASE_DIR/state" MOCK_PASSWORD="${MOCK_PASSWORD:-$PASSWORD}" MOCK_SHA="$SHA" \
        EMPORIUM_VM_POLL_SECONDS=0.05 EMPORIUM_VM_SHOT_PAUSE=0 EMPORIUM_VM_WINDOW_PAUSE=0 EMPORIUM_VM_WINDOW_WAIT=40 \
        EMPORIUM_VM_NETWORK_POLL=0.05 EMPORIUM_VM_FETCH_PAUSE=0 \
        "${environment[@]}" "$ROOT/tools/vm-acceptance.sh" "${reference[@]}" --password-file "${PASSWORD_FILE:-$WORK/password}" \
        --out "$CASE_DIR/out" "$@" > "$CASE_DIR/output.txt" 2>&1 || RC=$?
}
# Checks common to every case. LEAK_PASSWORD and LEAK_OPTIONS: the password
# of the case and how the script searches it (-w for a short one)
LEAK_PASSWORD=$PASSWORD
LEAK_OPTIONS=-F
common() {
    if grep -q -E '^snapshot [^ ]+ (take|delete|edit)|^export|^modifyvm|^unregistervm|^clonevm' "$CASE_DIR/state/calls.log"; then
        fail "a command that is not allowed was run: $(grep -E 'take|delete|edit|export|modifyvm|unregistervm|clonevm' "$CASE_DIR/state/calls.log" | head -n 1)"
    else
        pass "only the allowed commands of VBoxManage were run"
    fi
    if grep -q '^startvm' "$CASE_DIR/state/calls.log"; then
        if [ "$(cat "$CASE_DIR/state/vmstate")" = poweroff ]; then pass "the VM was powered off at the end"; else fail "the VM is left $(cat "$CASE_DIR/state/vmstate")"; fi
    fi
    # shellcheck disable=SC2086  # one or two options
    if grep -r -l $LEAK_OPTIONS -- "$LEAK_PASSWORD" "$CASE_DIR/out" "$CASE_DIR/output.txt" > /dev/null 2>&1; then
        # shellcheck disable=SC2086
        fail "a file written holds the password: $(grep -r -l $LEAK_OPTIONS -- "$LEAK_PASSWORD" "$CASE_DIR/out" "$CASE_DIR/output.txt" | head -n 3 | tr '\n' ' ')"
    else
        pass "no file written holds the password"
    fi
    local archive
    for archive in "$CASE_DIR"/out/*.tar.gz; do
        [ -f "$archive" ] || continue
        mkdir -p "$CASE_DIR/unpacked"
        tar -xzf "$archive" -C "$CASE_DIR/unpacked"
        # shellcheck disable=SC2086
        if grep -r -q $LEAK_OPTIONS -- "$LEAK_PASSWORD" "$CASE_DIR/unpacked"; then fail "the archive holds the password"; else pass "the archive does not hold the password"; fi
    done
}
report_of() { find "$CASE_DIR/out" -name rapport.html | head -n 1; }

(umask 077; printf '%s\n' "$PASSWORD" > "$WORK/password")

echo "==> A full run of two scenarios"
run full -- pages-light password-cancel
common
if [ "$RC" = 0 ]; then pass "exit code 0"; else fail "exit code $RC"; tail -n 20 "$CASE_DIR/output.txt"; fi
report=$(report_of)
if [ -n "$report" ]; then
    pass "the report is written"
    if grep -q "Avant de partager : vérifier qu'aucune capture ne montre de compte" "$report"; then pass "it starts with the warning about accounts"; else fail "no warning about accounts"; fi
    if grep -q -E 'data:image/(png|jpeg);base64,' "$report"; then pass "the pictures are in the report"; else fail "no picture in the report"; fi
    if grep -q 'a point &lt;judged&gt; by a person' "$report"; then pass "the text of the log is escaped"; else fail "the text of the log is not escaped"; fi
    if [ "$(grep -c 'à juger sur la capture' "$report")" -ge 2 ]; then pass "a point to judge says so"; else fail "no verdict \"à juger sur la capture\""; fi
    if grep -q "$SHA" "$report"; then pass "the report names the commit"; else fail "the report does not name the commit"; fi
    if grep -q '1 ouverte(s) (attendu : 1-1), 1 validée(s)' "$report"; then pass "the password windows are counted"; else fail "the password windows are not counted as expected"; fi
    if grep -q 'Mot de passe cherché dans les fichiers écrits et dans ce rapport : partout, même au milieu' "$report"; then pass "the report says how the password was searched (everywhere)"; else fail "the report does not say how the password was searched"; fi
else
    fail "no report"
fi
if [ "$(grep -c '^typed$' "$CASE_DIR/state/keyboard.log")" = 2 ]; then pass "the password was typed once per scenario, and only then"; else fail "keyboard: $(tr '\n' ' ' < "$CASE_DIR/state/keyboard.log")"; fi
if grep -q 'scancode 1c' "$CASE_DIR/state/keyboard.log"; then fail "Enter was pressed although the file ends with a line feed"; else pass "no Enter added: the line feed of the file is the Enter"; fi
if ls "$CASE_DIR"/out/*.tar.gz > /dev/null 2>&1; then pass "the archive is written"; else fail "no archive"; fi
listing=$(tar -tzf "$CASE_DIR"/out/*.tar.gz)
if grep -q 'rapport.html$' <<< "$listing" && grep -q 'emporium.log$' <<< "$listing" && ! grep -q '\.png$' <<< "$listing"; then
    pass "the archive holds the report and the logs, not the PNG files"
else
    fail "the archive holds: $(tr '\n' ' ' <<< "$listing" | cut -c 1-300)"
fi

echo "==> A password that leaks into a log"
run leak MOCK_LEAK=1 -- pages-light
common
report=$(report_of)
if grep -q 'Fichiers supprimés, ils contenaient le mot de passe' "$report"; then pass "the report says that a file held the password and was deleted"; else fail "the report does not say that a file was deleted"; fi
if [ ! -f "$(dirname "$report")/01-pages-light/emporium.log" ]; then pass "the log that held it is deleted"; else fail "the log that held it is still there"; fi

echo "==> A password window that the scenario did not ask for"
run unasked MOCK_UNASKED=1 EMPORIUM_VM_UNEXPECTED_WAIT=1 -- pages-light
common
report=$(report_of)
if grep -q 'scancode 01 81' "$CASE_DIR/state/keyboard.log"; then pass "it was closed with Escape"; else fail "Escape was not pressed: $(tr '\n' ' ' < "$CASE_DIR/state/keyboard.log")"; fi
if grep -q -E 'a password window (that the scenario did not ask for|was still open when Emporium ended)' "$report"; then pass "the report says so"; else fail "the report does not say so"; fi
if grep -q 'id="pages-light">pages-light : KO' "$report"; then pass "the scenario is KO"; else fail "the scenario is not KO"; fi

echo "==> A short password (3 letters) inside a word of a log, then alone"
(umask 077; printf '%s\n' kfj > "$WORK/password-short")
LEAK_PASSWORD=kfj
LEAK_OPTIONS='-w -F'
MOCK_PASSWORD=kfj PASSWORD_FILE=$WORK/password-short run short-word MOCK_LEAK=word -- pages-light
common
if [ "$RC" = 0 ]; then pass "exit code 0"; else fail "exit code $RC"; fi
report=$(report_of)
log=$(dirname "$report")/01-pages-light/emporium.log
if [ -f "$log" ] && grep -q 'unkfjed' "$log"; then pass "the log that holds it inside a word is kept"; else fail "the log that holds it inside a word is deleted"; fi
if grep -q 'Fichiers supprimés' "$report"; then fail "the report says that a file was deleted"; else pass "no file was deleted"; fi
if grep -q 'Mot de passe cherché dans les fichiers écrits et dans ce rapport : comme mot entier' "$report"; then pass "the report says how the password was searched (a whole word)"; else fail "the report does not say that it searched a whole word"; fi
if ls "$CASE_DIR"/out/*.tar.gz > /dev/null 2>&1; then pass "the archive is written"; else fail "no archive"; fi
MOCK_PASSWORD=kfj PASSWORD_FILE=$WORK/password-short run short-alone MOCK_LEAK=1 -- pages-light
common
report=$(report_of)
if [ ! -f "$(dirname "$report")/01-pages-light/emporium.log" ]; then pass "the log that holds it alone is deleted"; else fail "the log that holds it alone is kept"; fi
if grep -q 'Fichiers supprimés, ils contenaient le mot de passe' "$report"; then pass "the report says so"; else fail "the report does not say that a file was deleted"; fi
LEAK_PASSWORD=$PASSWORD
LEAK_OPTIONS=-F

echo "==> id -u prints three lines the first time"
run id-thrice MOCK_ID=thrice-first -- pages-light
common
events=$(find "$CASE_DIR/out" -name events.txt | head -n 1)
if [ "$RC" = 0 ] && [ -n "$(report_of)" ]; then pass "it goes on to the report (exit code 0)"; else fail "exit code $RC"; tail -n 20 "$CASE_DIR/output.txt"; fi
if grep -q -F 'id -u, try 1: code 0, output "1000\n1000\n1000\n" (15 bytes)' "$events"; then pass "events.txt has the raw output of the first try, escaped"; else fail "events.txt does not have the raw output of the first try"; fi
if grep -q -F 'uid 1000 (the same in getent passwd)' "$events"; then pass "the uid read is 1000"; else fail "the uid read is not 1000: $(grep -m 1 '^.* uid ' "$events")"; fi
if grep -q 'XDG_RUNTIME_DIR=/run/user/1000 ' "$CASE_DIR/state/calls.log" && ! grep -q '100010001000' "$CASE_DIR/state/calls.log"; then
    pass "the commands of the session are given /run/user/1000"
else
    fail "the environment given to the VM is not the one of uid 1000"
fi

echo "==> id -u always prints the whole line of id"
run id-whole MOCK_ID=whole -- pages-light
common
report=$(report_of)
events=$(find "$CASE_DIR/out" -name events.txt | head -n 1)
if [ "$RC" != 0 ] && grep -q 'the uid of vertours could not be read in the VM (5 tries)' "$CASE_DIR/output.txt"; then pass "stopped: the uid could not be read"; else fail "not stopped (code $RC)"; fi
if [ "$(grep -c '^[0-9:]* id -u, try [1-5]: code 0, output "uid=1000(vertours) gid=1000' "$events")" = 5 ]; then pass "events.txt has the raw output of the 5 tries"; else fail "events.txt does not have the 5 tries"; fi
if grep -q -F 'id -u printed &quot;uid=1000(vertours) gid=1000(vertours) groupes=1000(vertours),10(wheel)\n&quot;' "$report"; then pass "the report has the raw output"; else fail "the report does not have the raw output"; fi
if grep -q -E 'build|git' "$CASE_DIR/state/calls.log"; then fail "it went on after the uid"; else pass "nothing was checked out or built"; fi

echo "==> Origin reachable from the VM only at the fourth try, and a first git fetch that fails"
REF_ARGS=(--branch claude/vm-acceptance)
run network-late MOCK_NETWORK=3 MOCK_FETCH_FAILS=1 -- pages-light
REF_ARGS=()
common
events=$(find "$CASE_DIR/out" -name events.txt | head -n 1)
if [ "$RC" = 0 ] && [ -n "$(report_of)" ]; then pass "it goes on to the report (exit code 0)"; else fail "exit code $RC"; tail -n 20 "$CASE_DIR/output.txt"; fi
if [ "$(grep -c 'ls-remote --heads origin claude/vm-acceptance$' "$CASE_DIR/state/calls.log")" = 4 ]; then
    pass "origin was tried 4 times, with the branch"
else
    fail "tries of origin: $(grep -c 'ls-remote' "$CASE_DIR/state/calls.log")"
fi
if grep -q 'GIT_TERMINAL_PROMPT=0 /usr/bin/git -C /home/vertours/Emporium ls-remote' "$CASE_DIR/state/calls.log"; then pass "git never prompts for a password"; else fail "git ls-remote is not run with GIT_TERMINAL_PROMPT=0"; fi
# The 3 failed tries are less than 15 s apart: one line
if [ "$(grep -c 'network: origin not reachable yet' "$events")" = 1 ]; then pass "one line for the failed tries of the same 15 s"; else fail "lines for the failed tries: $(grep -c 'network: origin not reachable yet' "$events")"; fi
if grep -q -E 'network: origin not reachable yet after [0-9]+ s \(try 1\): code 94, output "" \(0 bytes\), error output "fatal: unable to access' "$events"; then pass "the line of a failed try has the error of git, escaped"; else fail "no error of git in the line of the failed try"; fi
if grep -q -E 'network: GitHub reachable after [0-9]+ s \(try 4\)' "$events"; then pass "events.txt says when GitHub was reached"; else fail "events.txt does not say when GitHub was reached"; fi
if grep -q -F 'git fetch origin claude/vm-acceptance, try 1 of 3: code 94' "$events"; then pass "the failed git fetch is in events.txt"; else fail "the failed git fetch is not in events.txt"; fi
if [ "$(grep -c ' fetch --quiet origin claude/vm-acceptance$' "$CASE_DIR/state/calls.log")" = 2 ]; then pass "git fetch was tried again once"; else fail "tries of git fetch: $(grep -c ' fetch ' "$CASE_DIR/state/calls.log")"; fi
# The line numbers in calls.log of the last try of origin and of the first git fetch
last_probe=$(grep -n 'ls-remote' "$CASE_DIR/state/calls.log" | tail -n 1 | cut -d : -f 1 || true)
first_fetch=$(grep -n -m 1 ' fetch ' "$CASE_DIR/state/calls.log" | cut -d : -f 1 || true)
if [ -n "$last_probe" ] && [ -n "$first_fetch" ] && [ "$last_probe" -lt "$first_fetch" ]; then pass "git fetch only after origin answered"; else fail "git fetch before origin answered"; fi

echo "==> Origin never reachable from the VM"
run network-never MOCK_NETWORK=never EMPORIUM_VM_NETWORK_TIMEOUT=2 -- pages-light
common
report=$(report_of)
events=$(find "$CASE_DIR/out" -name events.txt | head -n 1)
if [ "$RC" != 0 ] && grep -q 'STOPPED during "Waiting for the network of the VM": origin (GitHub) is not reachable from the VM after' "$CASE_DIR/output.txt"; then
    pass "stopped: origin not reachable"
else
    fail "not stopped at the network (code $RC)"
fi
if grep -q 'EMPORIUM_VM_NETWORK_TIMEOUT=600' "$CASE_DIR/output.txt" && grep -q 'an IPv4 address and a default route' "$CASE_DIR/output.txt"; then pass "the advice says what to check"; else fail "no advice"; fi
if grep -q -E ' fetch |build' "$CASE_DIR/state/calls.log"; then fail "it went on after the network"; else pass "nothing was fetched or built"; fi
if [ "$(grep -c 'ls-remote origin HEAD$' "$CASE_DIR/state/calls.log")" -ge 2 ]; then pass "origin was tried more than once, with HEAD"; else fail "tries of origin: $(grep -c 'ls-remote' "$CASE_DIR/state/calls.log")"; fi
if [ "$(grep -c 'network: origin not reachable yet' "$events")" = 1 ]; then pass "one line for the failed tries of the same 15 s"; else fail "lines for the failed tries: $(grep -c 'network: origin not reachable yet' "$events")"; fi
if [ -n "$report" ] && grep -q 'Arrêté pendant « Waiting for the network of the VM »' "$report"; then pass "the report says where it stopped"; else fail "the report does not say where it stopped"; fi
if grep -q -F 'ip -4 -br addr: output &quot;lo               UNKNOWN        127.0.0.1/8 \n&quot; (45 bytes); ip -4 route: output &quot;&quot; (0 bytes); /etc/resolv.conf: output &quot;# Generated by dhcpcd\n' "$report"; then
    pass "the report has the network of the VM, escaped"
else
    fail "the report does not have the network of the VM"
fi

echo "==> The VM is running"
VMSTATE=running run running -- pages-light
common
if [ "$RC" != 0 ] && grep -q 'not powered off' "$CASE_DIR/output.txt"; then pass "refused: $(grep -m 1 STOPPED "$CASE_DIR/output.txt")"; else fail "not refused (code $RC)"; fi
if grep -q 'restore' "$CASE_DIR/state/calls.log"; then fail "the snapshot was restored"; else pass "nothing was restored"; fi
if grep -q 'poweroff' "$CASE_DIR/state/calls.log"; then fail "the running VM was powered off"; else pass "the running VM was left alone"; fi

echo "==> A password file the others can read"
cp "$WORK/password" "$WORK/password-open"
chmod 644 "$WORK/password-open"
PASSWORD_FILE=$WORK/password-open run open -- pages-light
common
if [ "$RC" != 0 ] && grep -q 'can be read by others' "$CASE_DIR/output.txt"; then pass "refused: chmod 600 asked"; else fail "not refused (code $RC)"; fi
if grep -q 'restore' "$CASE_DIR/state/calls.log"; then fail "the snapshot was restored"; else pass "nothing was restored"; fi

echo "==> AZERTY and a password with a, q, z, w, m or a digit"
(umask 077; printf '%s\n' "azerty12" > "$WORK/password-azerty")
MOCK_PASSWORD=azerty12 PASSWORD_FILE=$WORK/password-azerty run azerty -- pages-light
common
if [ "$RC" != 0 ] && grep -q 'the keyboard of the VM is "fr"' "$CASE_DIR/output.txt"; then pass "stopped at the keyboard, with the letters to use"; else fail "not stopped (code $RC)"; fi
if grep -q 'b c d e f g h i j k l n o p r s t u v x y' "$CASE_DIR/output.txt"; then pass "the advice lists the letters"; else fail "no list of letters"; fi
if grep -q 'build' "$CASE_DIR/state/calls.log"; then fail "the build was started"; else pass "nothing was built"; fi
MOCK_PASSWORD=azerty12 PASSWORD_FILE=$WORK/password-azerty run qwerty MOCK_LAYOUT=us -- pages-light
if [ "$RC" = 0 ]; then pass "the same password on a US keyboard is accepted"; else fail "refused on a US keyboard (code $RC)"; fi

echo "==> The build fails"
run build MOCK_BUILD_FAIL=1 -- pages-light
common
if [ "$RC" != 0 ] && grep -q 'the build failed in the VM' "$CASE_DIR/output.txt"; then pass "stopped: the build failed"; else fail "not stopped (code $RC)"; fi
report=$(report_of)
if grep -q 'Arrêté pendant « Building' "$report"; then pass "the report says where it stopped"; else fail "the report does not say where it stopped"; fi

echo "==> Ctrl-C during a scenario"
CASE_DIR=$WORK/interrupt
set -m
( run interrupt MOCK_HANG=1 EMPORIUM_VM_SCENARIO_TIMEOUT=600 -- pages-light; echo "$RC" > "$WORK/interrupt-rc" ) &
group=$!
set +m
for _ in $(seq 1 100); do
    grep -q 'Scenario pages-light' "$WORK/interrupt/output.txt" 2> /dev/null && break
    sleep 0.1
done
sleep 1
kill -INT -- -"$group" 2> /dev/null || true
wait "$group" 2> /dev/null || true
common
if [ "$(cat "$WORK/interrupt-rc" 2> /dev/null)" = 130 ]; then pass "exit code 130"; else fail "exit code $(cat "$WORK/interrupt-rc" 2> /dev/null)"; fi
report=$(report_of)
if grep -q 'interrupted (Ctrl-C)' "$report"; then pass "the report says it was interrupted"; else fail "the report does not say it was interrupted"; fi

echo
if [ "$FAILURES" = 0 ]; then
    echo "VM acceptance tool against a fake VBoxManage: all cases passed"
else
    echo "VM acceptance tool against a fake VBoxManage: $FAILURES check(s) failed"
    exit 1
fi
