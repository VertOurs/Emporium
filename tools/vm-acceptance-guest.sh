#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# The part of tools/vm-acceptance.sh that runs inside the Mageia 10 VM, one
# command at a time, through "VBoxManage guestcontrol run", as the user of
# the Plasma session. It is the copy of the commit under test: the host
# checks it out first, then asks for "version" and stops if it does not
# speak the same protocol. Not meant to be run by hand, but harmless to:
# "status" and "version" change nothing.
#
# Usage: tools/vm-acceptance-guest.sh COMMAND [ARGUMENTS]
#   version                      the protocol it speaks
#   status                       sudo, session, agent, keyboard, environment
#   build                        tools/build-mageia.sh build, log in the run directory
#   state                        the starting state of a run (sudo -n): no
#                                KMines, no Flathub, one RPM update pending;
#                                the count of the other pending updates; the
#                                repositories of dnf of the start kept
#   prepare SCENARIO             the starting state of one scenario
#   start SCENARIO               polkit at the level "info", the recorder of
#                                the password windows, then Emporium
#   packagekit-free              waits until packagekitd is free (what the
#                                start of a scenario does first), and says so
#   poll SCENARIO OFFSET         one line "STATE <running|ended|gone> <code>
#                                <windows>", then the log from byte OFFSET
#   ack SCENARIO NUMBER WORD     the answer to the request NUMBER of the scenario
#   host-check SCENARIO CHECK    kmines-running, kmines-stop, flathub-system,
#                                rootcerts-up-to-date, polkit-keep-one-hour,
#                                polkit-keep-off
#   stop SCENARIO                stops Emporium and the recorder
#   after SCENARIO               what the system says after the scenario
#   crashes                      the crashes of the boot, with their time
#   repos check                  after a scenario: the repositories of dnf
#                                compared with those of the start, and put
#                                back when they differ (sudo -n)
#   theme light|dark|restore     the colour scheme of the session
#   show SCENARIO FILE | show build.log
#                                prints a file of the run (fixed names)
#
# Everything it writes goes to <tree>/build-vm-acceptance/. Only the user of
# the tree can write there. Root (sudo -n) is used for: dnf, flatpak
# --system, journalctl, the level of polkitd, the recorder of the password
# windows (busctl monitor of the system bus), the files of
# /etc/yum.repos.d put back after a scenario that changed them, and the
# setting of polkitd that polkit-keep turns on in /run and takes away.

set -euo pipefail

PROTOCOL=4
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
RUN=$ROOT/build-vm-acceptance
FLATHUB=https://dl.flathub.org/repo/flathub.flatpakrepo
SCRIPTS=$ROOT/tools/tests/vm
BACKENDS=packagekit-backend,flatpak-backend
MONITOR_UNIT=emporium-vm-acceptance-monitor

# guestcontrol gives a short environment: what the commands below need
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
USER_ID=$(id -u)
USER_NAME=$(id -un)
if [ -z "${HOME:-}" ]; then
    HOME=$(getent passwd "$USER_NAME" | cut -d: -f6)
    export HOME
fi
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$USER_ID}
export DBUS_SESSION_BUS_ADDRESS=${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}

fail() {
    printf 'vm-acceptance-guest: %s\n' "$*" >&2
    exit 1
}

# The arguments come from the host script; they are checked all the same
scenario_name() {
    [[ ${1:-} =~ ^[a-z0-9-]{1,40}$ ]] || fail "not a scenario name: ${1:-}"
    [ -f "$SCRIPTS/$1.qml" ] || fail "no scenario $1 in tools/tests/vm/"
    printf '%s' "$1"
}

unit_of() { printf 'emporium-vm-%s' "$1"; }

say() { printf '%s\n' "$*"; }

# --- Starting states (dnf and flatpak --system through sudo -n) --------------

# root LOG COMMAND...: the command as root, its output in a log of the user
root() {
    local log=$1
    shift
    # shellcheck disable=SC2024  # the log belongs to the user on purpose
    sudo -n "$@" > "$log" 2>&1
}

rpm_absent() {
    local package
    for package in "$@"; do
        if rpm -q "$package" > /dev/null 2>&1; then
            root "$RUN/dnf-$package.log" dnf remove -y "$package" || fail "dnf remove $package failed (see $RUN/dnf-$package.log)"
            say "removed the RPM $package"
            PACKAGES_CHANGED=1
        fi
    done
}
rpm_installed() {
    local package
    for package in "$@"; do
        if ! rpm -q "$package" > /dev/null 2>&1; then
            root "$RUN/dnf-$package.log" dnf install -y "$package" || fail "dnf install $package failed (see $RUN/dnf-$package.log)"
            say "installed the RPM $package"
            PACKAGES_CHANGED=1
        fi
    done
}
remote_absent() {
    local remote=$1
    if flatpak --user remotes --columns=name 2> /dev/null | grep -q -x -F "$remote"; then
        flatpak --user remote-delete --force "$remote" > /dev/null 2>&1 || fail "could not remove the remote $remote of the user"
        say "removed the Flatpak remote $remote of the user"
    fi
    if flatpak --system remotes --columns=name 2> /dev/null | grep -q -x -F "$remote"; then
        sudo -n flatpak --system remote-delete --force "$remote" > /dev/null 2>&1 || fail "could not remove the remote $remote of the system"
        say "removed the Flatpak remote $remote of the system"
    fi
}
flatpak_app_absent() {
    local id=$1
    if flatpak --user list --app --columns=application 2> /dev/null | grep -q -x -F "$id"; then
        flatpak --user uninstall -y --noninteractive "$id" > /dev/null 2>&1 || fail "could not remove the Flatpak $id of the user"
        say "removed the Flatpak $id of the user"
    fi
    if flatpak --system list --app --columns=application 2> /dev/null | grep -q -x -F "$id"; then
        sudo -n flatpak --system uninstall -y --noninteractive "$id" > /dev/null 2>&1 || fail "could not remove the Flatpak $id of the system"
        say "removed the Flatpak $id of the system"
    fi
}
flathub_for_user() {
    if flatpak --system remotes --columns=name 2> /dev/null | grep -q -x flathub; then
        sudo -n flatpak --system remote-delete --force flathub > /dev/null 2>&1 || fail "could not remove the remote flathub of the system"
    fi
    if ! flatpak --user remotes --columns=name 2> /dev/null | grep -q -x flathub; then
        flatpak --user remote-add --if-not-exists flathub "$FLATHUB" > /dev/null 2>&1 || fail "could not add Flathub for the user"
        say "added the Flatpak remote flathub for the user"
    fi
    # Its catalog on the disk before the start, as on the bench (tools/check-real.sh)
    flatpak --user update --appstream flathub > "$RUN/flatpak-appstream.log" 2>&1 || fail "could not download the catalog of Flathub (see $RUN/flatpak-appstream.log)"
}
# dnf check-upgrade: code 100 when an update is pending
update_pending() {
    local rc=0
    sudo -n dnf -q check-upgrade "$1" > /dev/null 2>&1 || rc=$?
    [ "$rc" = 100 ]
}
# The names of the packages that have an update, one a line, sorted (dnf5
# repoquery --upgrades; checked on the bench, dnf5 5.4.0.0)
pending_names() {
    sudo -n dnf -q repoquery --upgrades --queryformat '%{name}\n' 2> "$RUN/dnf-pending.err" | LC_ALL=C sort -u
}
rootcerts_pending() {
    if update_pending rootcerts; then
        say "an update of rootcerts is pending"
        return
    fi
    pending_names > "$RUN/pending-before" || : > "$RUN/pending-before"
    root "$RUN/dnf-rootcerts.log" dnf downgrade -y rootcerts || fail "dnf downgrade rootcerts failed (see $RUN/dnf-rootcerts.log)"
    PACKAGES_CHANGED=1
    if update_pending rootcerts; then
        say "rootcerts put back to an older version: an update is pending"
    else
        fail "no update of rootcerts is pending, even after dnf downgrade"
    fi
    # What the downgrade made pending (rootcerts, and what it took along): not "other" updates
    if pending_names > "$RUN/pending-after"; then
        LC_ALL=C comm -13 "$RUN/pending-before" "$RUN/pending-after" > "$RUN/pending-ours"
        say "made pending by dnf downgrade rootcerts: $(tr '\n' ' ' < "$RUN/pending-ours")"
    fi
}
# The updates pending other than rootcerts and what its downgrade made
# pending: "Update All" of updates-applet would install them, a real update
# of the VM in the middle of a run (first full run, 18 Dec.: 54 updates
# known). One line "other pending updates: N" (the host reads it), then their
# first names; "unknown" when dnf could not list them.
pending_report() {
    local others
    if ! pending_names > "$RUN/pending-now"; then
        say "other pending updates: unknown (dnf repoquery --upgrades failed: $(head -c 300 "$RUN/dnf-pending.err" | tr '\n' ' '))"
        return
    fi
    [ -f "$RUN/pending-ours" ] || : > "$RUN/pending-ours"
    others=$(LC_ALL=C comm -23 "$RUN/pending-now" "$RUN/pending-ours" | grep -v -x -F rootcerts || true)
    say "other pending updates: $(printf '%s' "$others" | grep -c . || true)"
    if [ -n "$others" ]; then
        say "other pending updates, the first 20: $(printf '%s\n' "$others" | head -n 20 | tr '\n' ' ')"
    fi
}
# PackageKit keeps what it knew of the packages: after dnf changed them, the
# next client starts a new daemon (D-Bus activation)
restart_packagekit() {
    if [ "${PACKAGES_CHANGED:-0}" = 1 ]; then
        sudo -n systemctl stop packagekit.service > /dev/null 2>&1 || true
        say "stopped packagekit: the next start of Emporium starts it again"
    fi
}
nonfree_report() {
    local on
    on=$(dnf -q repolist --enabled 2> /dev/null | awk '{print $1}' | grep -c -E 'nonfree' || true)
    say "non-free repositories on at the start: $on (the scenario expects 0)"
}

# --- The repositories of dnf: one guard for every scenario -------------------

# On the second full run in the VM (19 Dec.), group-nonfree stopped after it
# had turned on one of the four non-free repositories (mageia-x86_64-tainted),
# and the scenarios after it ran with that repository on. PackageKit 1.3.5,
# backend dnf5, role RepoEnable (backends/dnf5/dnf5-backend-thread.cpp of the
# source package of Mageia 10, whose two patches do not touch the backend):
# repo->enable() or disable(), then libdnf5::ConfigParser reads the file of
# the repository (repo->get_repo_file_path()), sets "enabled" in its section
# and writes the whole file back. On Mageia 10 these files are
# /etc/yum.repos.d/*.repo (package mageia-repos; the other directories of
# reposdir, /etc/distro.repos.d and /usr/share/dnf5/repos.d, hold none). So
# "state" keeps a copy of these files and the list of the repositories on,
# and "repos check", after each scenario, puts the files of the start back
# when they differ.
REPOS_DIR=/etc/yum.repos.d
REPOS_START=$RUN/repos-start

# enabled_repos: the ids of the repositories dnf has on, one a line, sorted
# (dnf5 5.4: "repolist --enabled --json" writes one object per repository,
# its "id" among its keys; checked on the bench). Status 1 when dnf fails or
# lists none.
enabled_repos() {
    local list
    list=$(dnf -q repolist --enabled --json 2> "$RUN/repolist.err" | grep -o -E '"id" *: *"[A-Za-z0-9._:-]{1,100}"' \
        | sed -E 's/^"id" *: *"//; s/"$//' | LC_ALL=C sort -u) || return 1
    [ -n "$list" ] || return 1
    printf '%s\n' "$list"
}
# repo_sums DIRECTORY: "SHA256  NAME" of each .repo file of the directory, sorted
repo_sums() {
    (cd "$1" && sha256sum -- *.repo) | LC_ALL=C sort -k 2
}
repos_save() {
    rm -rf "$REPOS_START"
    mkdir -p "$REPOS_START/files"
    cp -p -- "$REPOS_DIR"/*.repo "$REPOS_START/files/" || return 1
    repo_sums "$REPOS_START/files" > "$REPOS_START/sums" || return 1
    enabled_repos > "$REPOS_START/enabled" || return 1
}
# The names of the .repo files that are not as at the start: changed, added
# or gone (from the two lists of sums, written here)
repo_files_changed() {
    awk 'NR == FNR { start[$2] = $1; next } { now[$2] = $1 }
         END { for (f in start) if (now[f] != start[f]) print f; for (f in now) if (!(f in start)) print f }' \
        "$REPOS_START/sums" "$RUN/repos-sums-now" | LC_ALL=C sort -u
}
# PackageKit with no transaction running or ready (GetTransactionList,
# src/pk-scheduler.c of PackageKit 1.3.5: the transactions committed and not
# finished), 60 s at most: a RepoEnable still at work would write a file after
# the check. A daemon that does not run is not started (--auto-start=no).
packagekit_idle() {
    local waited reply=
    for waited in $(seq 0 60); do
        if ! reply=$(busctl --system --auto-start=no call org.freedesktop.PackageKit /org/freedesktop/PackageKit \
            org.freedesktop.PackageKit GetTransactionList 2> /dev/null); then
            say "PackageKit: not running"
            return
        fi
        if [ "$reply" = "ao 0" ]; then
            say "PackageKit: no transaction (after $waited s)"
            return
        fi
        sleep 1
    done
    say "PackageKit: still at work after 60 s ($(printf '%s' "$reply" | head -c 200)); compared all the same"
}
# V1 audit, V1-TST-03: a scenario starts once packagekitd is free. In the
# owner's VM (21 Dec.) packagekitd was busy for 168 s when the scenario
# started: a refresh another program had asked for (the applet of Mageia at
# the start of the session), during which the daemon answers no call
# (PackageKit 1.3.5, dnf5). Emporium waits for it, up to 15 minutes; the
# scenarios used to give up before. Free: the daemon does not run (Emporium
# starts it), or it answers within 5 s that it has no transaction. Waits
# EMPORIUM_VM_PACKAGEKIT_WAIT seconds at most (900, the longest wait of
# Emporium), then starts all the same. One line says how it ended.
PACKAGEKIT_WAIT=${EMPORIUM_VM_PACKAGEKIT_WAIT:-900}
packagekit_free() {
    local started=$SECONDS owner reply
    while :; do
        owner=$(busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner s org.freedesktop.PackageKit 2> /dev/null || true)
        if [ "$owner" = "b false" ]; then
            say "guest: PackageKit does not run (after $((SECONDS - started)) s): Emporium starts it"
            return
        fi
        reply=$(busctl --system --auto-start=no --timeout=5 call org.freedesktop.PackageKit /org/freedesktop/PackageKit \
            org.freedesktop.PackageKit GetTransactionList 2> /dev/null || true)
        if [ "$reply" = "ao 0" ]; then
            say "guest: PackageKit is free: it answers and has no transaction (after $((SECONDS - started)) s)"
            return
        fi
        if [ $((SECONDS - started)) -ge "$PACKAGEKIT_WAIT" ]; then
            say "guest: PackageKit is still busy after $((SECONDS - started)) s (its answer: $(printf '%s' "${reply:-none within 5 s}" | head -c 120)): the scenario starts all the same"
            return
        fi
        sleep 2
    done
}
# repos_compare: the differences with the start, in lines "on now, off at the
# start: …", "off now, on at the start: …", "files not as at the start: …";
# status 0 when the repositories on are those of the start, 1 otherwise (2
# when they cannot be read). REPOS_FILES: the files that differ.
repos_compare() {
    local on off
    REPOS_FILES=
    if ! enabled_repos > "$RUN/repos-now"; then
        say "the repositories on could not be read (dnf repolist: $(head -c 300 "$RUN/repolist.err" | tr '\n' ' '))"
        return 2
    fi
    repo_sums "$REPOS_DIR" > "$RUN/repos-sums-now" 2> /dev/null || : > "$RUN/repos-sums-now"
    REPOS_FILES=$(repo_files_changed | tr '\n' ' ')
    REPOS_FILES=${REPOS_FILES% }
    on=$(LC_ALL=C comm -13 "$REPOS_START/enabled" "$RUN/repos-now" | tr '\n' ' ')
    off=$(LC_ALL=C comm -23 "$REPOS_START/enabled" "$RUN/repos-now" | tr '\n' ' ')
    say "repositories on: $(wc -l < "$RUN/repos-now") (at the start: $(wc -l < "$REPOS_START/enabled"))"
    [ -z "$on" ] || say "on now, off at the start: ${on% }"
    [ -z "$off" ] || say "off now, on at the start: ${off% }"
    [ -z "$REPOS_FILES" ] || say "files not as at the start: $REPOS_FILES"
    [ -z "$on$off" ]
}
# The files of the start back (sudo -n), the files added removed; packagekit
# stopped first, so that it writes nothing meanwhile and reads them again at
# its next start (the next start of Emporium starts it, D-Bus activation)
repos_restore() {
    local file
    sudo -n systemctl stop packagekit.service > /dev/null 2>&1 || true
    for file in $REPOS_FILES; do
        # Names from the lists of sums written above; checked all the same
        [[ $file =~ ^[A-Za-z0-9._-]{1,100}\.repo$ ]] || { say "not a name of a .repo file: $(printf '%s' "$file" | head -c 100)"; return 1; }
        if [ -f "$REPOS_START/files/$file" ]; then
            sudo -n cp --preserve=mode,timestamps -- "$REPOS_START/files/$file" "$REPOS_DIR/$file" || return 1
            say "put back: $REPOS_DIR/$file, as at the start"
        else
            sudo -n rm -f -- "$REPOS_DIR/$file" || return 1
            say "removed: $REPOS_DIR/$file, not there at the start"
        fi
    done
    say "stopped packagekit: it reads the files again at its next start"
}
# repos check: the last line, for the host, is "GUARD same" (nothing
# changed), "GUARD files-restored" (files rewritten, the same repositories
# on: put back), "GUARD restored" (other repositories on: put back, and on
# again as at the start), "GUARD not-restored" (still not as at the start
# after the files were put back) or "GUARD unknown" (nothing kept at the
# start, or dnf could not list them)
cmd_repos() {
    local code=0
    [ "${1:-}" = check ] || fail "repos check"
    if [ ! -s "$REPOS_START/enabled" ] || [ ! -s "$REPOS_START/sums" ]; then
        say "the repositories of the start were not kept (stage of the starting state)"
        say "GUARD unknown"
        return
    fi
    packagekit_idle
    repos_compare || code=$?
    if [ "$code" = 2 ]; then
        say "GUARD unknown"
        return
    fi
    if [ "$code" = 0 ] && [ -z "$REPOS_FILES" ]; then
        say "GUARD same"
        return
    fi
    if ! repos_restore; then
        say "the files of the start could not be put back (sudo -n)"
        say "GUARD not-restored"
        return
    fi
    say "after the files of the start were put back:"
    local again=0
    repos_compare || again=$?
    if [ "$again" != 0 ] || [ -n "$REPOS_FILES" ]; then
        say "GUARD not-restored"
    elif [ "$code" = 0 ]; then
        say "GUARD files-restored"
    else
        say "GUARD restored"
    fi
}

# --- The password kept for one hour (scenario polkit-keep) --------------------

# What the package emporium-polkit-keep does (packaging/rpm/polkit-keep/): the
# link /run/polkit-1/polkitd.conf to a file with ExpirationSeconds=3600, then
# polkitd reads its files again. A reload, never a restart: polkitd keeps its
# process, its agent and what it has authorised. The file of the tree is
# copied to /run first: polkitd is not root, and may not enter the home of
# the user. Nothing is written in /etc.
KEEP_DIR=/run/emporium-polkit-keep
KEEP_LINK=/run/polkit-1/polkitd.conf
KEEP_ETC=/etc/polkit-1
# What "prepare" keeps for the end. Never $RUN/<name of a scenario>: "start"
# erases that directory after "prepare" (run of 23 Dec. in the owner's VM: it
# was $RUN/polkit-keep, and the setting was never taken away). No scenario can
# have this name: scenario_name() allows no dot.
KEEP_STATE=$RUN/polkit-keep.state

polkitd_pid() { systemctl show polkit.service --property=MainPID --value; }
# Every file under /etc/polkit-1, its size and its date (rules.d is closed to the user)
polkit_etc() { sudo -n find "$KEEP_ETC" -printf '%P %y %s %T@\n' | LC_ALL=C sort; }
# Whether the link in place is the one polkit_keep_on makes, not the one of
# the package emporium-polkit-keep
polkit_keep_ours() { [ "$(readlink "$KEEP_LINK")" = "$KEEP_DIR/polkitd.conf" ]; }

polkit_keep_on() {
    rm -rf "$KEEP_STATE"
    mkdir -p "$KEEP_STATE"
    if sudo -n test -e "$KEEP_ETC/polkitd.conf"; then
        fail "$KEEP_ETC/polkitd.conf exists: it is read before the file of /run, the scenario cannot show anything"
    fi
    if [ -e "$KEEP_LINK" ] || [ -L "$KEEP_LINK" ]; then
        fail "$KEEP_LINK exists already (emporium-polkit-keep installed?): the snapshot must not have it"
    fi
    polkit_etc > "$KEEP_STATE/etc-start"
    polkitd_pid > "$KEEP_STATE/pid-start"
    [ -d "$(dirname "$KEEP_LINK")" ] || : > "$KEEP_STATE/made-directory"
    # From here on, polkit_keep_off has something to undo
    : > "$KEEP_STATE/on"
    sudo -n install -d -m 755 "$KEEP_DIR" "$(dirname "$KEEP_LINK")"
    sudo -n install -m 644 "$ROOT/packaging/rpm/polkit-keep/polkitd.conf" "$KEEP_DIR/polkitd.conf"
    sudo -n ln -s "$KEEP_DIR/polkitd.conf" "$KEEP_LINK"
    sudo -n systemctl reload polkit.service || fail "systemctl reload polkit.service failed"
    [ "$(polkitd_pid)" = "$(cat "$KEEP_STATE/pid-start")" ] || fail "polkitd was restarted by the reload"
    say "polkit: $KEEP_LINK links to a copy of packaging/rpm/polkit-keep/polkitd.conf ($(grep -x 'ExpirationSeconds=[0-9]*' "$KEEP_LINK")), read by a reload (polkitd $(polkitd_pid), not restarted), nothing written in $KEEP_ETC"
}
# polkit_keep_off: as at the start. Without a file that has the key, polkitd
# keeps the last value it read (parse_expiration_seconds() and on_sighup(),
# polkitd.c of polkit 127; measured, docs/internal/STATE.md, lot 17, point 6):
# removing the link and reloading would leave one hour. So polkitd first
# reads 300, its own default, then the link goes. The link of polkit_keep_on
# is enough to do it, even when what it kept of the start is gone. Status 1
# when something is not as at the start, or cannot be compared with it, said
# in $KEEP_STATE/off.txt.
polkit_keep_off() {
    local wrong=0 kept=1
    if [ ! -e "$KEEP_STATE/on" ]; then
        polkit_keep_ours || return 0
        kept=0
        mkdir -p "$KEEP_STATE"
    fi
    {
        sudo -n install -d -m 755 "$KEEP_DIR"
        printf '[Polkitd]\nExpirationSeconds=300\n' | sudo -n tee "$KEEP_DIR/polkitd.conf" > /dev/null
        sudo -n systemctl reload polkit.service || { echo "the reload failed"; wrong=1; }
        if polkit_keep_ours; then sudo -n rm -f "$KEEP_LINK"; fi
        sudo -n rm -rf "$KEEP_DIR"
        if [ "$kept" = 1 ] && [ -e "$KEEP_STATE/made-directory" ]; then sudo -n rmdir "$(dirname "$KEEP_LINK")" || wrong=1; fi
        sudo -n systemctl reload polkit.service || { echo "the reload failed"; wrong=1; }
        if [ -e "$KEEP_LINK" ] || [ -L "$KEEP_LINK" ]; then echo "$KEEP_LINK is still there"; wrong=1; fi
        if sudo -n test -e "$KEEP_ETC/polkitd.conf"; then echo "$KEEP_ETC/polkitd.conf exists"; wrong=1; fi
        if [ "$kept" = 1 ]; then
            polkit_etc > "$KEEP_STATE/etc-end"
            [ "$(cat "$KEEP_STATE/etc-start")" = "$(cat "$KEEP_STATE/etc-end")" ] || { echo "$KEEP_ETC is not as at the start"; wrong=1; }
            [ "$(polkitd_pid)" = "$(cat "$KEEP_STATE/pid-start")" ] || { echo "polkitd was restarted"; wrong=1; }
        else
            echo "$KEEP_LINK was left behind, without what was kept at the start: taken away, 300 s read; $KEEP_ETC and polkitd not compared with the start"
            wrong=1
        fi
        [ "$wrong" = 1 ] || echo "as at the start: no $KEEP_LINK, no $KEEP_ETC/polkitd.conf, $KEEP_ETC unchanged, 300 s read, polkitd not restarted"
    } > "$KEEP_STATE/off.txt" 2>&1
    rm -f "$KEEP_STATE/on"
    return "$wrong"
}
# polkit_keep_minutes: in how many minutes the authorisation kept for
# package-install expires, by "pkcheck --list-temp" ("action:", then
# "expires: N min N sec from now", pkcheck.c of polkit 127). It lists those of
# the session of its caller: guestcontrol has none, a service of the user has
# the one of the screen, as Emporium (cmd_start).
polkit_keep_minutes() {
    systemd-run --user --wait --pipe --quiet --setenv=LC_ALL=C /usr/bin/pkcheck --list-temp < /dev/null > "$KEEP_STATE/list-temp.txt" 2>&1 || true
    awk '/^action:/ { action = $2 }
         /^expires:/ && action == "org.freedesktop.packagekit.package-install" && $3 == "min" && $2 ~ /^[0-9]+$/ && $0 ~ /from now/ { if ($2 + 0 > best) best = $2 + 0 }
         END { print best + 0 }' "$KEEP_STATE/list-temp.txt"
}

cmd_state() {
    mkdir -p "$RUN"
    PACKAGES_CHANGED=0
    rpm_absent kmines klines
    flatpak_app_absent org.kde.kmines
    remote_absent flathub
    remote_absent flathub-beta
    # Only gesture 7 needs the pending update: without it the others still run
    # (the scenario updates-applet tries again, and fails alone)
    if ! (rootcerts_pending); then
        say "WARNING: no update of rootcerts could be made pending (see $RUN/dnf-rootcerts.log)"
    fi
    pending_report
    # What "repos check" compares each scenario with (above)
    if repos_save; then
        say "repositories on at the start: $(wc -l < "$REPOS_START/enabled") ($(head -n 40 "$REPOS_START/enabled" | tr '\n' ' '))"
        say "repository files kept: $(wc -l < "$REPOS_START/sums") of $REPOS_DIR"
    else
        rm -rf "$REPOS_START"
        say "WARNING: the repositories of the start could not be kept: no scenario can be checked for them (dnf repolist: $(head -c 300 "$RUN/repolist.err" 2> /dev/null | tr '\n' ' '))"
    fi
    PACKAGES_CHANGED=1
    restart_packagekit
    say "state: ready"
}

cmd_prepare() {
    local name
    name=$(scenario_name "${1:-}")
    mkdir -p "$RUN"
    PACKAGES_CHANGED=0
    # Left by a scenario that stopped half way in its starting state
    polkit_keep_off || say "WARNING: polkit is not as at the start, or not compared with it: $(head -c 300 "$KEEP_STATE/off.txt" | tr '\n' ' ')"
    case $name in
        pages-light)
            theme_save
            apply_scheme BreezeLight
            ;;
        pages-dark)
            theme_save
            apply_scheme BreezeDark
            ;;
        updates-applet)
            remote_absent flathub
            rootcerts_pending
            pending_report
            ;;
        password-install-remove | password-cancel)
            rpm_absent kmines
            remote_absent flathub
            ;;
        group-nonfree)
            nonfree_report
            ;;
        maximized-remove)
            rpm_installed kmines
            remote_absent flathub
            ;;
        lot14-buttons)
            # Flathub for the user: the page of KMines then has the button "From Mageia"
            rpm_installed kmines
            remote_absent flathub-beta
            flathub_for_user
            ;;
        flathub-scope)
            remote_absent flathub
            ;;
        lot14-add-beta)
            remote_absent flathub
            remote_absent flathub-beta
            say "firefox: $(rpm -q firefox 2>&1 || true); gimp: $(rpm -q gimp 2>&1 || true)"
            ;;
        lot14-source-menu)
            say "remotes of the user: $(flatpak --user remotes --columns=name 2> /dev/null | tr '\n' ' ')"
            ;;
        polkit-keep)
            rpm_absent kmines klines
            remote_absent flathub
            remote_absent flathub-beta
            polkit_keep_on
            ;;
        *)
            say "nothing to prepare"
            ;;
    esac
    restart_packagekit
    say "prepared: $name"
}

# --- The colour scheme of the session ------------------------------------------

theme_save() {
    if [ ! -f "$RUN/theme-start" ]; then
        kreadconfig6 --file kdeglobals --group General --key ColorScheme > "$RUN/theme-start" 2> /dev/null || : > "$RUN/theme-start"
        say "colour scheme at the start: $(cat "$RUN/theme-start")"
    fi
}
apply_scheme() {
    [[ $1 =~ ^[A-Za-z0-9]+$ ]] || fail "not a colour scheme: $1"
    # plasma-apply-colorscheme makes a QGuiApplication (plasma-workspace 6.5.5,
    # kcms/colors/plasma-apply-colorscheme.cpp) and guestcontrol gives no
    # display: the platform "offscreen" is enough, it only writes kdeglobals
    # and tells the session over D-Bus
    local rc=0
    QT_QPA_PLATFORM=offscreen plasma-apply-colorscheme "$1" > "$RUN/theme.log" 2>&1 || rc=$?
    if [ "$rc" != 0 ]; then
        # Its message says why (for instance a scheme that does not exist, with the list of those that do)
        cat "$RUN/theme.log"
        fail "plasma-apply-colorscheme $1 failed (code $rc): $(head -c 600 "$RUN/theme.log" | tr '\n' ' ')"
    fi
    say "colour scheme: $1 (kdeglobals: $(kreadconfig6 --file kdeglobals --group General --key ColorScheme 2> /dev/null || true))"
}
# scheme_known NAME: whether plasma-apply-colorscheme --list-schemes lists
# NAME (lines " * NAME" or " * NAME (current color scheme)", the second one
# translated; plasma-workspace 6.5.5, plasma-apply-colorscheme.cpp)
scheme_known() {
    [[ $1 =~ ^[A-Za-z0-9]+$ ]] || return 1
    QT_QPA_PLATFORM=offscreen plasma-apply-colorscheme --list-schemes > "$RUN/theme-list.log" 2>&1 || return 1
    grep -q -E "^ \* $1( |\$)" "$RUN/theme-list.log"
}
cmd_theme() {
    mkdir -p "$RUN"
    case ${1:-} in
        light) theme_save; apply_scheme BreezeLight ;;
        dark) theme_save; apply_scheme BreezeDark ;;
        restore)
            # The session goes back to a light scheme after pages-dark. The name kept at the
            # start may not be one plasma-apply-colorscheme knows: on the first full run
            # (18 Dec.) it was "Breeze", and Breeze 6.5.5 has BreezeClassic, BreezeDark and
            # BreezeLight only (colors/ of plasma/breeze, tag v6.5.5).
            local start=
            [ -f "$RUN/theme-start" ] && start=$(head -n 1 "$RUN/theme-start")
            if [ -z "$start" ]; then
                say "no colour scheme kept at the start: BreezeLight"
                start=BreezeLight
            elif ! scheme_known "$start"; then
                say "the colour scheme of the start, \"$(printf '%s' "$start" | head -c 60)\", is not in plasma-apply-colorscheme --list-schemes: BreezeLight instead"
                start=BreezeLight
            fi
            apply_scheme "$start"
            ;;
        *) fail "theme light|dark|restore" ;;
    esac
}

# --- Status ----------------------------------------------------------------------

# The first layout of the keyboard of the session: Plasma's own setting,
# else the one of the system
keyboard_layout() {
    local layout
    layout=$(kreadconfig6 --file kxkbrc --group Layout --key LayoutList 2> /dev/null | cut -d, -f1 || true)
    if [ -z "$layout" ]; then
        layout=$(localectl status 2> /dev/null | sed -n 's/^ *X11 Layout: *//p' | cut -d, -f1 || true)
    fi
    printf '%s' "${layout:-unknown}"
}

cmd_status() {
    local display type active
    if sudo -n true 2> /dev/null; then say "sudo: yes"; else say "sudo: no"; fi
    display=$(loginctl show-user "$USER_NAME" --property=Display --value 2> /dev/null || true)
    if [ -n "$display" ]; then
        type=$(loginctl show-session "$display" --property=Type --value 2> /dev/null || true)
        active=$(loginctl show-session "$display" --property=Active --value 2> /dev/null || true)
        say "session: $display $type active=$active"
    else
        say "session: none"
    fi
    if pgrep -u "$USER_ID" -f polkit-kde-authentication-agent-1 > /dev/null; then say "agent: yes"; else say "agent: no"; fi
    say "keyboard: $(keyboard_layout)"
    # The names of the variables of the user manager, and the values of a few
    say "environment: $(systemctl --user show-environment 2> /dev/null | cut -d= -f1 | tr '\n' ' ')"
    systemctl --user show-environment 2> /dev/null | grep -E '^(WAYLAND_DISPLAY|DISPLAY|XDG_CURRENT_DESKTOP|XDG_SESSION_TYPE|QT_QPA_PLATFORMTHEME|LANG)=' | sed 's/^/environment: /' || true
    say "versions: $(rpm -q polkit polkit-kde-agent-1 packagekit flatpak systemd 2>&1 | tr '\n' ' ')"
    # The crash of packagekitd of lot 13 (docs/internal/STATE.md): the count before the scenarios
    say "emitted_finished: $(sudo -n journalctl -b -o cat --no-pager 2> /dev/null | grep -c 'emitted_finished' || true)"
}

# --- Build -----------------------------------------------------------------------

cmd_build() {
    mkdir -p "$RUN"
    if "$ROOT/tools/build-mageia.sh" build > "$RUN/build.log" 2>&1; then
        tail -n 3 "$RUN/build.log"
        say "build: OK"
    else
        tail -n 20 "$RUN/build.log"
        fail "the build failed (see $RUN/build.log)"
    fi
}

# --- One scenario ------------------------------------------------------------------

polkit_level() {
    sudo -n busctl set-property org.freedesktop.PolicyKit1 /org/freedesktop/LogControl1 org.freedesktop.LogControl1 LogLevel s info > /dev/null 2>&1 || true
    sudo -n busctl get-property org.freedesktop.PolicyKit1 /org/freedesktop/LogControl1 org.freedesktop.LogControl1 LogLevel 2> /dev/null || echo "unknown"
}

cmd_start() {
    local name dir unit
    name=$(scenario_name "${1:-}")
    dir=$RUN/$name
    unit=$(unit_of "$name")
    rm -rf "$dir" "$RUN/ack"
    mkdir -p "$dir" "$RUN/ack"
    date +%s > "$dir/start-time"
    say "polkit level: $(polkit_level)"
    # The recorder of the password windows: every call of polkitd to the agent.
    # stdbuf: one line at a time in the file, not a block (checked on the bench,
    # docs/internal/STATE.md)
    sudo -n systemctl stop "$MONITOR_UNIT.service" > /dev/null 2>&1 || true
    sudo -n systemctl reset-failed "$MONITOR_UNIT.service" > /dev/null 2>&1 || true
    sudo -n systemd-run --unit="$MONITOR_UNIT" --collect --quiet \
        -p "StandardOutput=file:$dir/windows.log" -p "StandardError=file:$dir/windows.err" \
        -- /usr/bin/stdbuf -oL /usr/bin/busctl monitor --system \
        "--match=type='method_call',interface='org.freedesktop.PolicyKit1.AuthenticationAgent',member='BeginAuthentication'" \
        || fail "could not start the recorder of the password windows"
    # Emporium with --test keeps the settings of Qt in ~/.qttest: the colours of
    # the session are copied there (tools/check.sh writes both places too)
    mkdir -p "$HOME/.qttest/config"
    if [ -f "$HOME/.config/kdeglobals" ]; then
        cp "$HOME/.config/kdeglobals" "$HOME/.qttest/config/kdeglobals"
    fi
    systemctl --user stop "$unit.service" > /dev/null 2>&1 || true
    systemctl --user reset-failed "$unit.service" > /dev/null 2>&1 || true
    systemd-run --user --unit="$unit" --collect --quiet \
        -- /bin/bash "$ROOT/tools/vm-acceptance-guest.sh" run-emporium "$name" \
        || fail "systemd-run --user could not start Emporium"
    say "started: $unit"
}

# Run by systemd --user (cmd_start): Emporium, its output in the log of the
# scenario, its exit code in a file
cmd_run_emporium() {
    local name dir rc=0
    name=$(scenario_name "${1:-}")
    dir=$RUN/$name
    export QT_FORCE_STDERR_LOGGING=1
    export QML_XHR_ALLOW_FILE_READ=1
    export QT_LOGGING_RULES="qml.debug=true;org.kde.plasma.libdiscover*.info=true"
    # First line of the log of the scenario: how long packagekitd was waited for
    packagekit_free > "$dir/emporium.log" 2>&1 || true
    "$ROOT/tools/build-mageia.sh" run --test "$SCRIPTS/$name.qml" --backends "$BACKENDS" >> "$dir/emporium.log" 2>&1 || rc=$?
    echo "$rc" > "$dir/exit-code"
}

cmd_poll() {
    local name dir offset state=gone code=- windows=0
    name=$(scenario_name "${1:-}")
    [[ ${2:-} =~ ^[0-9]{1,12}$ ]] || fail "not an offset: ${2:-}"
    offset=$2
    dir=$RUN/$name
    if [ -f "$dir/exit-code" ]; then
        state=ended
        code=$(head -c 8 "$dir/exit-code" | tr -dc '0-9')
    elif systemctl --user is-active --quiet "$(unit_of "$name").service"; then
        state=running
    fi
    if [ -f "$dir/windows.log" ]; then
        windows=$(grep -c 'Member=BeginAuthentication' "$dir/windows.log" || true)
    fi
    printf 'STATE %s %s %s\n' "$state" "${code:--}" "$windows"
    # At most 1 MiB at a time: the host asks again
    if [ -f "$dir/emporium.log" ]; then
        tail -c +"$((offset + 1))" "$dir/emporium.log" | head -c 1048576
    fi
}

cmd_ack() {
    local name number word
    name=$(scenario_name "${1:-}")
    [[ ${2:-} =~ ^[0-9]{1,4}$ ]] || fail "not a request number: ${2:-}"
    number=$2
    case ${3:-} in
        ok | open | typed | cancelled | none | yes | no) word=$3 ;;
        *) fail "not an answer: ${3:-}" ;;
    esac
    mkdir -p "$RUN/ack"
    printf '%s\n' "$word" > "$RUN/ack/.$number"
    mv "$RUN/ack/.$number" "$RUN/ack/$number"
    say "answered $number: $word ($name)"
}

cmd_host_check() {
    local waited kept=0
    scenario_name "${1:-}" > /dev/null
    case ${2:-} in
        kmines-running)
            for waited in $(seq 1 30); do
                if pgrep -u "$USER_ID" -x kmines > /dev/null; then
                    say "yes (after $waited s)"
                    return
                fi
                sleep 1
            done
            say "no"
            ;;
        kmines-stop)
            pkill -u "$USER_ID" -x kmines 2> /dev/null || true
            say "stopped"
            ;;
        flathub-system)
            if flatpak --system remotes --columns=name 2> /dev/null | grep -q -x flathub \
                && ! flatpak --user remotes --columns=name 2> /dev/null | grep -q -x flathub; then
                say "yes"
            else
                say "no"
            fi
            ;;
        rootcerts-up-to-date)
            if update_pending rootcerts; then say "no"; else say "yes"; fi
            ;;
        polkit-keep-one-hour)
            # More than 55 minutes left: 300 s, the default, never gives that
            waited=$(polkit_keep_minutes)
            if [ "$waited" -gt 55 ]; then say "yes (expires in $waited min)"; else say "no"; fi
            ;;
        polkit-keep-off)
            # "no" too when nothing was kept, but the link goes all the same
            if [ -e "$KEEP_STATE/on" ]; then kept=1; fi
            if polkit_keep_off && [ "$kept" = 1 ]; then say "yes"; else say "no"; fi
            ;;
        *) fail "not a check: ${2:-}" ;;
    esac
}

cmd_stop() {
    local name
    name=$(scenario_name "${1:-}")
    systemctl --user stop "$(unit_of "$name").service" > /dev/null 2>&1 || true
    sudo -n systemctl stop "$MONITOR_UNIT.service" > /dev/null 2>&1 || true
    pkill -u "$USER_ID" -x kmines 2> /dev/null || true
    # Also when polkit-keep did not reach its end
    polkit_keep_off || say "WARNING: polkit is not as at the start, or not compared with it: $(head -c 300 "$KEEP_STATE/off.txt" | tr '\n' ' ')"
    say "stopped: $name"
}

cmd_after() {
    local name dir start
    name=$(scenario_name "${1:-}")
    dir=$RUN/$name
    start=$(cat "$dir/start-time" 2> /dev/null || date +%s)
    {
        echo "== rpm -q"
        rpm -q kmines klines gimp firefox rootcerts 2>&1 || true
        echo "== update of rootcerts pending (dnf check-upgrade)"
        if update_pending rootcerts; then echo yes; else echo no; fi
        echo "== flatpak list --app (user, then system)"
        flatpak --user list --app --columns=application,origin 2>&1 || true
        flatpak --system list --app --columns=application,origin 2>&1 || true
        echo "== flatpak remotes (user, then system)"
        flatpak --user remotes --columns=name,url 2>&1 || true
        flatpak --system remotes --columns=name,url 2>&1 || true
        echo "== password windows (calls of polkitd to the agent: action)"
        if [ -f "$dir/windows.log" ]; then
            awk '/Member=BeginAuthentication/ { want = 1; next } want && /STRING "/ { sub(/^[^"]*"/, ""); sub(/".*$/, ""); print; want = 0 }' "$dir/windows.log"
        fi
        echo "== polkitd since the start of the scenario"
        sudo -n journalctl -b --since "@$start" -u polkit.service -o short-iso --no-pager 2>&1 | grep -E 'successfully authenticated|FAILED to authenticate' || true
        if [ "$name" = polkit-keep ]; then
            echo "== polkit: pkcheck --list-temp during the scenario, then what was put back"
            cat "$KEEP_STATE/list-temp.txt" "$KEEP_STATE/off.txt" 2>&1 || true
        fi
        echo "== packagekitd: assertion emitted_finished since the start of the boot"
        sudo -n journalctl -b -o cat --no-pager 2>/dev/null | grep -c 'emitted_finished' || true
        echo "== packagekit.service"
        systemctl show packagekit.service --property=ActiveState,SubState,NRestarts,Result 2>&1 || true
        crash_list
        echo "== the scenario (start and now, seconds since 1970, clock of the VM)"
        echo "WINDOW $start $(date +%s)"
    } > "$dir/after.txt" 2>&1
    cat "$dir/after.txt"
}

# The crashes of the boot, one line each, "CRASH <time> <pid> <signal>
# <program>", the time being the one of the crash (seconds since 1970): the
# field COREDUMP_TIMESTAMP that systemd-coredump writes from the kernel ("%t:
# time of dump", coredump.c of systemd 258). The time of the entry in the
# journal is later: systemd-coredump writes it once the core is saved and
# read, and "coredumpctl list --since" and its column TIME use that one
# (sd_journal_seek_realtime_usec() and sd_journal_get_realtime_usec(),
# coredumpctl.c). On the first full run (18 Dec.) a crash of 20:06:02 was
# listed by the next scenario, started at 20:06:39. The host gives each
# crash to the scenario that ran at its time. The services of systemd-coredump
# still at work are waited for first (2 minutes at most), so that a crash
# that already happened is in the journal.
crash_list() {
    local waited entry time pid signal program
    echo "== crashes of the boot (time of the crash, systemd-coredump)"
    for waited in $(seq 0 60); do
        systemctl list-units --no-legend --plain --state=active,activating 'systemd-coredump@*' 2> /dev/null | grep -q . || break
        [ "$waited" -lt 60 ] || { echo "systemd-coredump still at work after 120 s"; break; }
        sleep 2
    done
    sudo -n journalctl -b MESSAGE_ID=fc2e22bc6ee647b6b90729ab34a250b1 -o json --no-pager \
        --output-fields=COREDUMP_TIMESTAMP,COREDUMP_PID,COREDUMP_SIGNAL_NAME,COREDUMP_EXE 2> /dev/null | head -n 200 \
        | while IFS= read -r entry; do
            # One JSON object a line (journalctl -o json); its fields are strings
            time=$(printf '%s\n' "$entry" | sed -n -E 's/.*"COREDUMP_TIMESTAMP" *: *"([0-9]{7,20})".*/\1/p')
            pid=$(printf '%s\n' "$entry" | sed -n -E 's/.*"COREDUMP_PID" *: *"([0-9]{1,10})".*/\1/p')
            signal=$(printf '%s\n' "$entry" | sed -n -E 's/.*"COREDUMP_SIGNAL_NAME" *: *"([A-Z0-9]{1,12})".*/\1/p')
            program=$(printf '%s\n' "$entry" | sed -n -E 's/.*"COREDUMP_EXE" *: *"([^"]{1,300})".*/\1/p')
            [ "${#time}" -gt 6 ] || continue
            echo "CRASH ${time%??????} ${pid:-0} ${signal:--} ${program:-?}"
        done || true
}

cmd_show() {
    local name file
    if [ "${1:-}" = build.log ]; then
        file=$RUN/build.log
    else
        name=$(scenario_name "${1:-}")
        case ${2:-} in
            emporium.log | windows.log | after.txt) file=$RUN/$name/$2 ;;
            *) fail "not a file of the run: ${2:-}" ;;
        esac
    fi
    if [ -f "$file" ]; then cat "$file"; fi
}

case ${1:-} in
    version) say "emporium-vm-acceptance-guest $PROTOCOL" ;;
    status) cmd_status ;;
    build) cmd_build ;;
    state) cmd_state ;;
    prepare) shift; cmd_prepare "$@" ;;
    start) shift; cmd_start "$@" ;;
    run-emporium) shift; cmd_run_emporium "$@" ;;
    packagekit-free) packagekit_free ;;
    poll) shift; cmd_poll "$@" ;;
    ack) shift; cmd_ack "$@" ;;
    host-check) shift; cmd_host_check "$@" ;;
    stop) shift; cmd_stop "$@" ;;
    after) shift; cmd_after "$@" ;;
    theme) shift; cmd_theme "$@" ;;
    crashes) crash_list ;;
    repos) shift; cmd_repos "$@" ;;
    show) shift; cmd_show "$@" ;;
    -h | --help) sed -n '4,/^$/{/^$/!p}' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' ;;
    *) fail "unknown command: ${1:-} (see --help)" ;;
esac
