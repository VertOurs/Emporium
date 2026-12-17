#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# The acceptance test of a version of Emporium in the owner's Mageia 10 VM
# (VirtualBox), in the real Plasma session, with the real password window.
# Run on the computer that hosts the VM. It
#   1. checks VBoxManage, the VM (powered off, saved or aborted: never
#      running), the snapshot, the password file and later the keyboard,
#   2. restores the snapshot and starts the VM in a window,
#   3. waits for the guest additions, the Plasma session and its polkit agent,
#   4. checks out the commit in the VM, builds it (tools/build-mageia.sh
#      build) and sets the starting state through sudo -n,
#   5. runs each scenario of tools/tests/vm/ (Emporium started by
#      systemd-run --user, so that polkit shows its window in the session),
#      takes the pictures, types the password or presses Escape when the
#      scenario asks, and checks the system after each scenario,
#   6. powers the VM off, on an error and on Ctrl-C too, then writes one HTML
#      report in French (the pictures in it, as JPEG when ImageMagick is
#      there) and an archive of the report and the logs, to hand over.
# It never takes, deletes or edits a snapshot, never exports, never changes
# the settings of the VM: "snapshot restore" of the snapshot given is all it
# changes, and restoring drops the current state of the VM.
#
# Usage: tools/vm-acceptance.sh [OPTIONS] [SCENARIO...]
#   --vm NAME             the VM (default: Mageia-kde)
#   --snapshot NAME       the snapshot to restore (default: recette-base-2)
#   --commit SHA          the commit to test (default: HEAD of this tree)
#   --branch NAME         or the last commit of this branch of origin
#   --password-file FILE  the password of the user of the VM, one line, not
#                         readable by the group or the others (default:
#                         ~/.config/emporium-vm-acceptance/password)
#   --user NAME           the user of the VM (default: vertours)
#   --tree PATH           the clone of Emporium in the VM (default: ~/Emporium of that user)
#   --out DIR             where the reports go (default: ~/emporium-vm-acceptance)
#   --keep-running        leave the VM running at the end (and on an error)
#   --list                list the scenarios
#   SCENARIO...           only these, in this order (default: all, see --list)
#
# What the snapshot needs (once, by hand, then a new snapshot):
#   - the guest additions of VirtualBox, running;
#   - automatic login of the user into Plasma (or a snapshot taken with the
#     session open: both work);
#   - sudo without a password for that user, in a file of /etc/sudoers.d,
#     for instance /etc/sudoers.d/90-recette, made with visudo -f, holding
#     "vertours ALL=(ALL) NOPASSWD: ALL" (a VM for tests only);
#   - Emporium cloned in ~/Emporium, its dependencies installed
#     (tools/build-mageia.sh deps) and the network on;
#   - with a keyboard that is not "us" (AZERTY), a password made only of the
#     letters that are at the same place on both: b c d e f g h i j k l n o p
#     r s t u v x y (VBoxManage types with the keys of a US keyboard).
#
# First run (on the computer of the VM, in this tree):
#   mkdir -p ~/.config/emporium-vm-acceptance
#   (umask 077; printf '%s\n' 'the-password' > ~/.config/emporium-vm-acceptance/password)
#   tools/vm-acceptance.sh --branch claude/vm-acceptance
# Duration, estimated and not measured yet: about an hour (the build in the
# VM, then the scenarios). Do not use the keyboard or the mouse of the VM
# while it runs: what is typed goes to the window that has the focus.
#
# What stays manual: the file chooser of "Choose a File…", a real click of
# the mouse (VBoxManage has no command for the mouse; the scenarios press
# the buttons from inside the program), and the look of every picture,
# judged by a person in the report.
#
# Environment (for tuning; the defaults are the ones of a real run):
#   EMPORIUM_VM_VBOXMANAGE        the VBoxManage program (default: VBoxManage)
#   EMPORIUM_VM_POLL_SECONDS      how often the log of a scenario is read (1)
#   EMPORIUM_VM_SHOT_PAUSE        pause before a picture, in seconds (0.8)
#   EMPORIUM_VM_WINDOW_PAUSE      pause between the password window and its
#                                 picture, while it is drawn (1.5)
#   EMPORIUM_VM_WINDOW_WAIT       how long a password window is waited for (90)
#   EMPORIUM_VM_UNEXPECTED_WAIT   how long a password window that no scenario
#                                 asked for stays open before Escape (20)
#   EMPORIUM_VM_SCENARIO_TIMEOUT  how long a scenario may last (1800)
#   EMPORIUM_VM_BOOT_TIMEOUT      how long the start of the VM may last (300)

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
VBOXMANAGE=${EMPORIUM_VM_VBOXMANAGE:-VBoxManage}
POLL=${EMPORIUM_VM_POLL_SECONDS:-1}
SHOT_PAUSE=${EMPORIUM_VM_SHOT_PAUSE:-0.8}
WINDOW_PAUSE=${EMPORIUM_VM_WINDOW_PAUSE:-1.5}
WINDOW_WAIT=${EMPORIUM_VM_WINDOW_WAIT:-90}
UNEXPECTED_WAIT=${EMPORIUM_VM_UNEXPECTED_WAIT:-20}
SCENARIO_TIMEOUT=${EMPORIUM_VM_SCENARIO_TIMEOUT:-1800}
BOOT_TIMEOUT=${EMPORIUM_VM_BOOT_TIMEOUT:-300}
PROTOCOL=1

VM=Mageia-kde
SNAPSHOT=recette-base-2
COMMIT=
BRANCH=
PASSWORD_FILE=$HOME/.config/emporium-vm-acceptance/password
GUEST_USER=vertours
GUEST_TREE=
OUT=$HOME/emporium-vm-acceptance
KEEP=0

# The order of a full run: the pages first (they change nothing), the
# update while it is pending, then the gestures that install and remove,
# Flathub last (its catalog is long to download)
SCENARIOS=(pages-light pages-dark updates-applet password-install-remove password-cancel
    group-nonfree maximized-remove lot14-buttons flathub-scope lot14-add-beta lot14-source-menu)
# The points of the report: title, then the scenarios that stand for it
POINTS=(
    "Geste 1 : installer un RPM (KMines), puis le supprimer : fenêtres de mot de passe|password-install-remove"
    "Geste 2 : Annuler d'Emporium grisé pendant la fenêtre de mot de passe, puis « Annuler » de la fenêtre|password-cancel"
    "Geste 3 : « Logiciels non libres et codecs » : une fenêtre pour les quatre dépôts|group-nonfree"
    "Geste 4 : Flathub « Pour moi seulement » sans fenêtre, puis « Pour tout l'ordinateur » avec une fenêtre|flathub-scope"
    "Geste 5 : Découvrir, une fiche, Installé, Sources, À propos, en Breeze puis en Breeze sombre|pages-light pages-dark"
    "Geste 6 : fenêtre maximisée pendant une suppression, puis onglets en haut|maximized-remove"
    "Geste 7 : l'applet de mises à jour de Mageia et l'onglet Mises à jour|updates-applet"
    "Lot 14, seconde passe, 1 et 2 : les boutons de la fiche, fenêtre maximisée puis étroite|lot14-buttons"
    "Lot 14, seconde passe, 3 et 4 : le menu des sources de GIMP et de Firefox avec Flathub Beta|lot14-add-beta lot14-source-menu"
)

usage() { sed -n '4,/^$/{/^$/!p}' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

WANTED=()
while [ $# -gt 0 ]; do
    case $1 in
        --vm) VM=${2:?--vm needs a name}; shift 2 ;;
        --snapshot) SNAPSHOT=${2:?--snapshot needs a name}; shift 2 ;;
        --commit) COMMIT=${2:?--commit needs a commit}; shift 2 ;;
        --branch) BRANCH=${2:?--branch needs a name}; shift 2 ;;
        --password-file) PASSWORD_FILE=${2:?--password-file needs a file}; shift 2 ;;
        --user) GUEST_USER=${2:?--user needs a name}; shift 2 ;;
        --tree) GUEST_TREE=${2:?--tree needs a path}; shift 2 ;;
        --out) OUT=${2:?--out needs a directory}; shift 2 ;;
        --keep-running) KEEP=1; shift ;;
        --list) printf '%s\n' "${SCENARIOS[@]}"; exit 0 ;;
        -h | --help) usage; exit 0 ;;
        -*) echo "Unknown option: $1 (see --help)" >&2; exit 2 ;;
        *) WANTED+=("$1"); shift ;;
    esac
done
[ "${#WANTED[@]}" -gt 0 ] || WANTED=("${SCENARIOS[@]}")
for name in "${WANTED[@]}"; do
    printf '%s\n' "${SCENARIOS[@]}" | grep -q -x -F -- "$name" || { echo "Unknown scenario: $name (see --list)" >&2; exit 2; }
done
if [ -n "$COMMIT" ] && [ -n "$BRANCH" ]; then
    echo "--commit and --branch: one or the other" >&2
    exit 2
fi
[ -z "$COMMIT" ] || [[ $COMMIT =~ ^[0-9a-f]{7,40}$ ]] || { echo "Not a commit: $COMMIT" >&2; exit 2; }
[ -z "$BRANCH" ] || { [[ $BRANCH =~ ^[A-Za-z0-9._/-]{1,100}$ ]] && [[ $BRANCH != *..* ]]; } || { echo "Not a branch name: $BRANCH" >&2; exit 2; }
[[ $GUEST_USER =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || { echo "Not a user name: $GUEST_USER" >&2; exit 2; }

# --- Messages, stages and the end ------------------------------------------------------

STAGE="checks"
STOP_REASON=
STARTED=0
RUN_DIR=
TMP=$(mktemp -d)
declare -A VERDICT=()
START_TIME=$(date '+%Y-%m-%d %H:%M')

log() {
    printf '%s\n' "$*"
    if [ -n "$RUN_DIR" ]; then printf '%s %s\n' "$(date +%H:%M:%S)" "$*" >> "$RUN_DIR/events.txt"; fi
}
stage() {
    STAGE=$1
    log ""
    log "==> $1"
}
# die REASON [ADVICE...]: stop here; the trap below powers off and writes the report
die() {
    STOP_REASON=$1
    shift
    printf '\nSTOPPED during "%s": %s\n' "$STAGE" "$STOP_REASON" >&2
    local line
    for line in "$@"; do printf '  %s\n' "$line" >&2; done
    if [ -n "$RUN_DIR" ]; then
        printf '%s STOPPED during "%s": %s\n' "$(date +%H:%M:%S)" "$STAGE" "$STOP_REASON" >> "$RUN_DIR/events.txt"
        if [ "$#" -gt 0 ]; then printf '  %s\n' "$@" >> "$RUN_DIR/events.txt"; fi
    fi
    exit 1
}

vm_state() {
    "$VBOXMANAGE" showvminfo "$VM" --machinereadable < /dev/null 2> /dev/null | sed -n 's/^VMState="\(.*\)"$/\1/p'
}

power_off() {
    local state
    [ "$STARTED" = 1 ] || return 0
    if [ "$KEEP" = 1 ]; then
        log "The VM is left running (--keep-running). To stop it: $VBOXMANAGE controlvm \"$VM\" poweroff"
        return 0
    fi
    state=$(vm_state || true)
    case $state in
        running | paused | gurumeditation | starting)
            log "Powering the VM off"
            "$VBOXMANAGE" controlvm "$VM" poweroff < /dev/null > /dev/null 2>&1 || log "VBoxManage controlvm poweroff failed: power the VM off by hand"
            ;;
    esac
}

# --- The guest -------------------------------------------------------------------------

GUEST_ENV=()
# grun OUTPUT SECONDS PROGRAM [ARGUMENT...]: runs PROGRAM in the VM as the
# user; its standard output goes to OUTPUT, its error output to OUTPUT.err.
# Status: the exit code of the program in the guest (0 to 93; 94 for 94 and
# above), 250 when VBoxManage itself failed, 251 when it timed out.
# VBoxManage maps a guest code of 1 to 93 to 33 to 125 (VBoxManageGuestCtrl.cpp).
grun() {
    local output=$1 seconds=$2 rc=0
    shift 2
    "$VBOXMANAGE" guestcontrol "$VM" run --username "$GUEST_USER" --passwordfile "$PASSWORD_FILE" \
        "${GUEST_ENV[@]}" --timeout "$((seconds * 1000))" -- "$@" < /dev/null > "$output" 2> "$output.err" || rc=$?
    if [ "$rc" = 0 ]; then return 0; fi
    if [ "$rc" -ge 33 ] && [ "$rc" -le 125 ]; then return $((rc - 32)); fi
    if [ "$rc" = 126 ]; then return 94; fi
    if [ "$rc" = 20 ]; then return 251; fi
    return 250
}
# guest OUTPUT SECONDS COMMAND [ARGUMENT...]: a command of the helper of the tested commit
guest() {
    local output=$1 seconds=$2
    shift 2
    grun "$output" "$seconds" /bin/bash "$GUEST_TREE/tools/vm-acceptance-guest.sh" "$@"
}
# what went wrong in the last call, for a message
last_error() {
    { tail -n 5 "$1.err"; tail -n 5 "$1"; } 2> /dev/null | tr -s '\n' ' ' | cut -c 1-400
}

# --- The scenarios ---------------------------------------------------------------------------

# The log of a scenario is written by Emporium in the VM, and by anything that
# writes to its error output: it is data, not orders. Only these lines are
# read, with fixed verbs and checked arguments; nothing of them is run.
#   SHOT: <name>                 a picture of the whole screen
#   PASSWORD: wait|type|cancel   the password window: wait for it and leave
#                                it open, type the password, or press Escape
#   HOST: <check>                a check of the host: kmines-running,
#                                flathub-system, rootcerts-up-to-date
#   WINDOWS: <min>-<max>         the password windows the gesture expects
#   JUDGE: <text>                a point a person judges on a picture
#   RESULT: <text>               the verdict of the scenario itself
# Every request (SHOT, PASSWORD, HOST) is answered with one word in the file
# build-vm-acceptance/ack/<number> of the tree, that the scenario waits for.
PROTOCOL_LINE='^qml: vm: (SHOT|PASSWORD|HOST|WINDOWS|JUDGE|RESULT): (.{1,2000})$'
MAX_REQUESTS=100

note() {
    printf '%s\n' "$*" >> "$SDIR/notes.txt"
    log "  $*"
}
screenshot() {
    SHOTS=$((SHOTS + 1))
    local file
    file=$SDIR/$(printf '%02d' "$SHOTS")-$1.png
    if "$VBOXMANAGE" controlvm "$VM" screenshotpng "$file" < /dev/null > "$TMP/shot" 2>&1; then
        log "  picture: $(basename "$file")"
    else
        note "KO: the picture $1 could not be taken: $(last_error "$TMP/shot")"
    fi
}
ack() {
    guest "$TMP/ack" 30 ack "$SCENARIO" "$1" "$2" || note "KO: the answer $1 ($2) could not be written in the VM: $(last_error "$TMP/ack")"
}
# Reads the state of the scenario without its log: the number of password
# windows (BEGUN) and whether Emporium still runs (RUN_STATE)
poll_state() {
    if guest "$TMP/state" 60 poll "$SCENARIO" 999999999999; then
        read -r _ RUN_STATE RUN_CODE BEGUN < "$TMP/state" || true
    fi
}
password() {
    local verb=$1 waited=0
    if [ "$verb" = wait ] || [ "$SEEN" -le "$HANDLED" ]; then
        poll_state
        while [ "${BEGUN:-0}" -le "$SEEN" ]; do
            if [ "$waited" -ge "$WINDOW_WAIT" ] || [ "$RUN_STATE" != running ]; then
                note "no password window within $waited s after \"PASSWORD: $verb\""
                ack "$REQUESTS" none
                return
            fi
            sleep "$POLL"
            waited=$((waited + 1))
            poll_state
        done
        SEEN=$((SEEN + 1))
        # The window exists (polkitd asked the agent): a moment for it to be drawn
        sleep "$WINDOW_PAUSE"
        screenshot "password-$SEEN"
    fi
    case $verb in
        wait)
            ack "$REQUESTS" open
            ;;
        type)
            if "$VBOXMANAGE" controlvm "$VM" keyboardputfile "$PASSWORD_FILE" < /dev/null > "$TMP/type" 2>&1; then
                if [ "$PASSWORD_ENTER" = 1 ]; then
                    "$VBOXMANAGE" controlvm "$VM" keyboardputscancode 1c 9c < /dev/null > /dev/null 2>&1 || note "KO: Enter could not be pressed"
                fi
                TYPED=$((TYPED + 1))
                log "  password typed in window $SEEN"
            else
                note "KO: the password could not be typed: $(last_error "$TMP/type")"
            fi
            HANDLED=$((HANDLED + 1))
            ack "$REQUESTS" typed
            ;;
        cancel)
            "$VBOXMANAGE" controlvm "$VM" keyboardputscancode 01 81 < /dev/null > /dev/null 2>&1 || note "KO: Escape could not be pressed"
            CANCELLED=$((CANCELLED + 1))
            HANDLED=$((HANDLED + 1))
            log "  Escape pressed in window $SEEN"
            ack "$REQUESTS" cancelled
            ;;
    esac
}
host_check() {
    case $1 in
        kmines-running)
            guest "$TMP/check" 90 host-check "$SCENARIO" kmines-running || true
            if grep -q '^yes' "$TMP/check"; then
                sleep "$SHOT_PAUSE"
                sleep "$SHOT_PAUSE"
                screenshot kmines
                printf 'ok: KMines runs (%s)\n' "$(head -c 60 "$TMP/check")" >> "$SDIR/host-checks.txt"
                guest "$TMP/check-stop" 60 host-check "$SCENARIO" kmines-stop || true
                ack "$REQUESTS" yes
            else
                printf 'MISMATCH: KMines does not run 30 s after "Launch"\n' >> "$SDIR/host-checks.txt"
                ack "$REQUESTS" no
            fi
            ;;
        flathub-system | rootcerts-up-to-date)
            guest "$TMP/check" 300 host-check "$SCENARIO" "$1" || true
            if grep -q '^yes' "$TMP/check"; then
                printf 'ok: %s\n' "$1" >> "$SDIR/host-checks.txt"
                ack "$REQUESTS" yes
            else
                printf 'MISMATCH: %s\n' "$1" >> "$SDIR/host-checks.txt"
                ack "$REQUESTS" no
            fi
            ;;
        *)
            note "unknown host check: $1"
            ack "$REQUESTS" none
            ;;
    esac
}
handle_line() {
    local line=${1%$'\r'} verb argument
    [[ $line =~ $PROTOCOL_LINE ]] || return 0
    verb=${BASH_REMATCH[1]}
    argument=${BASH_REMATCH[2]}
    case $verb in
        SHOT | PASSWORD | HOST)
            REQUESTS=$((REQUESTS + 1))
            if [ "$REQUESTS" -gt "$MAX_REQUESTS" ]; then
                [ "$REQUESTS" != $((MAX_REQUESTS + 1)) ] || note "more than $MAX_REQUESTS requests: the next ones are not answered"
                return 0
            fi
            ;;
    esac
    case $verb in
        SHOT)
            if [[ $argument =~ ^[a-z0-9-]{1,40}$ ]]; then
                sleep "$SHOT_PAUSE"
                screenshot "$argument"
                ack "$REQUESTS" ok
            else
                note "a picture with a name that is not allowed was asked for"
                ack "$REQUESTS" none
            fi
            ;;
        PASSWORD)
            case $argument in
                wait | type | cancel) password "$argument" ;;
                *) note "PASSWORD with an unknown word"; ack "$REQUESTS" none ;;
            esac
            ;;
        HOST) host_check "$argument" ;;
        WINDOWS)
            if [[ $argument =~ ^([0-9]{1,2})-([0-9]{1,2})$ ]]; then
                WINDOWS_MIN=${BASH_REMATCH[1]}
                WINDOWS_MAX=${BASH_REMATCH[2]}
            fi
            ;;
        JUDGE) [ "$(wc -l < "$SDIR/judge.txt")" -ge 20 ] || printf '%s\n' "${argument:0:400}" >> "$SDIR/judge.txt" ;;
        RESULT) RESULT_LINE=${argument:0:300} ;;
    esac
}

# shellcheck source=tools/qml-log.sh
source "$ROOT/tools/qml-log.sh"

# A password window that the scenario did not ask for, open for
# UNEXPECTED_WAIT seconds, or still open when Emporium ended: a picture, then
# Escape, so that it does not take the keys of the next scenario
close_unasked() {
    SEEN=$((SEEN + 1))
    HANDLED=$((HANDLED + 1))
    CANCELLED=$((CANCELLED + 1))
    screenshot "password-unasked-$SEEN"
    "$VBOXMANAGE" controlvm "$VM" keyboardputscancode 01 81 < /dev/null > /dev/null 2>&1 || true
    note "KO: $1: closed with Escape"
}

run_scenario() {
    local number=$1 offset=0 processed=0 total started failures=0 line unasked_since=0
    SDIR=$RUN_DIR/$(printf '%02d' "$number")-$SCENARIO
    mkdir -p "$SDIR"
    : > "$SDIR/notes.txt"
    : > "$SDIR/judge.txt"
    : > "$SDIR/host-checks.txt"
    : > "$SDIR/emporium.log"
    SHOTS=0 REQUESTS=0 SEEN=0 HANDLED=0 TYPED=0 CANCELLED=0 BEGUN=0
    WINDOWS_MIN='' WINDOWS_MAX='' RESULT_LINE='' RUN_STATE=running RUN_CODE=-
    stage "Scenario $SCENARIO ($number of ${#WANTED[@]})"
    if ! guest "$SDIR/prepare.txt" 1800 prepare "$SCENARIO"; then
        note "KO: the starting state could not be set: $(last_error "$SDIR/prepare.txt")"
        VERDICT[$SCENARIO]=KO
        return
    fi
    sed 's/^/  /' "$SDIR/prepare.txt"
    if ! guest "$SDIR/start.txt" 120 start "$SCENARIO"; then
        note "KO: Emporium could not be started: $(last_error "$SDIR/start.txt")"
        guest "$TMP/stop" 60 stop "$SCENARIO" || true
        VERDICT[$SCENARIO]=KO
        return
    fi
    sed 's/^/  /' "$SDIR/start.txt"
    started=$SECONDS
    while :; do
        if guest "$TMP/poll" 60 poll "$SCENARIO" "$offset"; then
            failures=0
            read -r _ RUN_STATE RUN_CODE BEGUN < "$TMP/poll" || true
            tail -n +2 "$TMP/poll" >> "$SDIR/emporium.log"
            offset=$(wc -c < "$SDIR/emporium.log")
            # Complete lines only: the last one may still be written
            total=$(wc -l < "$SDIR/emporium.log")
            if [ "$total" -gt "$processed" ]; then
                mapfile -t lines < <(sed -n "$((processed + 1)),${total}p" "$SDIR/emporium.log")
                processed=$total
                for line in "${lines[@]}"; do
                    handle_line "$line"
                done
            fi
        else
            failures=$((failures + 1))
            [ "$failures" -lt 5 ] || { note "KO: the log could not be read 5 times in a row: $(last_error "$TMP/poll")"; break; }
        fi
        [ "$RUN_STATE" = running ] || break
        if [ "${BEGUN:-0}" -gt "$SEEN" ]; then
            [ "$unasked_since" -gt 0 ] || unasked_since=$SECONDS
            if [ $((SECONDS - unasked_since)) -ge "$UNEXPECTED_WAIT" ]; then
                close_unasked "a password window that the scenario did not ask for, open for $UNEXPECTED_WAIT s"
                unasked_since=0
            fi
        else
            unasked_since=0
        fi
        if [ $((SECONDS - started)) -ge "$SCENARIO_TIMEOUT" ]; then
            note "KO: the scenario did not end within $SCENARIO_TIMEOUT s"
            break
        fi
        if [ "$offset" -gt $((64 * 1024 * 1024)) ]; then
            note "KO: the log is larger than 64 MiB: stopped"
            break
        fi
        sleep "$POLL"
    done
    log "  Emporium: $RUN_STATE (exit code $RUN_CODE) after $((SECONDS - started)) s"
    while [ "$HANDLED" -lt "$SEEN" ] || [ "${BEGUN:-0}" -gt "$SEEN" ]; do
        if [ "$HANDLED" -lt "$SEEN" ]; then
            # Seen already (PASSWORD: wait): close_unasked counts it again
            SEEN=$((SEEN - 1))
        fi
        close_unasked "a password window was still open when Emporium ended"
    done
    guest "$TMP/stop" 60 stop "$SCENARIO" || true
    guest "$SDIR/after.txt" 300 after "$SCENARIO" || note "the checks after the scenario failed: $(last_error "$SDIR/after.txt")"
    judge
}

# The verdict of one scenario: OK, KO, or JUGER (the checks pass and a
# picture is to be judged by a person)
judge() {
    local reasons=() validated failed emitted errors
    case $RUN_STATE in
        ended) [ "$RUN_CODE" = 0 ] || reasons+=("Emporium s'est terminé avec le code $RUN_CODE") ;;
        running) reasons+=("Emporium tournait encore à la fin du temps donné") ;;
        *) reasons+=("Emporium s'est arrêté sans code de sortie") ;;
    esac
    if [[ $RESULT_LINE != PASS* ]]; then
        reasons+=("le scénario ne dit pas PASS : ${RESULT_LINE:-aucune ligne RESULT}")
    fi
    if grep -q -v -E '^(no password window|$)' "$SDIR/notes.txt"; then
        reasons+=("l'outil a noté un problème (voir les notes)")
    fi
    if grep -q '^MISMATCH' "$SDIR/host-checks.txt"; then
        reasons+=("une vérification de l'hôte a échoué")
    fi
    errors=$(unknown_qml_errors "$SDIR/emporium.log" | head -n 10 || true)
    if [ -n "$errors" ]; then
        printf '%s\n' "$errors" > "$SDIR/qml-errors.txt"
        reasons+=("erreurs QML dans le journal ($(wc -l < "$SDIR/qml-errors.txt") au moins)")
    fi
    if [ -n "$WINDOWS_MIN" ]; then
        if [ "$BEGUN" -lt "$WINDOWS_MIN" ] || [ "$BEGUN" -gt "$WINDOWS_MAX" ]; then
            reasons+=("$BEGUN fenêtre(s) de mot de passe, attendu de $WINDOWS_MIN à $WINDOWS_MAX")
        fi
    fi
    validated=$(grep -c 'successfully authenticated' "$SDIR/after.txt" 2> /dev/null || true)
    failed=$(grep -c 'FAILED to authenticate' "$SDIR/after.txt" 2> /dev/null || true)
    emitted=$(sed -n '/^== packagekitd: assertion emitted_finished/{n;p;}' "$SDIR/after.txt" 2> /dev/null | tr -dc '0-9')
    if [ -n "$emitted" ] && [ -n "${EMITTED_BEFORE:-}" ] && [ "$emitted" -gt "$EMITTED_BEFORE" ]; then
        reasons+=("packagekitd s'est arrêté sur l'assertion emitted_finished ($((emitted - EMITTED_BEFORE)) fois)")
    fi
    [ -z "$emitted" ] || EMITTED_BEFORE=$emitted
    if sed -n '/^== crashes since/,$p' "$SDIR/after.txt" 2> /dev/null | grep -q -E '^[A-Z][a-z]{2} [0-9]{4}-'; then
        reasons+=("coredumpctl liste un plantage pendant le scénario")
    fi
    {
        echo "windows=$BEGUN"
        echo "validated=${validated:-0}"
        echo "failed=${failed:-0}"
        echo "typed=$TYPED"
        echo "cancelled=$CANCELLED"
        echo "expected=${WINDOWS_MIN:+$WINDOWS_MIN-$WINDOWS_MAX}"
    } > "$SDIR/windows.txt"
    if [ "${#reasons[@]}" -gt 0 ]; then
        VERDICT[$SCENARIO]=KO
        printf '%s\n' "${reasons[@]}" > "$SDIR/reasons.txt"
    elif [ -s "$SDIR/judge.txt" ]; then
        VERDICT[$SCENARIO]=JUGER
    else
        VERDICT[$SCENARIO]=OK
    fi
    log "  verdict: ${VERDICT[$SCENARIO]}${reasons[0]:+ (${reasons[0]})}"
}

# --- Report and archive (finish_report, called by the trap) ----------------------------------

# kv FILE KEY: the value of a line KEY=value
kv() { sed -n "s/^$2=//p" "$1" | head -n 1; }
escape() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g'; }
verdict_label() {
    case ${1:-} in
        OK) echo "OK" ;;
        KO) echo "KO" ;;
        JUGER) echo "à juger sur la capture" ;;
        *) echo "non joué" ;;
    esac
}
verdict_class() {
    case ${1:-} in OK) echo ok ;; KO) echo ko ;; JUGER) echo judge ;; *) echo none ;; esac
}
# The verdict of a point: KO wins, then "not run", then "to judge"
point_verdict() {
    local scenario worst=OK missing=0
    for scenario in "$@"; do
        case ${VERDICT[$scenario]:-} in
            KO) worst=KO ;;
            JUGER) [ "$worst" = KO ] || worst=JUGER ;;
            OK) ;;
            *) missing=1 ;;
        esac
    done
    if [ "$worst" != KO ] && [ "$missing" = 1 ]; then worst=NONE; fi
    echo "$worst"
}
scenario_dir() {
    local dir
    for dir in "$RUN_DIR"/[0-9][0-9]-"$1"; do
        if [ -d "$dir" ]; then echo "$dir"; return; fi
    done
}
# The lines of the log shown in the report: what the scenario found wrong and
# its verdict, else its last lines; 10 at most
log_excerpt() {
    local file=$1
    [ -f "$file" ] || return 0
    if grep -a -q -E '^qml: vm: MISMATCH:' "$file"; then
        grep -a -E '^qml: vm: (MISMATCH|RESULT):' "$file" | head -n 10
    else
        grep -a -E '^qml: vm: ' "$file" | tail -n 10
    fi
}

# embed PICTURE: an <img> that holds the picture. With ImageMagick, a JPEG
# 1600 pixels wide at most (a picture of the whole screen in PNG is about
# ten times larger); without it, the PNG as it is. The PNG files stay next
# to the report.
IMAGEMAGICK=()
if command -v magick > /dev/null; then
    IMAGEMAGICK=(magick)
elif command -v convert > /dev/null; then
    IMAGEMAGICK=(convert)
fi
embed() {
    local picture=$1 name
    name=$(basename "$picture" .png)
    if [ "${#IMAGEMAGICK[@]}" -gt 0 ] && "${IMAGEMAGICK[@]}" "$picture" -resize '1600x>' -quality 85 "$TMP/picture.jpg" 2> /dev/null; then
        printf '<img alt="%s" src="data:image/jpeg;base64,' "$name"
        base64 -w 0 "$TMP/picture.jpg"
    else
        printf '<img alt="%s" src="data:image/png;base64,' "$name"
        base64 -w 0 "$picture"
    fi
    printf '">'
}

# Files that hold the password: deleted, and said
LEAKED=()
remove_leaks() {
    local file
    while IFS= read -r file; do
        [ -n "$file" ] || continue
        rm -f "$file"
        LEAKED+=("${file#"$RUN_DIR"/}")
        printf 'DELETED, it held the password: %s\n' "$file" >&2
    done < <(find "$RUN_DIR" -type f ! -name '*.png' -print0 | xargs -0 -r env LC_ALL=C grep -l -F -f "$PASSWORD_FILE" -- 2> /dev/null || true)
}

write_report() {
    local report=$1 duration point title scenarios verdict scenario dir shot item
    duration=$((SECONDS / 60))
    {
        cat << EOF
<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<title>Recette en VM d'Emporium</title>
<style>
body { font-family: sans-serif; margin: 1.5em; max-width: 1200px; }
table { border-collapse: collapse; }
th, td { border: 1px solid #999; padding: 4px 8px; text-align: left; vertical-align: top; }
.ok { background: #d4f4d4; } .ko { background: #f8d0d0; } .judge { background: #fff3c4; } .none { background: #e4e4e4; }
.warn { background: #fff3c4; padding: 0.5em; border: 1px solid #c9a227; }
img { max-width: 100%; height: auto; border: 1px solid #999; margin: 0.3em 0; }
pre { background: #f4f4f4; padding: 0.5em; overflow-x: auto; white-space: pre-wrap; }
</style>
</head>
<body>
<h1>Recette en VM d'Emporium</h1>
<p class="warn"><strong>Avant de partager : vérifier qu'aucune capture ne montre de compte.</strong></p>
EOF
        printf '<p>Commit : <code>%s</code><br>VM : %s, instantané %s<br>Début : %s, durée : %s min<br>Rapport écrit par <code>tools/vm-acceptance.sh</code> (protocole %s)</p>\n' \
            "$(printf '%s' "${TESTED:-$REF (pas encore extrait dans la VM)}" | escape)" "$(printf '%s' "$VM" | escape)" \
            "$(printf '%s' "$SNAPSHOT" | escape)" "$START_TIME" "$duration" "$PROTOCOL"
        if [ -n "$STOP_REASON" ]; then
            printf '<p class="ko"><strong>Arrêté pendant « %s » :</strong> %s</p>\n' "$(printf '%s' "$STAGE" | escape)" "$(printf '%s' "$STOP_REASON" | escape)"
        fi
        if [ "${#LEAKED[@]}" -gt 0 ]; then
            printf '<p class="ko"><strong>Fichiers supprimés, ils contenaient le mot de passe :</strong> %s</p>\n' "$(printf '%s ' "${LEAKED[@]}" | escape)"
        fi
        echo '<h2>Verdict par point</h2>'
        echo '<table><tr><th>Point</th><th>Verdict</th><th>Scénarios</th></tr>'
        for point in "${POINTS[@]}"; do
            title=${point%%|*}
            scenarios=${point#*|}
            # shellcheck disable=SC2086  # a list of names
            verdict=$(point_verdict $scenarios)
            printf '<tr><td>%s</td><td class="%s">%s</td><td>' "$(printf '%s' "$title" | escape)" "$(verdict_class "$verdict")" "$(verdict_label "$verdict")"
            for scenario in $scenarios; do
                printf '<a href="#%s">%s</a> (%s) ' "$scenario" "$scenario" "$(verdict_label "${VERDICT[$scenario]:-}")"
            done
            echo '</td></tr>'
        done
        echo '</table>'
        echo '<p>Fenêtres de mot de passe : « ouvertes » compte les appels de polkitd à l&rsquo;agent de Plasma (<code>BeginAuthentication</code>), « validées » et « refusées » les lignes de polkitd au niveau info (<code>successfully authenticated</code>, <code>FAILED to authenticate</code>).</p>'
        for scenario in "${WANTED[@]}"; do
            dir=$(scenario_dir "$scenario")
            printf '<h2 id="%s">%s : %s</h2>\n' "$scenario" "$scenario" "$(verdict_label "${VERDICT[$scenario]:-}")"
            if [ -z "$dir" ]; then
                echo '<p>Non joué.</p>'
                continue
            fi
            if [ -s "$dir/reasons.txt" ]; then
                echo '<p><strong>Pourquoi KO :</strong></p><ul>'
                escape < "$dir/reasons.txt" | sed 's/^/<li>/; s/$/<\/li>/'
                echo '</ul>'
            fi
            if [ -s "$dir/judge.txt" ]; then
                echo '<p><strong>À juger sur les captures :</strong></p><ul>'
                escape < "$dir/judge.txt" | sed 's/^/<li>/; s/$/<\/li>/'
                echo '</ul>'
            fi
            if [ -f "$dir/windows.txt" ]; then
                printf '<p>Fenêtres de mot de passe : %s ouverte(s)%s, %s validée(s), %s refusée(s) ; mot de passe tapé %s fois, Échap %s fois.</p>\n' \
                    "$(kv "$dir/windows.txt" windows)" "$(kv "$dir/windows.txt" expected | sed 's/^./ (attendu : &/; s/.$/&)/')" \
                    "$(kv "$dir/windows.txt" validated)" "$(kv "$dir/windows.txt" failed)" \
                    "$(kv "$dir/windows.txt" typed)" "$(kv "$dir/windows.txt" cancelled)"
            fi
            if [ -s "$dir/host-checks.txt" ]; then
                echo '<p>Vérifications de l&rsquo;hôte :</p><pre>'
                escape < "$dir/host-checks.txt"
                echo '</pre>'
            fi
            if [ -s "$dir/notes.txt" ]; then
                echo '<p>Notes de l&rsquo;outil :</p><pre>'
                escape < "$dir/notes.txt"
                echo '</pre>'
            fi
            for shot in "$dir"/*.png; do
                [ -f "$shot" ] || continue
                printf '<p>%s<br>' "$(basename "$shot" .png)"
                embed "$shot"
                echo '</p>'
            done
            echo '<p>Journal (10 lignes au plus) :</p><pre>'
            log_excerpt "$dir/emporium.log" | cut -c 1-400 | escape
            echo '</pre>'
            if [ -s "$dir/qml-errors.txt" ]; then
                echo '<p>Erreurs QML :</p><pre>'
                cut -c 1-400 "$dir/qml-errors.txt" | escape
                echo '</pre>'
            fi
            if [ -s "$dir/after.txt" ]; then
                echo '<details><summary>Le système après le scénario</summary><pre>'
                head -n 80 "$dir/after.txt" | cut -c 1-300 | escape
                echo '</pre></details>'
            fi
        done
        echo '<h2>Préparation</h2>'
        for item in status.txt state.txt; do
            if [ -s "$RUN_DIR/$item" ]; then
                printf '<p>%s</p><pre>' "$item"
                head -n 40 "$RUN_DIR/$item" | cut -c 1-300 | escape
                echo '</pre>'
            fi
        done
        if [ -s "$RUN_DIR/build.log" ]; then
            echo '<p>Fin de build.log :</p><pre>'
            tail -n 10 "$RUN_DIR/build.log" | cut -c 1-300 | escape
            echo '</pre>'
        fi
        echo '<p>Déroulement :</p><pre>'
        tail -n 200 "$RUN_DIR/events.txt" | cut -c 1-300 | escape
        echo '</pre>'
        echo '<p>Tous les fichiers (journaux complets, captures) sont dans l&rsquo;archive, à côté de ce rapport.</p>'
        echo '</body></html>'
    } > "$report"
}

finish_report() {
    local report=$RUN_DIR/rapport.html archive scenario
    # Pictures still pending in the VM are not waited for: what is there is reported
    remove_leaks
    write_report "$report"
    # The report without its pictures must not hold the password either
    if sed -E 's/data:image\/[a-z]+;base64,[A-Za-z0-9+\/=]*//g' "$report" | LC_ALL=C grep -q -F -f "$PASSWORD_FILE"; then
        rm -f "$report"
        echo "DELETED: the report held the password; nothing was archived. The logs are in $RUN_DIR." >&2
        return
    fi
    # Everything but the PNG files, which the report holds: the archive is
    # what the owner hands over, it stays small
    archive=$RUN_DIR.tar.gz
    if tar -czf "$archive" --exclude='*.png' -C "$(dirname "$RUN_DIR")" "$(basename "$RUN_DIR")" 2> /dev/null; then
        log "Archive (the report, the logs; the pictures are in the report): $archive"
    else
        log "The archive could not be written"
    fi
    echo
    echo "Verdict by point:"
    for point in "${POINTS[@]}"; do
        # shellcheck disable=SC2086  # a list of names
        printf '  %-24s %s\n' "$(verdict_label "$(point_verdict ${point#*|})")" "${point%%|*}"
    done
    for scenario in "${WANTED[@]}"; do
        printf '  scenario %-24s %s\n' "$scenario" "$(verdict_label "${VERDICT[$scenario]:-}")"
    done
    [ -z "$STOP_REASON" ] || echo "Stopped during \"$STAGE\": $STOP_REASON"
    echo "Report: $report"
}
on_exit() {
    local rc=$?
    trap - EXIT INT TERM
    set +e
    if [ "$rc" != 0 ] && [ -z "$STOP_REASON" ]; then
        STOP_REASON="unexpected error (code $rc) during \"$STAGE\""
    fi
    # The VM first: a second Ctrl-C while the report is written must not leave it running
    power_off
    if [ -n "$RUN_DIR" ] && [ -d "$RUN_DIR" ]; then
        finish_report
    fi
    rm -rf "$TMP"
    exit "$rc"
}
trap on_exit EXIT
trap 'STOP_REASON="interrupted (Ctrl-C)"; exit 130' INT
trap 'STOP_REASON="terminated by a signal"; exit 143' TERM


# --- 1. Checks on this computer -------------------------------------------------------

stage "Checks on this computer"
command -v "$VBOXMANAGE" > /dev/null || die "VBoxManage not found" "Install VirtualBox, or give its path in EMPORIUM_VM_VBOXMANAGE."
"$VBOXMANAGE" showvminfo "$VM" --machinereadable < /dev/null > "$TMP/vminfo" 2> "$TMP/vminfo.err" \
    || die "no VM named \"$VM\" ($(last_error "$TMP/vminfo"))" "VBoxManage list vms lists the names; give it with --vm."
state=$(sed -n 's/^VMState="\(.*\)"$/\1/p' "$TMP/vminfo")
case $state in
    poweroff | saved | aborted) log "VM \"$VM\": $state" ;;
    *) die "the VM \"$VM\" is \"$state\", not powered off" "Close it first (in VirtualBox: power off), then run this again. This script never touches a running VM." ;;
esac
"$VBOXMANAGE" snapshot "$VM" list --machinereadable < /dev/null > "$TMP/snapshots" 2> /dev/null || true
sed -n 's/^SnapshotName[-0-9]*="\(.*\)"$/\1/p' "$TMP/snapshots" | grep -q -x -F -- "$SNAPSHOT" \
    || die "the VM \"$VM\" has no snapshot named \"$SNAPSHOT\"" "VBoxManage snapshot \"$VM\" list lists them; give the name with --snapshot."

# The password: given to VBoxManage as a file only, never as an argument,
# never printed, never read into a variable of this script
[ -f "$PASSWORD_FILE" ] || die "no password file: $PASSWORD_FILE" \
    "mkdir -p ~/.config/emporium-vm-acceptance" \
    "(umask 077; printf '%s\\n' 'the-password' > ~/.config/emporium-vm-acceptance/password)" \
    "or give another file with --password-file."
mode=$(stat -L -c %a "$PASSWORD_FILE")
if (((8#$mode & 8#077) != 0)); then
    die "the password file can be read by others (mode $mode): $PASSWORD_FILE" "chmod 600 $PASSWORD_FILE"
fi
password_newlines=$(wc -l < "$PASSWORD_FILE")
password_bytes=$(wc -c < "$PASSWORD_FILE")
if [ "$password_newlines" -gt 1 ] || { [ "$password_newlines" = 1 ] && [ "$(tail -c 1 "$PASSWORD_FILE" | od -An -tx1 | tr -d ' ')" != 0a ]; }; then
    die "the password file has more than one line" "It must hold the password and nothing else (one line): the whole file is typed."
fi
password_length=$((password_bytes - password_newlines))
[ "$password_length" -ge 1 ] || die "the password file is empty"
if LC_ALL=C grep -q '[^ -~]' "$PASSWORD_FILE"; then
    die "the password holds a character that is not printable ASCII" "VBoxManage only types ASCII (keyboardputfile skips the other bytes and the carriage return)."
fi
if [ "$password_length" -lt 8 ]; then
    log "Note: the password is short ($password_length characters): the files written are searched for it, and a short one may be found there by chance (the file is then deleted)."
fi
# keyboardputfile types the line feed as Enter; without one, Enter is pressed after
PASSWORD_ENTER=0
[ "$password_newlines" = 1 ] || PASSWORD_ENTER=1
PASSWORD_NEUTRAL=0
if ! LC_ALL=C grep -q -v -x '[bcdefghijklnoprstuvxyBCDEFGHIJKLNOPRSTUVXY]*' "$PASSWORD_FILE"; then
    PASSWORD_NEUTRAL=1
fi

# The commit to test
if [ -z "$COMMIT" ] && [ -z "$BRANCH" ]; then
    COMMIT=$(git -C "$ROOT" rev-parse HEAD 2> /dev/null) || die "this tree is not a git clone" "Give --commit SHA or --branch NAME."
    if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no 2> /dev/null)" ]; then
        log "Note: this tree has changes that are not committed; the VM tests the commit $COMMIT, without them."
    fi
fi
REF=${COMMIT:-$BRANCH}
log "To test: ${COMMIT:+commit }${BRANCH:+branch }$REF; scenarios: ${WANTED[*]}"

mkdir -p "$OUT" || die "cannot create $OUT"
RUN_DIR=$OUT/$(date +%Y%m%d-%H%M%S)-$(printf '%s' "$REF" | tr -c 'A-Za-z0-9._-' '-' | cut -c 1-40)
mkdir -p "$RUN_DIR" || die "cannot create $RUN_DIR"
: > "$RUN_DIR/events.txt"
log "Report and logs: $RUN_DIR"

# --- 2. Restore and start -----------------------------------------------------------

stage "Restoring the snapshot \"$SNAPSHOT\" and starting the VM"
"$VBOXMANAGE" snapshot "$VM" restore "$SNAPSHOT" < /dev/null > "$TMP/restore" 2>&1 \
    || die "VBoxManage snapshot restore failed: $(last_error "$TMP/restore")"
STARTED=1
"$VBOXMANAGE" startvm "$VM" --type gui < /dev/null > "$TMP/start" 2>&1 \
    || die "VBoxManage startvm failed: $(last_error "$TMP/start")"

# --- 3. Guest additions, session, agent -------------------------------------------------

stage "Waiting for the guest additions (guestcontrol)"
started=$SECONDS
until grun "$TMP/id" 20 /usr/bin/id -u; do
    [ $((SECONDS - started)) -lt "$BOOT_TIMEOUT" ] || die "guestcontrol does not answer after $BOOT_TIMEOUT s: $(last_error "$TMP/id")" \
        "Are the guest additions installed and running in the snapshot? Is the password of $GUEST_USER the one of the file?"
    sleep 3
done
GUEST_UID=$(tr -dc '0-9' < "$TMP/id")
[ -n "$GUEST_UID" ] || die "could not read the uid of $GUEST_USER in the VM"
grun "$TMP/passwd" 20 /usr/bin/getent passwd "$GUEST_USER" || die "getent passwd $GUEST_USER failed in the VM"
GUEST_HOME=$(cut -d: -f6 "$TMP/passwd" | head -n 1)
[[ $GUEST_HOME =~ ^/[A-Za-z0-9._/-]+$ ]] || die "could not read the home of $GUEST_USER in the VM"
GUEST_TREE=${GUEST_TREE:-$GUEST_HOME/Emporium}
# What a program of the session needs to reach systemd --user and the session bus
GUEST_ENV=(--putenv "HOME=$GUEST_HOME" --putenv "XDG_RUNTIME_DIR=/run/user/$GUEST_UID"
    --putenv "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$GUEST_UID/bus")
log "guestcontrol answers after $((SECONDS - started)) s (uid $GUEST_UID, tree $GUEST_TREE)"

grun "$TMP/sudo" 30 /usr/bin/sudo -n true || die "sudo -n true fails in the VM: $(last_error "$TMP/sudo")" \
    "In the VM, as root: visudo -f /etc/sudoers.d/90-recette, write" \
    "  $GUEST_USER ALL=(ALL) NOPASSWD: ALL" \
    "then take a new snapshot (a VM for tests only)."

stage "Waiting for the Plasma session and its polkit agent"
started=$SECONDS
session=
while :; do
    if grun "$TMP/display" 20 /usr/bin/loginctl show-user "$GUEST_USER" --property=Display --value; then
        session=$(tr -dc 'A-Za-z0-9' < "$TMP/display")
        if [ -n "$session" ] && grun "$TMP/session" 20 /usr/bin/loginctl show-session "$session" --property=Type --property=Active \
            && grep -q -x -E 'Type=(wayland|x11)' "$TMP/session" && grep -q -x 'Active=yes' "$TMP/session"; then
            break
        fi
    fi
    [ $((SECONDS - started)) -lt "$BOOT_TIMEOUT" ] || die "no active graphical session of $GUEST_USER after $BOOT_TIMEOUT s ($(tr '\n' ' ' < "$TMP/session" 2> /dev/null))" \
        "Is the automatic login of $GUEST_USER on, or was the snapshot taken with the session open?"
    sleep 3
done
log "session $session: $(tr '\n' ' ' < "$TMP/session")"
started=$SECONDS
until grun "$TMP/agent" 20 /usr/bin/pgrep -u "$GUEST_UID" -f polkit-kde-authentication-agent-1; do
    [ $((SECONDS - started)) -lt "$BOOT_TIMEOUT" ] || die "the polkit agent of Plasma does not run after $BOOT_TIMEOUT s" \
        "Without it no password window can show (/usr/libexec/polkit-kde-authentication-agent-1)."
    sleep 3
done
log "polkit agent of Plasma: running"

stage "Keyboard of the session"
layout=
if grun "$TMP/kxkbrc" 20 /usr/bin/kreadconfig6 --file kxkbrc --group Layout --key LayoutList; then
    layout=$(cut -d, -f1 < "$TMP/kxkbrc" | tr -dc 'A-Za-z0-9_-')
fi
if [ -z "$layout" ] && grun "$TMP/localectl" 20 /usr/bin/localectl status; then
    layout=$(sed -n 's/^ *X11 Layout: *//p' "$TMP/localectl" | cut -d, -f1 | tr -dc 'A-Za-z0-9_-')
fi
layout=${layout:-unknown}
log "first keyboard layout: $layout"
if [ "$layout" != us ] && [ "$PASSWORD_NEUTRAL" = 0 ]; then
    die "the keyboard of the VM is \"$layout\", not \"us\", and the password holds a character that moves on it" \
        "VBoxManage types with the keys of a US keyboard: on AZERTY, a and q, z and w are swapped, m gives \",\", the digits need Shift, the punctuation moves." \
        "Give the user of the VM a password made of these letters only: b c d e f g h i j k l n o p r s t u v x y," \
        "write it in the password file, take a new snapshot, and run this again."
fi

# --- 4. The commit, the build, the starting state ------------------------------------------

stage "Checking out $REF in the VM"
grun "$TMP/status" 60 /usr/bin/git -C "$GUEST_TREE" status --porcelain --untracked-files=no || die "git status failed in $GUEST_TREE: $(last_error "$TMP/status")"
[ ! -s "$TMP/status" ] || die "the clone in the VM has changes that are not committed: $(tr '\n' ' ' < "$TMP/status" | cut -c 1-200)" \
    "This script does not throw them away: commit them, or take the snapshot again from a clean clone."
if [ -n "$BRANCH" ]; then
    grun "$TMP/fetch" 900 /usr/bin/git -C "$GUEST_TREE" fetch --quiet origin "$BRANCH" || die "git fetch origin $BRANCH failed in the VM: $(last_error "$TMP/fetch")"
    grun "$TMP/checkout" 120 /usr/bin/git -C "$GUEST_TREE" checkout --quiet --detach FETCH_HEAD || die "git checkout failed in the VM: $(last_error "$TMP/checkout")"
else
    grun "$TMP/fetch" 900 /usr/bin/git -C "$GUEST_TREE" fetch --quiet origin || die "git fetch origin failed in the VM: $(last_error "$TMP/fetch")"
    if ! grun "$TMP/checkout" 120 /usr/bin/git -C "$GUEST_TREE" checkout --quiet --detach "$COMMIT"; then
        grun "$TMP/fetch" 900 /usr/bin/git -C "$GUEST_TREE" fetch --quiet origin "$COMMIT" || die "the commit $COMMIT is not on origin (git fetch failed in the VM)" "Push it first."
        grun "$TMP/checkout" 120 /usr/bin/git -C "$GUEST_TREE" checkout --quiet --detach FETCH_HEAD || die "git checkout of $COMMIT failed in the VM: $(last_error "$TMP/checkout")"
    fi
fi
grun "$TMP/head" 30 /usr/bin/git -C "$GUEST_TREE" log -1 --format='%H %s' || die "git log failed in the VM"
TESTED=$(head -c 300 "$TMP/head" | head -n 1)
TESTED_SHA=${TESTED%% *}
[[ $TESTED_SHA =~ ^[0-9a-f]{40}$ ]] || die "could not read the commit checked out in the VM"
if [ -n "$COMMIT" ] && [[ $TESTED_SHA != "$COMMIT"* ]]; then
    die "the VM checked out $TESTED_SHA, not $COMMIT"
fi
log "checked out: $TESTED"
guest "$TMP/version" 30 version || die "the commit $TESTED_SHA has no tools/vm-acceptance-guest.sh, or it failed: $(last_error "$TMP/version")" \
    "This script only tests commits that have it."
[ "$(head -n 1 "$TMP/version")" = "emporium-vm-acceptance-guest $PROTOCOL" ] || die "the helper of the commit speaks \"$(head -c 80 "$TMP/version")\", this script speaks protocol $PROTOCOL" \
    "Run the tools/vm-acceptance.sh of the same commit (git checkout $TESTED_SHA here)."
guest "$RUN_DIR/status.txt" 60 status || log "the status of the VM could not be read: $(last_error "$RUN_DIR/status.txt")"
EMITTED_BEFORE=$(sed -n 's/^emitted_finished: //p' "$RUN_DIR/status.txt" | tr -dc '0-9')

stage "Building $TESTED_SHA in the VM (tools/build-mageia.sh build)"
build_started=$SECONDS
if ! guest "$TMP/build" 5400 build; then
    guest "$RUN_DIR/build.log" 60 show build.log || true
    die "the build failed in the VM: $(tail -n 3 "$TMP/build" | tr '\n' ' ' | cut -c 1-300)" "The whole log is build.log, next to the report."
fi
guest "$RUN_DIR/build.log" 60 show build.log || true
log "build: OK ($((SECONDS - build_started)) s)"

stage "Starting state (no KMines, no Flathub, one RPM update pending)"
guest "$RUN_DIR/state.txt" 1800 state || die "the starting state could not be set: $(last_error "$RUN_DIR/state.txt")"
sed 's/^/  /' "$RUN_DIR/state.txt"

# --- 5. The scenarios --------------------------------------------------------------------

number=0
for SCENARIO in "${WANTED[@]}"; do
    number=$((number + 1))
    run_scenario "$number"
    if [ "$SCENARIO" = pages-dark ]; then
        guest "$TMP/theme" 120 theme restore || log "the colour scheme of the start could not be applied again"
    fi
done
STAGE="end"
log ""
log "==> All scenarios were run"

