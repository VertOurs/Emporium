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
#   3. waits for the guest additions (/bin/true), reads the uid and the home
#      of the user (id -u and getent passwd, one line each, the same uid),
#      then waits for the Plasma session and its polkit agent, and keeps the
#      screen on and unlocked for the whole run (kwriteconfig6, then the
#      screen locker and PowerDevil read their settings again: nothing of the
#      snapshot changes, it is done again at every run); the run stops before
#      a scenario, and before the password is typed, when the screen of the
#      VM is locked (LockedHint of the session),
#   4. waits until the clone in the VM reaches origin (git ls-remote: after
#      the restore the link of the VM goes down and comes back), checks out
#      the commit (git fetch, up to 3 tries), builds it
#      (tools/build-mageia.sh build) and sets the starting state through
#      sudo -n,
#   5. runs each scenario of tools/tests/vm/ (Emporium started by
#      systemd-run --user, so that polkit shows its window in the session),
#      takes the pictures, types the password or presses Escape when the
#      scenario asks, and checks the system after each scenario; the
#      repositories of dnf that a scenario left changed are put back as at
#      the start (the scenario is KO), and the run stops when they cannot be,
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
#   - sudo without a password for that user, in /etc/sudoers.d/zz-recette,
#     made with visudo -f, holding "vertours ALL=(ALL) NOPASSWD: ALL" (a VM
#     for tests only). sudo reads /etc/sudoers.d in sorted lexical order and
#     the last rule that matches wins: a file named after the user (a rule
#     with the password) sorts after "90-recette" and would win over it;
#     "zz-recette" comes last. No "." in the name: sudo skips such files;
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
#   EMPORIUM_VM_WINDOW_WAIT       how long a password window is waited for
#                                 (960: Emporium itself waits for packagekitd
#                                 for up to 15 minutes before it sends a call)
#   EMPORIUM_VM_UNEXPECTED_WAIT   how long a password window that no scenario
#                                 asked for stays open before Escape (20)
#   EMPORIUM_VM_SCENARIO_TIMEOUT  how long a scenario may last (3600)
#   EMPORIUM_VM_BOOT_TIMEOUT      how long the start of the VM may last (300)
#   EMPORIUM_VM_NETWORK_TIMEOUT   how long the VM may take to reach origin
#                                 (GitHub) before the checkout (180)
#   EMPORIUM_VM_NETWORK_POLL      seconds between two tries of origin (3)
#   EMPORIUM_VM_FETCH_PAUSE       seconds between two tries of git fetch (10)
#   EMPORIUM_VM_LOCK_PAUSE        seconds between two reads of the lock (2)

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
VBOXMANAGE=${EMPORIUM_VM_VBOXMANAGE:-VBoxManage}
POLL=${EMPORIUM_VM_POLL_SECONDS:-1}
SHOT_PAUSE=${EMPORIUM_VM_SHOT_PAUSE:-0.8}
WINDOW_PAUSE=${EMPORIUM_VM_WINDOW_PAUSE:-1.5}
# V1 audit, V1-TST-03: not less patient than the program. Emporium waits for
# packagekitd for up to 15 minutes before it sends a call
# (PackageKitBusyPolicy.h, longestWaitMs), and the password window only comes
# once the call is sent; 90 s gave a KO in the owner's VM while the program
# did what it must (21 Dec.: packagekitd busy for 168 s, then a forced
# refresh of 183 s). A scenario may hold several such waits.
WINDOW_WAIT=${EMPORIUM_VM_WINDOW_WAIT:-960}
UNEXPECTED_WAIT=${EMPORIUM_VM_UNEXPECTED_WAIT:-20}
SCENARIO_TIMEOUT=${EMPORIUM_VM_SCENARIO_TIMEOUT:-3600}
BOOT_TIMEOUT=${EMPORIUM_VM_BOOT_TIMEOUT:-300}
NETWORK_TIMEOUT=${EMPORIUM_VM_NETWORK_TIMEOUT:-180}
NETWORK_POLL=${EMPORIUM_VM_NETWORK_POLL:-3}
FETCH_PAUSE=${EMPORIUM_VM_FETCH_PAUSE:-10}
LOCK_PAUSE=${EMPORIUM_VM_LOCK_PAUSE:-2}
# 2 since the first full run (18 Dec.): the helper counts the pending updates
# and lists the crashes with the time they happened; 3 since the second full
# run (19 Dec.): the helper keeps the repositories of dnf of the start and
# puts them back after a scenario ("repos check"); 4 since lot 17: the line
# LATE-PASSWORD, and the checks polkit-keep-one-hour and polkit-keep-off
PROTOCOL=4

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
# Flathub (its catalog is long to download), and last the one that changes a
# setting of polkit and waits for 5 minutes
SCENARIOS=(pages-light pages-dark updates-applet password-install-remove password-cancel
    group-nonfree maximized-remove lot14-buttons flathub-scope lot14-add-beta lot14-source-menu
    polkit-keep)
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
    "Lot 15, geste 10 : le mot de passe gardé 1 heure (réglage du paquet emporium-polkit-keep) : une seule fenêtre pour deux installations à plus de 5 minutes d'intervalle|polkit-keep"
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
# The reason of a stop in French, for the report, when the owner must act on it
STOP_REASON_FR=
STARTED=0
RUN_DIR=
TMP=$(mktemp -d)
declare -A VERDICT=()
# The search for the password (set by the checks of the password file)
LEAK_GREP=(grep -F)
PASSWORD_SHORT=0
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
# fetch_origin OUTPUT [REF]: git fetch origin [REF] in the VM, up to 3 tries,
# FETCH_PAUSE seconds apart: a network that has just come back may still
# fail once. Each failed try goes to events.txt.
fetch_origin() {
    local output=$1 try code
    shift
    for try in 1 2 3; do
        code=0
        grun "$output" 900 /usr/bin/git -C "$GUEST_TREE" fetch --quiet origin "$@" || code=$?
        [ "$code" != 0 ] || return 0
        log "git fetch origin${*:+ $*}, try $try of 3: code $code, $(raw_call "$output")"
        [ "$try" = 3 ] || sleep "$FETCH_PAUSE"
    done
    return 1
}

# What a command of the VM prints is data. A value (the uid, the home, the
# session, the keyboard, the commit, a count, an answer of the helper) is
# taken only from an output of exactly one line in the expected form, never
# by keeping some characters of the whole output: on the first run in the
# VM (18 Dec.), "tr -dc 0-9" on the output of "id -u" gave the uid
# 100010001000 ("First run on the VM" in docs/internal/STATE.md).
#
# one_line FILE PATTERN: prints the content of FILE when it is one line (its
# line feed or not), 1 KiB at most, without a NUL byte, that matches the
# extended regular expression PATTERN (anchored by the caller); else status 1
one_line() {
    local file=$1 pattern=$2 size content
    size=$(wc -c < "$file" 2> /dev/null) || return 1
    { [ "$size" -ge 1 ] && [ "$size" -le 1024 ]; } || return 1
    [ "$(LC_ALL=C tr -d '\000' < "$file" | wc -c)" -eq "$size" ] || return 1
    content=$(
        cat "$file"
        printf x
    )
    content=${content%x}
    content=${content%$'\n'}
    [[ $content != *$'\n'* ]] || return 1
    [[ $content =~ $pattern ]] || return 1
    printf '%s\n' "$content"
}
# escaped FILE: the bytes of FILE on one line, for events.txt and the report:
# "..." (N bytes), as in C (\n a line feed, \xHH a byte that is not
# printable ASCII), the first 160 bytes
escaped() {
    local byte out='' char size
    size=$(wc -c < "$1" 2> /dev/null) || size=0
    for byte in $(od -An -v -tx1 -N 160 "$1" 2> /dev/null); do
        case $byte in
            0a) out+='\n' ;;
            0d) out+='\r' ;;
            09) out+='\t' ;;
            5c) out+="\\\\" ;;
            22) out+='\"' ;;
            2[0-9a-f] | [3-6][0-9a-f] | 7[0-9a-e])
                printf -v char '%b' "\\x$byte"
                out+=$char
                ;;
            *) out+="\\x$byte" ;;
        esac
    done
    [ "$size" -le 160 ] || out+='...'
    printf '"%s" (%s bytes)' "$out" "$size"
}
# raw_call OUTPUT: what the last call printed, escaped: its output, and its
# error output when there is one
raw_call() {
    printf 'output %s' "$(escaped "$1")"
    if [ -s "$1.err" ]; then printf ', error output %s' "$(escaped "$1.err")"; fi
}

# log_lines PREFIX FILE...: each line of the files (text of the VM) in
# events.txt and the terminal, 10 lines a file and 300 characters a line at
# most, without the control characters
log_lines() {
    local prefix=$1 file line
    shift
    for file in "$@"; do
        [ -s "$file" ] || continue
        while IFS= read -r line; do
            log "$prefix$(printf '%s' "${line:0:300}" | LC_ALL=C tr -d '\000-\037\177')"
        done < <(head -n 10 "$file")
    done
}

# --- The screen of the VM ------------------------------------------------------------------

# On the first full run (18 Dec.) Plasma locked the screen 5 minutes after
# the restore (no key and no mouse: the scenarios type nothing) and turned it
# off 60 s later: 34 pictures of 39 showed the lock screen or a black screen,
# and a password typed by keyboardputfile went into the lock screen.
GUEST_SESSION=
LOCKED=
# read_locked_hint: LockedHint of the session (logind; the screen locker of
# Plasma sets it when it locks, logind.cpp of kscreenlocker 6.5.5) into
# LOCKED, "yes" or "no"; status 1 when it is not one line yes or no after 3
# tries, 2 s apart (each failed try goes to events.txt)
read_locked_hint() {
    local try
    LOCKED=
    for try in 1 2 3; do
        [ "$try" = 1 ] || sleep "$LOCK_PAUSE"
        if grun "$TMP/locked" 20 /usr/bin/loginctl show-session "$GUEST_SESSION" --property=LockedHint --value; then
            LOCKED=$(one_line "$TMP/locked" '^(yes|no)$') || LOCKED=
            [ -z "$LOCKED" ] || return 0
        fi
        log "  LockedHint of session $GUEST_SESSION not read (try $try of 3): $(raw_call "$TMP/locked")"
    done
    return 1
}
# stop_locked WHEN WHEN_FR REASON REASON_FR: the stop of a run whose screen
# is locked, or whose lock cannot be read. The scenario under way is KO,
# with the reason in French; the trap powers the VM off and writes the report.
stop_locked() {
    local when=$1 when_fr=$2 reason=$3 reason_fr=$4
    STOP_REASON_FR="$reason_fr : le passage est arrêté $when_fr. Aucun mot de passe n'est tapé quand l'écran est verrouillé : il irait dans l'écran de verrouillage. Les scénarios qui suivent ne sont pas joués."
    if [ -n "${SCENARIO:-}" ] && [ -n "${SDIR:-}" ] && [ -d "$SDIR" ]; then
        VERDICT[$SCENARIO]=KO
        printf '%s : passage arrêté %s\n' "$reason_fr" "$when_fr" >> "$SDIR/reasons.txt"
    fi
    die "$reason: the run stops $when; no password is typed while the screen is locked (it would go into the lock screen)" \
        "The screen is kept on and unlocked at the start of the run (stage \"Keeping the screen of the VM on and unlocked\"):" \
        "something locked it since. Look at the VM, then run this again; give the archive of this run to a session."
}
# guard_unlocked WHEN WHEN_FR: stops the run unless LockedHint says "no"
guard_unlocked() {
    local when=$1 when_fr=$2
    if ! read_locked_hint; then
        stop_locked "$when" "$when_fr" "the lock state of the screen of the VM (LockedHint of session $GUEST_SESSION) could not be read" \
            "L'état de verrouillage de l'écran de la VM n'a pas pu être lu"
    fi
    if [ "$LOCKED" != no ]; then
        stop_locked "$when" "$when_fr" "the screen of the VM is locked (LockedHint=yes, session $GUEST_SESSION)" "L'écran de la VM est verrouillé"
    fi
}
# die_screen REASON: the screen of the VM could not be kept on and unlocked
die_screen() {
    STOP_REASON_FR="L'écran de la VM n'a pas pu être tenu allumé et déverrouillé (raison ci-dessus, en anglais) : sans cela, Plasma verrouille l'écran 5 minutes après la dernière touche et un passage complet ne vaut rien."
    die "$1" \
        "Without it, Plasma locks the screen of the VM 5 minutes after the last key, and a full run is worth nothing (18 Dec.)." \
        "In the VM, by hand: System Settings, Screen Locking: lock automatically off; Power Management: no dimming, screen never turned off; then take the snapshot again."
}
# screen_setting FILE KEY GROUP...: KEY=false in GROUP of FILE, in ~/.config
# of the user. Two groups are a group inside a group: kwriteconfig6 opens
# each --group inside the one before (kwriteconfig.cpp of KConfig 6.22,
# "use repeatedly for nested groups"). Then read back: kwriteconfig6 does
# not check that its file was written (it ignores what sync() returns).
screen_setting() {
    local file=$1 key=$2 code=0 label groups=() group
    shift 2
    label=$(printf '[%s]' "$@")
    for group in "$@"; do groups+=(--group "$group"); done
    grun "$TMP/kwrite" 20 /usr/bin/kwriteconfig6 --file "$file" "${groups[@]}" --key "$key" --type bool false || code=$?
    [ "$code" = 0 ] || die_screen "kwriteconfig6 could not write $key=false in $label of $file in the VM: code $code, $(raw_call "$TMP/kwrite")"
    grun "$TMP/kread" 20 /usr/bin/kreadconfig6 --file "$file" "${groups[@]}" --key "$key" || code=$?
    one_line "$TMP/kread" '^false$' > /dev/null \
        || die_screen "$key in $label of $file is not false after kwriteconfig6: kreadconfig6 code $code, $(raw_call "$TMP/kread")"
}
# screen_call OUTPUT SERVICE OBJECT INTERFACE METHOD: a method without
# arguments on the session bus of the user; stops the run when it fails
screen_call() {
    local output=$1 code=0
    shift
    grun "$output" 30 /usr/bin/busctl --user call "$@" || code=$?
    [ "$code" = 0 ] || die_screen "busctl --user call $* failed in the VM: code $code, $(raw_call "$output")"
}

# --- The scenarios ---------------------------------------------------------------------------

# The log of a scenario is written by Emporium in the VM, and by anything that
# writes to its error output: it is data, not orders. Only these lines are
# read, with fixed verbs and checked arguments; nothing of them is run.
#   SHOT: <name>                 a picture of the whole screen
#   PASSWORD: wait|type|cancel   the password window: wait for it and leave
#                                it open, type the password, or press Escape
#   HOST: <check>                a check of the host: kmines-running,
#                                flathub-system, rootcerts-up-to-date,
#                                polkit-keep-one-hour, polkit-keep-off
#   WINDOWS: <min>-<max>         the password windows the gesture expects
#   LATE-PASSWORD: <seconds>     a window nobody asked for that opens this
#                                long or longer after the last password typed
#                                is right too, polkit no longer keeps the
#                                answer (late_window())
#   JUDGE: <text>                a point a person judges on a picture
#   ERROR: <text>                an error message Emporium showed (its
#                                window "Update Issue", or the one of the
#                                Updates page): the scenario is KO
#   RESULT: <text>               the verdict of the scenario itself, read
#                                whatever its length (its first 300 characters)
# A picture asked for while an error window of Emporium is open says so:
# "SHOT: <name> sheet"; the report marks it (not for the README).
# Every request (SHOT, PASSWORD, HOST) is answered with one word in the file
# build-vm-acceptance/ack/<number> of the tree, that the scenario waits for.
PROTOCOL_LINE='^qml: vm: (SHOT|PASSWORD|HOST|WINDOWS|LATE-PASSWORD|JUDGE|ERROR): (.{1,2000})$'
MAX_REQUESTS=100

note() {
    printf '%s\n' "$*" >> "$SDIR/notes.txt"
    log "  $*"
}
screenshot() {
    SHOTS=$((SHOTS + 1))
    local file
    file=$SDIR/$(printf '%02d' "$SHOTS")-$1.png
    LAST_SHOT=$(basename "$file" .png)
    if "$VBOXMANAGE" controlvm "$VM" screenshotpng "$file" < /dev/null > "$TMP/shot" 2>&1; then
        log "  picture: $(basename "$file")"
    else
        note "KO: the picture $1 could not be taken: $(last_error "$TMP/shot")"
    fi
}
ack() {
    guest "$TMP/ack" 30 ack "$SCENARIO" "$1" "$2" || note "KO: the answer $1 ($2) could not be written in the VM: $(last_error "$TMP/ack")"
}
# state_of OUTPUT: reads the first line of an answer of "poll" of the helper,
# "STATE <running|ended|gone> <code|-> <windows>", into RUN_STATE, RUN_CODE
# and BEGUN; status 1, and nothing changed, when it is not such a line
STATE_LINE='^STATE (running|ended|gone) (-|[0-9]{1,8}) (0|[1-9][0-9]{0,5})$'
state_of() {
    local first
    first=$(head -n 1 "$1" 2> /dev/null | head -c 100) || return 1
    [[ $first =~ $STATE_LINE ]] || return 1
    RUN_STATE=${BASH_REMATCH[1]}
    RUN_CODE=${BASH_REMATCH[2]}
    BEGUN=${BASH_REMATCH[3]}
}
# Reads the state of the scenario without its log: the number of password
# windows (BEGUN) and whether Emporium still runs (RUN_STATE)
poll_state() {
    if guest "$TMP/state" 60 poll "$SCENARIO" 999999999999; then
        state_of "$TMP/state" || log "  poll: not a state line: $(escaped "$TMP/state")"
    fi
}
# type_password: the password of the file, typed in the window SEEN
type_password() {
    # Never into the lock screen: stops the run when the screen is locked
    guard_unlocked "before the password of window $SEEN of $SCENARIO" "avant de taper le mot de passe (fenêtre $SEEN de $SCENARIO)"
    # Read before the keys: polkit keeps the answer from a moment that comes after
    TYPED_AT=$SECONDS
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
}
# late_window: a window has just opened that no request waits for. Status 0
# when it is right and was answered: the scenario said LATE-PASSWORD, and at
# least that many seconds went by since the last password typed, so polkit
# asks again (auth_admin_keep: 300 s, docs/POLKIT.md). On 22 Dec. the second
# click of group-nonfree came 5 min 24 s after the password: its window was
# closed with Escape and the scenario was KO, although polkit and Emporium
# did what they must (lot 17, point 4). The password is typed, one window
# more is expected, and the delay starts again: never two windows in a row.
late_window() {
    local since
    [ -n "$LATE_AFTER" ] && [ -n "$TYPED_AT" ] || return 1
    since=$((SECONDS - TYPED_AT))
    [ "$since" -ge "$LATE_AFTER" ] || return 1
    SEEN=$((SEEN + 1))
    sleep "$WINDOW_PAUSE"
    screenshot "password-late-$SEEN"
    log "  window $SEEN opened $since s after the last password: polkit keeps it $LATE_AFTER s, it asks again"
    printf 'ok: window %s opened %s s after the last password typed; polkit keeps it %s s, so it asks again: password typed, one window more expected\n' \
        "$SEEN" "$since" "$LATE_AFTER" >> "$SDIR/host-checks.txt"
    type_password
    [ -z "$WINDOWS_MAX" ] || WINDOWS_MAX=$((WINDOWS_MAX + 1))
}
password() {
    local verb=$1 waited=0
    if [ "$verb" = wait ] || [ "$SEEN" -le "$HANDLED" ]; then
        poll_state
        while [ "${BEGUN:-0}" -le "$SEEN" ]; do
            if [ "$waited" -ge "$WINDOW_WAIT" ] || [ "$RUN_STATE" != running ]; then
                # The text starts with "no password window": report() tells this note from the others by it
                if [ "$RUN_STATE" != running ]; then
                    note "no password window within $waited s after \"PASSWORD: $verb\": Emporium is no longer running ($RUN_STATE); expected: the window of polkit that asks for the password"
                else
                    note "no password window within $waited s after \"PASSWORD: $verb\"; expected: the window of polkit that asks for the password, which comes once Emporium has sent its call to PackageKit (it waits for a busy packagekitd for up to 15 minutes)"
                fi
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
            type_password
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
# answer_of OUTPUT: the answer of a check of the helper, one line "yes",
# "yes (after N s)", "yes (expires in N min)" or "no"; "unreadable" for
# anything else
answer_of() {
    one_line "$1" '^(yes|no)( \((after [0-9]{1,3} s|expires in [0-9]{1,3} min)\))?$' || echo unreadable
}
host_check() {
    local answer
    case $1 in
        kmines-running)
            guest "$TMP/check" 90 host-check "$SCENARIO" kmines-running || true
            answer=$(answer_of "$TMP/check")
            if [[ $answer == yes* ]]; then
                sleep "$SHOT_PAUSE"
                sleep "$SHOT_PAUSE"
                screenshot kmines
                printf 'ok: KMines runs (%s)\n' "$answer" >> "$SDIR/host-checks.txt"
                guest "$TMP/check-stop" 60 host-check "$SCENARIO" kmines-stop || true
                ack "$REQUESTS" yes
            elif [ "$answer" = no ]; then
                printf 'MISMATCH: KMines does not run 30 s after "Launch"\n' >> "$SDIR/host-checks.txt"
                ack "$REQUESTS" no
            else
                printf 'MISMATCH: kmines-running, the answer is not one line yes or no: %s\n' "$(escaped "$TMP/check")" >> "$SDIR/host-checks.txt"
                ack "$REQUESTS" no
            fi
            ;;
        flathub-system | rootcerts-up-to-date | polkit-keep-one-hour | polkit-keep-off)
            guest "$TMP/check" 300 host-check "$SCENARIO" "$1" || true
            answer=$(answer_of "$TMP/check")
            if [[ $answer == yes* ]]; then
                printf 'ok: %s%s\n' "$1" "${answer#yes}" >> "$SDIR/host-checks.txt"
                ack "$REQUESTS" yes
            elif [ "$answer" = no ]; then
                printf 'MISMATCH: %s\n' "$1" >> "$SDIR/host-checks.txt"
                ack "$REQUESTS" no
            else
                printf 'MISMATCH: %s, the answer is not one line yes or no: %s\n' "$1" "$(escaped "$TMP/check")" >> "$SDIR/host-checks.txt"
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
    # The verdict of the scenario, whatever the length of its line: on the
    # second full run (19 Dec.), "RESULT: FAIL (11 of 17 checks): ..." was 2601
    # characters long (the messages of the failures copied whole), did not
    # match PROTOCOL_LINE, and the report said "no line RESULT". Only its
    # start is kept, without the control characters (text of the VM).
    if [[ ${line:0:17} == "qml: vm: RESULT: " ]]; then
        RESULT_LINE=$(printf '%s' "${line:17:300}" | LC_ALL=C tr -d '\000-\037\177')
        return 0
    fi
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
            if [[ $argument =~ ^([a-z0-9-]{1,40})( sheet)?$ ]]; then
                sleep "$SHOT_PAUSE"
                screenshot "${BASH_REMATCH[1]}"
                if [ -n "${BASH_REMATCH[2]}" ]; then
                    printf '%s\n' "$LAST_SHOT" >> "$SDIR/sheet-shots.txt"
                    log "  (an error window of Emporium is open on it)"
                fi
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
        LATE-PASSWORD)
            if [[ $argument =~ ^[1-9][0-9]{0,3}$ ]]; then LATE_AFTER=$argument; fi
            ;;
        JUDGE) [ "$(wc -l < "$SDIR/judge.txt")" -ge 20 ] || printf '%s\n' "${argument:0:400}" >> "$SDIR/judge.txt" ;;
        ERROR)
            # Text of the VM: its control characters dropped, the terminal shows it
            argument=$(printf '%s' "${argument:0:400}" | LC_ALL=C tr -d '\000-\037\177')
            [ "$(wc -l < "$SDIR/errors.txt")" -ge 20 ] || printf '%s\n' "$argument" >> "$SDIR/errors.txt"
            log "  Emporium showed an error: ${argument:0:200}"
            ;;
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

# updates_alone: before updates-applet, whether the update of rootcerts is
# the only one pending. "Update All" installs every update: with others
# pending (54 on the first full run, 18 Dec.) the scenario would update the
# VM for real in the middle of the run. The helper writes one line "other
# pending updates: N" (prepare.txt); anything else counts as unknown. When it
# is not 0, Emporium is not started, and the scenario is KO with the reason.
updates_alone() {
    local line others
    line=$(grep -a -E -x 'other pending updates: (0|[1-9][0-9]{0,5})' "$SDIR/prepare.txt" | head -n 2)
    if [[ $line =~ ^other\ pending\ updates:\ ([0-9]+)$ ]]; then
        others=${BASH_REMATCH[1]}
        [ "$others" != 0 ] || return 0
        printf "la VM a %s autre(s) mise(s) à jour en attente : la mettre à jour (dnf upgrade) et refaire l'instantané ; « Tout mettre à jour » n'a pas été pressé, le scénario n'a pas été joué\n" \
            "$others" > "$SDIR/reasons.txt"
        note "KO: the VM has $others other pending update(s): updates-applet is not run (\"Update All\" would update the VM for real); update the VM (dnf upgrade) and take the snapshot again"
    else
        printf "le nombre des autres mises à jour en attente n'a pas pu être lu (prepare.txt) : « Tout mettre à jour » n'a pas été pressé, le scénario n'a pas été joué\n" > "$SDIR/reasons.txt"
        note "KO: the count of the other pending updates could not be read in prepare.txt: updates-applet is not run"
    fi
    VERDICT[$SCENARIO]=KO
    log "  verdict: KO (Emporium not started)"
    return 1
}

# The repositories of dnf after a scenario (second full run, 19 Dec.:
# group-nonfree stopped with one of the four non-free repositories turned on,
# and the scenarios after it ran with it on). The helper compares the
# repositories on, and the files of /etc/yum.repos.d, with those it kept at
# the starting state, puts the files of the start back when they differ, and
# says so in one last line "GUARD same|files-restored|restored|not-restored|
# unknown" (repos.txt, text of the VM: only that line is read, the others
# are shown, escaped). Other repositories on at the end: the scenario is KO,
# with what changed; still not as at the start once put back: KO, and the run
# stops after this scenario (REPOS_STOP), the next ones would run with other
# repositories. The verdict of the guard goes to repos-reason.txt (judge()).
REPOS_STOP=0
repos_guard() {
    local code=0 line guard changed
    : > "$SDIR/repos-reason.txt"
    guest "$SDIR/repos.txt" 240 repos check || code=$?
    log_lines "  repositories of dnf: " "$SDIR/repos.txt"
    line=$(grep -a -E -x 'GUARD (same|files-restored|restored|not-restored|unknown)' "$SDIR/repos.txt" | head -n 2 || true)
    if [[ $line =~ ^GUARD\ ([a-z-]+)$ ]]; then
        guard=${BASH_REMATCH[1]}
    else
        guard=unknown
        log "  repos check: not one line GUARD (code $code): $(raw_call "$SDIR/repos.txt")"
    fi
    # What changed, from the first comparison (before the files were put back)
    changed=$(sed '/^after the files of the start were put back:$/q' "$SDIR/repos.txt" | grep -a -E -x '(on now, off at the start|off now, on at the start): [A-Za-z0-9._: -]{1,2000}' | head -n 2 \
        | sed 's/^on now, off at the start: /actifs à la fin et pas au départ : /; s/^off now, on at the start: /actifs au départ et plus à la fin : /' \
        | cut -c 1-300 | tr '\n' ';' | sed 's/;$//; s/;/ ; /g' || true)
    case $guard in
        same)
            printf 'ok: the repositories of dnf on at the end are those of the start\n' >> "$SDIR/host-checks.txt"
            ;;
        files-restored)
            printf 'ok: the repositories of dnf on at the end are those of the start (files of /etc/yum.repos.d rewritten, put back as at the start)\n' >> "$SDIR/host-checks.txt"
            # Not a problem of the scenario: the same repositories on (not a note, which makes it KO)
            log "  the files of /etc/yum.repos.d were rewritten by $SCENARIO (the same repositories on): put back as at the start"
            ;;
        restored)
            printf 'ok: after the files of the start were put back, the repositories of dnf on are those of the start\n' >> "$SDIR/host-checks.txt"
            printf "les dépôts de dnf actifs à la fin du scénario ne sont pas ceux du départ (%s) : l'outil a remis les fichiers .repo du départ, les dépôts actifs sont de nouveau ceux du départ (vérifié)\n" \
                "${changed:-détail dans « Les dépôts de dnf après le scénario »}" > "$SDIR/repos-reason.txt"
            log "  the repositories of dnf were changed by $SCENARIO: put back as at the start (checked)"
            ;;
        not-restored)
            printf 'MISMATCH: the repositories of dnf are not those of the start, even after the files of the start were put back\n' >> "$SDIR/host-checks.txt"
            printf "les dépôts de dnf actifs à la fin du scénario ne sont pas ceux du départ (%s), et ils ne le sont toujours pas après la remise des fichiers .repo du départ : le passage s'arrête après ce scénario\n" \
                "${changed:-détail dans « Les dépôts de dnf après le scénario »}" > "$SDIR/repos-reason.txt"
            REPOS_STOP=1
            ;;
        *)
            printf 'MISMATCH: the repositories of dnf could not be compared with those of the start\n' >> "$SDIR/host-checks.txt"
            printf "l'état des dépôts de dnf n'a pas pu être comparé avec celui du départ (détail dans « Les dépôts de dnf après le scénario ») : rien ne prouve que les scénarios suivants tournent avec les dépôts du départ\n" > "$SDIR/repos-reason.txt"
            ;;
    esac
}
# stop_repos: the run stops after a scenario whose repositories could not be put back
stop_repos() {
    STOP_REASON_FR="Les dépôts de dnf de la VM n'ont pas pu être remis comme au départ après le scénario $SCENARIO (détail dans son paragraphe) : les scénarios suivants ne sont pas joués, ils tourneraient avec d'autres dépôts que ceux du départ."
    die "the repositories of dnf in the VM are not those of the start after $SCENARIO, even after the files of the start were put back: the next scenarios are not run" \
        "What the VM said is in repos.txt of the scenario, and in the report. Look at /etc/yum.repos.d in the VM (dnf repolist --enabled)."
}

# run_scenario NUMBER: one scenario, then the guard of the repositories of dnf
# (also when Emporium was not started: a starting state may have failed half
# way); the run stops here when they could not be put back
run_scenario() {
    REPOS_STOP=0
    play_scenario "$1"
    if [ ! -f "$SDIR/repos.txt" ]; then
        # Not played to its end: its verdict is KO already
        repos_guard
        if [ -s "$SDIR/repos-reason.txt" ]; then
            cat "$SDIR/repos-reason.txt" >> "$SDIR/reasons.txt"
            VERDICT[$SCENARIO]=KO
        fi
    fi
    [ "$REPOS_STOP" = 0 ] || stop_repos
}

play_scenario() {
    local number=$1 offset=0 processed=0 total started failures=0 line unasked_since=0 poll_error
    SDIR=$RUN_DIR/$(printf '%02d' "$number")-$SCENARIO
    mkdir -p "$SDIR"
    : > "$SDIR/notes.txt"
    : > "$SDIR/judge.txt"
    : > "$SDIR/host-checks.txt"
    : > "$SDIR/errors.txt"
    : > "$SDIR/sheet-shots.txt"
    : > "$SDIR/emporium.log"
    SHOTS=0 REQUESTS=0 SEEN=0 HANDLED=0 TYPED=0 CANCELLED=0 BEGUN=0
    TYPED_AT='' LATE_AFTER=''
    WINDOWS_MIN='' WINDOWS_MAX='' RESULT_LINE='' RUN_STATE=running RUN_CODE=-
    stage "Scenario $SCENARIO ($number of ${#WANTED[@]})"
    guard_unlocked "before the scenario $SCENARIO" "avant le scénario $SCENARIO"
    if ! guest "$SDIR/prepare.txt" 1800 prepare "$SCENARIO"; then
        note "KO: the starting state could not be set: $(last_error "$SDIR/prepare.txt")"
        VERDICT[$SCENARIO]=KO
        return
    fi
    sed 's/^/  /' "$SDIR/prepare.txt"
    if [ "$SCENARIO" = updates-applet ] && ! updates_alone; then
        return
    fi
    if ! guest "$SDIR/start.txt" 120 start "$SCENARIO"; then
        note "KO: Emporium could not be started: $(last_error "$SDIR/start.txt")"
        guest "$TMP/stop" 60 stop "$SCENARIO" || true
        VERDICT[$SCENARIO]=KO
        return
    fi
    sed 's/^/  /' "$SDIR/start.txt"
    started=$SECONDS
    while :; do
        poll_error=
        if ! guest "$TMP/poll" 60 poll "$SCENARIO" "$offset"; then
            poll_error=$(last_error "$TMP/poll")
        elif ! state_of "$TMP/poll"; then
            # Not even the log is taken: the first line says where it starts
            poll_error="the answer does not start with a state line: $(head -c 100 "$TMP/poll" > "$TMP/poll-head"; escaped "$TMP/poll-head")"
            log "  poll: $poll_error"
        fi
        if [ -z "$poll_error" ]; then
            failures=0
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
            [ "$failures" -lt 5 ] || { note "KO: the log could not be read 5 times in a row: $poll_error"; break; }
        fi
        [ "$RUN_STATE" = running ] || break
        if [ "${BEGUN:-0}" -gt "$SEEN" ]; then
            # Judged once, when it is first seen: one that opened too early
            # does not become right by staying open
            if [ "$unasked_since" = 0 ] && late_window; then
                continue
            fi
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
    repos_guard
    judge
}

# The verdict of one scenario: OK, KO, or JUGER (the checks pass and a
# picture is to be judged by a person)
# The crashes already given to a scenario ("time pid"), the scenarios played
# in order, and the start and the end of each one (the start of Emporium and
# the end of its checks, clock of the VM, the line WINDOW of after.txt)
declare -A CRASH_SEEN=()
declare -A SCENARIO_START=()
declare -A SCENARIO_END=()
PLAYED=()
# attribute_crashes FILE CURRENT: the lines "CRASH <time> <pid> <signal>
# <program>" of FILE (the helper, crash_list) not seen yet, each one written
# to crashes.txt of the scenario that ran at the time of the crash. A crash
# written in the journal after the checks of its own scenario (the first
# full run, 18 Dec.) is found by the next ones and goes back to its
# scenario, which becomes KO. Before the first scenario, or between two
# (a starting state): in events.txt only. CURRENT ("" at the end): the
# scenario that gets the crashes when its window is not known.
attribute_crashes() {
    local file=$1 current=$2 line time pid signal program owner name dir when
    while IFS= read -r line; do
        [[ $line =~ ^CRASH\ ([0-9]{1,12})\ ([0-9]{1,10})\ ([A-Z0-9-]{1,12})\ (.{1,300})$ ]] || continue
        time=${BASH_REMATCH[1]} pid=${BASH_REMATCH[2]} signal=${BASH_REMATCH[3]}
        program=$(printf '%s' "${BASH_REMATCH[4]}" | LC_ALL=C tr -d '\000-\037\177')
        [ -z "${CRASH_SEEN["$time $pid"]:-}" ] || continue
        CRASH_SEEN["$time $pid"]=1
        when=$(date -d "@$time" '+%H:%M:%S' 2> /dev/null || echo "$time")
        owner=
        if [ -n "$current" ] && [ -z "${SCENARIO_START[$current]:-}" ]; then
            owner=$current
        else
            for name in "${PLAYED[@]}"; do
                if [ -n "${SCENARIO_START[$name]:-}" ] && [ "${SCENARIO_START[$name]}" -le "$time" ] && [ "$time" -le "${SCENARIO_END[$name]}" ]; then
                    owner=$name
                fi
            done
        fi
        if [ -z "$owner" ]; then
            log "  crash outside the scenarios (before the first one, or in a starting state), not counted: $program (pid $pid, $signal) at $when"
            continue
        fi
        dir=$(scenario_dir "$owner")
        [ -n "$dir" ] || continue
        printf '%s à %s (pid %s, %s)\n' "$program" "$when" "$pid" "$signal" >> "$dir/crashes.txt"
        log "  crash of $program (pid $pid, $signal) at $when: scenario $owner"
        if [ "$owner" != "$current" ]; then
            # Its verdict is already given: it becomes KO, with the reason
            printf 'plantage pendant le scénario, trouvé après ses vérifications (heure du plantage) : %s à %s (pid %s, %s)\n' \
                "$program" "$when" "$pid" "$signal" >> "$dir/reasons.txt"
            VERDICT[$owner]=KO
            log "  (found after the checks of $owner: $owner is now KO)"
        fi
    done < <(grep -a -E '^CRASH ' "$file" 2> /dev/null | head -n 200)
}

judge() {
    local reasons=() validated failed emitted errors window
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
    # The repositories of dnf (repos_guard): its own reason, said in full
    if [ -s "$SDIR/repos-reason.txt" ]; then
        reasons+=("$(head -n 1 "$SDIR/repos-reason.txt")")
    fi
    # The other checks of the host (the one of the repositories has its reason above)
    if grep '^MISMATCH' "$SDIR/host-checks.txt" | grep -q -v 'repositories of dnf'; then
        reasons+=("une vérification de l'hôte a échoué")
    fi
    # The error windows of Emporium (VmScenario.qml): never a PASS with one
    if [ -s "$SDIR/errors.txt" ]; then
        reasons+=("Emporium a montré $(wc -l < "$SDIR/errors.txt") message(s) d'erreur (liste ci-dessous) ; le premier : $(head -n 1 "$SDIR/errors.txt" | cut -c 1-300)")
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
    # The line after the heading, alone and a number; else unknown
    emitted=$(sed -n '/^== packagekitd: assertion emitted_finished/{n;p;}' "$SDIR/after.txt" 2> /dev/null || true)
    [[ $emitted =~ ^(0|[1-9][0-9]{0,8})$ ]] || emitted=
    if [ -n "$emitted" ] && [ -n "${EMITTED_BEFORE:-}" ] && [ "$emitted" -gt "$EMITTED_BEFORE" ]; then
        reasons+=("packagekitd s'est arrêté sur l'assertion emitted_finished ($((emitted - EMITTED_BEFORE)) fois)")
    fi
    [ -z "$emitted" ] || EMITTED_BEFORE=$emitted
    # The crashes, each one given to the scenario that ran at the time of the crash
    window=$(grep -a -E -x 'WINDOW [0-9]{1,12} [0-9]{1,12}' "$SDIR/after.txt" 2> /dev/null | head -n 2 || true)
    if [[ $window =~ ^WINDOW\ ([0-9]+)\ ([0-9]+)$ ]]; then
        SCENARIO_START[$SCENARIO]=${BASH_REMATCH[1]}
        SCENARIO_END[$SCENARIO]=${BASH_REMATCH[2]}
    else
        log "  after.txt has not one line WINDOW: the new crashes are given to $SCENARIO"
    fi
    PLAYED+=("$SCENARIO")
    attribute_crashes "$SDIR/after.txt" "$SCENARIO"
    if [ -s "$SDIR/crashes.txt" ]; then
        reasons+=("plantage pendant le scénario (heure du plantage) : $(head -n 3 "$SDIR/crashes.txt" | tr '\n' ';' | sed 's/;$//; s/;/ ; /g')")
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
    done < <(find "$RUN_DIR" -type f ! -name '*.png' -print0 | xargs -0 -r env LC_ALL=C "${LEAK_GREP[@]}" -l -f "$PASSWORD_FILE" -- 2> /dev/null || true)
}
# report_text REPORT: the text of the report searched for the password. The
# pictures are left out (base64 holds any short string by chance). With a
# short password, so are the parts that the script writes alone: the head
# (its style: "top", "font", "border") and the tags ("pre", "src", "code");
# every value inside a tag is also in the text (names of scenarios and of
# pictures), and the escaped characters are read back as they were.
report_text() {
    if [ "$PASSWORD_SHORT" = 1 ]; then
        sed -E 's/data:image\/[a-z]+;base64,[A-Za-z0-9+\/=]*//g' "$1" | sed -e '1,/<\/style>/d' -e 's/<[^>]*>/ /g' \
            -e 's/&lt;/</g' -e 's/&gt;/>/g' -e 's/&quot;/"/g' -e 's/&rsquo;/\x27/g' -e 's/&amp;/\&/g'
    else
        sed -E 's/data:image\/[a-z]+;base64,[A-Za-z0-9+\/=]*//g' "$1"
    fi
}
# The search, as the report says it
leak_check_label() {
    if [ "$PASSWORD_SHORT" = 1 ]; then
        echo "comme mot entier (<code>grep -w -F</code>), car il a moins de 8 caractères : seul ou entre des espaces ou des signes, il est trouvé ; collé à d&rsquo;autres lettres, chiffres ou « _ », il ne l&rsquo;est pas"
    else
        echo "partout, même au milieu d&rsquo;un mot (<code>grep -F</code>)"
    fi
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
        if [ -n "$STOP_REASON_FR" ]; then
            printf '<p class="ko"><strong>%s</strong></p>\n' "$(printf '%s' "$STOP_REASON_FR" | escape)"
        fi
        printf '<p>Mot de passe cherché dans les fichiers écrits et dans ce rapport : %s.</p>\n' "$(leak_check_label)"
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
            if [ -s "$dir/errors.txt" ]; then
                echo '<p><strong>Messages d&rsquo;erreur montrés par Emporium</strong> (fenêtre « Problème de mises à jour », ou celle de l&rsquo;onglet Mises à jour) :</p><pre>'
                escape < "$dir/errors.txt"
                echo '</pre>'
            fi
            for shot in "$dir"/*.png; do
                [ -f "$shot" ] || continue
                printf '<p>%s' "$(basename "$shot" .png)"
                if [ -f "$dir/sheet-shots.txt" ] && grep -q -x -F -- "$(basename "$shot" .png)" "$dir/sheet-shots.txt"; then
                    printf ' <span class="ko">(une fenêtre d&rsquo;erreur d&rsquo;Emporium est ouverte sur cette capture : ne pas la prendre pour le README)</span>'
                fi
                printf '<br>'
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
            # The guard of the repositories of dnf, when they were not as at the start
            if [ -s "$dir/repos.txt" ] && ! grep -q -x 'GUARD same' "$dir/repos.txt"; then
                echo '<p><strong>Les dépôts de dnf après le scénario</strong> (comparés avec ceux du départ, puis remis ; texte de la VM, en anglais) :</p><pre>'
                head -n 30 "$dir/repos.txt" | cut -c 1-300 | escape
                echo '</pre>'
            fi
            if [ -s "$dir/after.txt" ]; then
                echo '<details><summary>Le système après le scénario</summary><pre>'
                head -n 80 "$dir/after.txt" | cut -c 1-300 | escape
                echo '</pre></details>'
            fi
        done
        echo '<h2>Préparation</h2>'
        for item in status.txt state.txt theme-restore.txt theme-restore.txt.err; do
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
    if report_text "$report" | LC_ALL=C "${LEAK_GREP[@]}" -q -f "$PASSWORD_FILE"; then
        rm -f "$report"
        echo "DELETED: the report held the password; nothing was archived. The logs are in $RUN_DIR." >&2
        if [ "$PASSWORD_SHORT" = 1 ]; then
            echo "A short password that is a common word may be a word of the report itself: then choose another one." >&2
        fi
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
# The search for the password in the files written and in the report. From
# 8 characters: everywhere, even inside a word (grep -F). Shorter: as a
# whole word only (grep -w -F: not preceded or followed by a letter, a digit
# or "_"): inside other words, 3 letters are in most logs by chance, and the
# file, or the report, would be deleted for nothing. A short password typed
# into a field shows as a word of its own; typed after other text, it is not
# found (the limit of this choice, said in the report).
if [ "$password_length" -lt 8 ]; then
    LEAK_GREP=(grep -w -F)
    PASSWORD_SHORT=1
    log "Note: the password is short ($password_length characters): the files written are searched for it as a whole word only (grep -w); a file that holds it as a word, by chance, is deleted."
else
    LEAK_GREP=(grep -F)
    PASSWORD_SHORT=0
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
until grun "$TMP/true" 20 /bin/true; do
    [ $((SECONDS - started)) -lt "$BOOT_TIMEOUT" ] || die "guestcontrol does not answer after $BOOT_TIMEOUT s: $(last_error "$TMP/true")" \
        "Are the guest additions installed and running in the snapshot? Is the password of $GUEST_USER the one of the file?"
    sleep 3
done
log "guestcontrol answers after $((SECONDS - started)) s; its first answer (/bin/true): code 0, $(raw_call "$TMP/true")"

stage "The uid and the home of $GUEST_USER in the VM"

# The uid and the home: "id -u" must print one line of digits, and that
# number must be the third field of the one line of "getent passwd USER".
# Up to 5 tries, 2 s apart; the output of every try of "id -u" goes to
# events.txt, escaped, whatever it is.
GUEST_UID=
GUEST_HOME=
PASSWD_LINE="^$GUEST_USER:[^:]*:([0-9]{1,10}):[0-9]{1,10}:[^:]*:(/[A-Za-z0-9._/-]{1,200}):[^:]*\$"
for attempt in 1 2 3 4 5; do
    [ "$attempt" = 1 ] || sleep 2
    id_code=0
    grun "$TMP/id" 20 /usr/bin/id -u || id_code=$?
    log "id -u, try $attempt: code $id_code, $(raw_call "$TMP/id")"
    passwd_code=0
    grun "$TMP/passwd" 20 /usr/bin/getent passwd "$GUEST_USER" || passwd_code=$?
    uid=
    entry=
    if [ "$id_code" = 0 ]; then uid=$(one_line "$TMP/id" '^[0-9]{1,10}$') || uid=; fi
    if [ "$passwd_code" = 0 ]; then entry=$(one_line "$TMP/passwd" "$PASSWD_LINE") || entry=; fi
    if [ "$id_code" != 0 ]; then
        log "  not accepted: id -u failed"
    elif [ -z "$uid" ]; then
        log "  not accepted: not one line of digits"
    elif [ -z "$entry" ]; then
        log "  not accepted: getent passwd $GUEST_USER: code $passwd_code, $(raw_call "$TMP/passwd")"
    else
        [[ $entry =~ $PASSWD_LINE ]]
        if [ "${BASH_REMATCH[1]}" = "$uid" ]; then
            GUEST_UID=$uid
            GUEST_HOME=${BASH_REMATCH[2]}
            break
        fi
        log "  not accepted: getent passwd $GUEST_USER gives the uid ${BASH_REMATCH[1]}"
    fi
done
[ -n "$GUEST_UID" ] || die "the uid of $GUEST_USER could not be read in the VM (5 tries): id -u printed $(escaped "$TMP/id"), getent passwd $(escaped "$TMP/passwd")" \
    "Accepted: \"id -u\" prints one line of digits, the uid of the line of \"getent passwd $GUEST_USER\"." \
    "The output of every try is in events.txt. Give the archive of this run to a session."
GUEST_TREE=${GUEST_TREE:-$GUEST_HOME/Emporium}
# What a program of the session needs to reach systemd --user and the session bus
GUEST_ENV=(--putenv "HOME=$GUEST_HOME" --putenv "XDG_RUNTIME_DIR=/run/user/$GUEST_UID"
    --putenv "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$GUEST_UID/bus")
log "uid $GUEST_UID (the same in getent passwd), home $GUEST_HOME, tree $GUEST_TREE"

grun "$TMP/sudo" 30 /usr/bin/sudo -n true || die "sudo -n true fails in the VM: $(last_error "$TMP/sudo")" \
    "In the VM, as root: visudo -f /etc/sudoers.d/zz-recette, write" \
    "  $GUEST_USER ALL=(ALL) NOPASSWD: ALL" \
    "then take a new snapshot (a VM for tests only). The name: sudo reads /etc/sudoers.d in" \
    "sorted lexical order and the last rule that matches wins; zz-recette comes after a file named after the user."

stage "Waiting for the Plasma session and its polkit agent"
started=$SECONDS
session=
seen="no answer yet"
while :; do
    session=
    if grun "$TMP/display" 20 /usr/bin/loginctl show-user "$GUEST_USER" --property=Display --value; then
        session=$(one_line "$TMP/display" '^[A-Za-z0-9]{1,32}$') || session=
        seen="Display $(escaped "$TMP/display")"
    fi
    # One property a call, each its value alone on one line
    if [ -n "$session" ] && grun "$TMP/type" 20 /usr/bin/loginctl show-session "$session" --property=Type --value \
        && grun "$TMP/active" 20 /usr/bin/loginctl show-session "$session" --property=Active --value; then
        session_type=$(one_line "$TMP/type" '^[a-z0-9]{1,20}$') || session_type=
        session_active=$(one_line "$TMP/active" '^[a-z]{1,10}$') || session_active=
        seen="$seen, Type $(escaped "$TMP/type"), Active $(escaped "$TMP/active")"
        if [[ $session_type =~ ^(wayland|x11)$ ]] && [ "$session_active" = yes ]; then break; fi
    fi
    [ $((SECONDS - started)) -lt "$BOOT_TIMEOUT" ] || die "no active graphical session of $GUEST_USER after $BOOT_TIMEOUT s (last answers: $seen)" \
        "Is the automatic login of $GUEST_USER on, or was the snapshot taken with the session open?"
    sleep 3
done
log "session $session: Type=$session_type Active=$session_active"
started=$SECONDS
until grun "$TMP/agent" 20 /usr/bin/pgrep -u "$GUEST_UID" -f polkit-kde-authentication-agent-1; do
    [ $((SECONDS - started)) -lt "$BOOT_TIMEOUT" ] || die "the polkit agent of Plasma does not run after $BOOT_TIMEOUT s (pgrep -u $GUEST_UID)" \
        "Without it no password window can show (/usr/libexec/polkit-kde-authentication-agent-1)."
    sleep 3
done
log "polkit agent of Plasma: running"
GUEST_SESSION=$session

stage "Keeping the screen of the VM on and unlocked"
# At every run: the snapshot is restored each time, and stays as it is. The
# tree of the VM is still at the commit of the snapshot here, which may not
# have the helper: system programs only. Read in the sources of Plasma 6.5.5:
# kscreenlocker (settings/kscreenlockersettings.kcfg: kscreenlockerrc,
# [Daemon] Autolock, default true, Timeout 5 minutes; the method configure
# of org.kde.screensaver, object /ScreenSaver of org.freedesktop.ScreenSaver,
# calls KSldApp::configure(), which reads the file again and drops the idle
# timeout when Autolock is false); PowerDevil (PowerDevilProfileSettings.kcfg:
# powerdevilrc, [AC][Display] DimDisplayWhenIdle and TurnOffDisplayWhenIdle,
# default true: on AC, dimmed after 300 s, off after 600 s; the profile of a
# computer without a battery is AC, Core::loadProfile(); the method
# refreshStatus of org.kde.Solid.PowerManagement reads the file again and
# loads the profile again, as its settings module does after a save).
if ! read_locked_hint; then
    die_screen "the lock state of the screen of the VM (LockedHint of session $GUEST_SESSION) could not be read: $(raw_call "$TMP/locked")"
fi
if [ "$LOCKED" = yes ]; then
    STOP_REASON_FR="L'écran de la VM est déjà verrouillé juste après la remise à l'instantané (LockedHint=yes) : l'instantané a été pris écran verrouillé. Démarrer la VM, déverrouiller l'écran, refaire l'instantané, puis relancer."
    die "the screen of the VM is already locked right after the restore (LockedHint=yes, session $GUEST_SESSION): the snapshot was taken with the screen locked" \
        "Start the VM, unlock the screen, take the snapshot \"$SNAPSHOT\" again, then run this again."
fi
screen_setting kscreenlockerrc Autolock Daemon
screen_setting powerdevilrc DimDisplayWhenIdle AC Display
screen_setting powerdevilrc TurnOffDisplayWhenIdle AC Display
screen_call "$TMP/configure" org.freedesktop.ScreenSaver /ScreenSaver org.kde.screensaver configure
screen_call "$TMP/refresh" org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement org.kde.Solid.PowerManagement refreshStatus
log "screen kept on: lock off, dimming off, screen off off (kscreenlockerrc [Daemon] Autolock, powerdevilrc [AC][Display] DimDisplayWhenIdle and TurnOffDisplayWhenIdle: false, read back; configure and refreshStatus called); LockedHint: $LOCKED"

stage "Keyboard of the session"
# LAYOUTS: "fr" or "fr,us", one line; the first layout is the one typed with
LAYOUTS='[A-Za-z0-9_-]{1,32}(,[A-Za-z0-9_-]{0,32}){0,8}'
layout=
if grun "$TMP/kxkbrc" 20 /usr/bin/kreadconfig6 --file kxkbrc --group Layout --key LayoutList; then
    if layout=$(one_line "$TMP/kxkbrc" "^$LAYOUTS\$"); then
        layout=${layout%%,*}
    else
        layout=
        # An empty key prints an empty line: nothing to say then
        if grep -q . "$TMP/kxkbrc"; then log "kreadconfig6 LayoutList: not one line of layouts: $(raw_call "$TMP/kxkbrc")"; fi
    fi
fi
if [ -z "$layout" ] && grun "$TMP/localectl" 20 /usr/bin/localectl status; then
    # A report of several lines: the one line "X11 Layout: ..." of it
    grep -E '^ *X11 Layout:' "$TMP/localectl" > "$TMP/x11-layout" || true
    if layout=$(one_line "$TMP/x11-layout" "^ *X11 Layout: *$LAYOUTS\$"); then
        layout=$(sed -E 's/^ *X11 Layout: *//; s/,.*//' <<< "$layout")
    else
        layout=
        log "localectl status: not one line \"X11 Layout\": $(escaped "$TMP/x11-layout")"
    fi
fi
layout=${layout:-unknown}
log "first keyboard layout: $layout"
if [ "$layout" != us ] && [ "$PASSWORD_NEUTRAL" = 0 ]; then
    die "the keyboard of the VM is \"$layout\", not \"us\", and the password holds a character that moves on it" \
        "VBoxManage types with the keys of a US keyboard: on AZERTY, a and q, z and w are swapped, m gives \",\", the digits need Shift, the punctuation moves." \
        "Give the user of the VM a password made of these letters only: b c d e f g h i j k l n o p r s t u v x y," \
        "write it in the password file, take a new snapshot, and run this again."
fi

# --- 4. The network, the commit, the build, the starting state ----------------------------

stage "Waiting for the network of the VM"
# Restoring a snapshot taken with the VM on makes its link go down and come
# back: on the second run in the VM (18 Dec.), the DNS answered through IPv6
# after about 7 s, the IPv4 address and its default route came after about
# 17 s, and git fetch, sent before, failed. github.com is reached over IPv4
# only. So, until EMPORIUM_VM_NETWORK_TIMEOUT: one "git ls-remote" of origin
# every EMPORIUM_VM_NETWORK_POLL seconds; its code 0 proves that the clone
# reaches origin. Only that code is used: what it prints (git in the VM,
# from origin) goes escaped to events.txt, its first 160 bytes, one line for
# a failed try at most every 15 s. The tree is still at the commit of the
# snapshot, which may not have the helper: system programs only. git in
# English (LC_ALL=C, so that its error fits the first bytes kept), and never
# a prompt for a password (GIT_TERMINAL_PROMPT=0, git(1)).
if [ -n "$BRANCH" ]; then probe=(--heads origin "$BRANCH"); else probe=(origin HEAD); fi
started=$SECONDS
tries=0
said=
while :; do
    tries=$((tries + 1))
    net_code=0
    grun "$TMP/network" 20 /usr/bin/env LC_ALL=C GIT_TERMINAL_PROMPT=0 /usr/bin/git -C "$GUEST_TREE" ls-remote "${probe[@]}" || net_code=$?
    [ "$net_code" != 0 ] || break
    if [ -z "$said" ] || [ $((SECONDS - said)) -ge 15 ]; then
        log "network: origin not reachable yet after $((SECONDS - started)) s (try $tries): code $net_code, $(raw_call "$TMP/network")"
        said=$SECONDS
    fi
    if [ $((SECONDS - started)) -ge "$NETWORK_TIMEOUT" ]; then
        # What the VM has: IPv4 addresses, routes, DNS servers (ip is in /usr/sbin)
        grun "$TMP/ip-addr" 20 /usr/sbin/ip -4 -br addr || true
        grun "$TMP/ip-route" 20 /usr/sbin/ip -4 route || true
        grun "$TMP/resolv" 20 /bin/cat /etc/resolv.conf || true
        die "origin (GitHub) is not reachable from the VM after $((SECONDS - started)) s ($tries tries of git ls-remote; the last one: code $net_code, $(raw_call "$TMP/network")); in the VM: ip -4 -br addr: $(raw_call "$TMP/ip-addr"); ip -4 route: $(raw_call "$TMP/ip-route"); /etc/resolv.conf: $(raw_call "$TMP/resolv")" \
            "The VM needs the network to fetch $REF: an IPv4 address and a default route (github.com is reached over IPv4 only)." \
            "Check the network adapter of the VM in VirtualBox (attached to NAT, cable connected), then, in the VM, ip -4 addr and the network service." \
            "If the network only comes up late, wait longer: EMPORIUM_VM_NETWORK_TIMEOUT=600 bash tools/vm-acceptance.sh ..."
    fi
    sleep "$NETWORK_POLL"
done
log "network: GitHub reachable after $((SECONDS - started)) s (try $tries); git ls-remote: $(raw_call "$TMP/network")"

stage "Checking out $REF in the VM"
grun "$TMP/status" 60 /usr/bin/git -C "$GUEST_TREE" status --porcelain --untracked-files=no || die "git status failed in $GUEST_TREE: $(last_error "$TMP/status")"
[ ! -s "$TMP/status" ] || die "the clone in the VM has changes that are not committed: $(tr '\n' ' ' < "$TMP/status" | cut -c 1-200)" \
    "This script does not throw them away: commit them, or take the snapshot again from a clean clone."
if [ -n "$BRANCH" ]; then
    fetch_origin "$TMP/fetch" "$BRANCH" || die "git fetch origin $BRANCH failed in the VM (3 tries): $(last_error "$TMP/fetch")"
    grun "$TMP/checkout" 120 /usr/bin/git -C "$GUEST_TREE" checkout --quiet --detach FETCH_HEAD || die "git checkout failed in the VM: $(last_error "$TMP/checkout")"
else
    fetch_origin "$TMP/fetch" || die "git fetch origin failed in the VM (3 tries): $(last_error "$TMP/fetch")"
    if ! grun "$TMP/checkout" 120 /usr/bin/git -C "$GUEST_TREE" checkout --quiet --detach "$COMMIT"; then
        fetch_origin "$TMP/fetch" "$COMMIT" || die "the commit $COMMIT is not on origin (git fetch failed in the VM, 3 tries): $(last_error "$TMP/fetch")" "Push it first."
        grun "$TMP/checkout" 120 /usr/bin/git -C "$GUEST_TREE" checkout --quiet --detach FETCH_HEAD || die "git checkout of $COMMIT failed in the VM: $(last_error "$TMP/checkout")"
    fi
fi
grun "$TMP/head" 30 /usr/bin/git -C "$GUEST_TREE" log -1 --format='%H %s' || die "git log failed in the VM"
TESTED=$(one_line "$TMP/head" '^[0-9a-f]{40}( .*)?$') || die "could not read the commit checked out in the VM: git log printed $(escaped "$TMP/head")"
TESTED=${TESTED:0:300}
TESTED_SHA=${TESTED%% *}
if [ -n "$COMMIT" ] && [[ $TESTED_SHA != "$COMMIT"* ]]; then
    die "the VM checked out $TESTED_SHA, not $COMMIT"
fi
log "checked out: $TESTED"
guest "$TMP/version" 30 version || die "the commit $TESTED_SHA has no tools/vm-acceptance-guest.sh, or it failed: $(last_error "$TMP/version")" \
    "This script only tests commits that have it."
helper_version=$(one_line "$TMP/version" '^emporium-vm-acceptance-guest [0-9]{1,4}$') \
    || die "the helper of the commit answers $(escaped "$TMP/version") to \"version\", not one line \"emporium-vm-acceptance-guest N\""
[ "$helper_version" = "emporium-vm-acceptance-guest $PROTOCOL" ] || die "the helper of the commit speaks \"$helper_version\", this script speaks protocol $PROTOCOL" \
    "Run the tools/vm-acceptance.sh of the same commit (git checkout $TESTED_SHA here)."
guest "$RUN_DIR/status.txt" 60 status || log "the status of the VM could not be read: $(last_error "$RUN_DIR/status.txt")"
# A count in a report of several lines: one line "emitted_finished: N", else unknown
EMITTED_BEFORE=$(sed -n 's/^emitted_finished: //p' "$RUN_DIR/status.txt" 2> /dev/null || true)
if ! [[ $EMITTED_BEFORE =~ ^(0|[1-9][0-9]{0,8})$ ]]; then
    log "status: not one line \"emitted_finished: N\"; the crashes of packagekitd are not counted"
    EMITTED_BEFORE=
fi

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
pending_line=$(grep -a -E -x 'other pending updates: (0|[1-9][0-9]{0,5})' "$RUN_DIR/state.txt" | head -n 2)
if [[ $pending_line =~ ^other\ pending\ updates:\ ([0-9]+)$ ]]; then
    log "other pending updates at the start: ${BASH_REMATCH[1]}"
    if [ "${BASH_REMATCH[1]}" != 0 ]; then
        log "Note: with other updates pending, updates-applet is not run (KO); update the VM (dnf upgrade) and take the snapshot again"
    fi
else
    log "other pending updates at the start: not read (state.txt)"
fi
# The repositories of dnf kept by the helper, that each scenario is compared with
repos_line=$(grep -a -E -x 'repositories on at the start: [0-9]{1,4} \([A-Za-z0-9._: -]{0,4000}\)' "$RUN_DIR/state.txt" | head -n 1 | cut -c 1-300 || true)
if [ -n "$repos_line" ]; then
    log "$repos_line"
else
    log "repositories on at the start: not kept by the helper (state.txt); each scenario will be KO for it"
fi

# --- 5. The scenarios --------------------------------------------------------------------

number=0
for SCENARIO in "${WANTED[@]}"; do
    number=$((number + 1))
    run_scenario "$number"
    if [ "$SCENARIO" = pages-dark ]; then
        # The session in a light scheme again for the next pictures. What the helper says
        # (and the error of plasma-apply-colorscheme) goes to theme-restore.txt, archived,
        # and to events.txt, line by line
        theme_code=0
        guest "$RUN_DIR/theme-restore.txt" 120 theme restore || theme_code=$?
        if [ "$theme_code" != 0 ]; then
            log "the colour scheme of the start could not be applied again (code $theme_code); what the VM said:"
        fi
        log_lines "colour scheme after pages-dark: " "$RUN_DIR/theme-restore.txt" "$RUN_DIR/theme-restore.txt.err"
    fi
done
if [ "${#PLAYED[@]}" -gt 0 ]; then
    stage "Crashes written in the journal after the checks of their scenario"
    if guest "$RUN_DIR/crashes-end.txt" 180 crashes; then
        attribute_crashes "$RUN_DIR/crashes-end.txt" ""
    else
        log "the crashes of the end could not be read: $(last_error "$RUN_DIR/crashes-end.txt")"
    fi
fi
STAGE="end"
log ""
log "==> All scenarios were run"

