#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# Static analysis and style of the C++ files of Emporium: the .cpp and .h
# files added since the upstream tag. The files of KDE are left alone, to
# stay close to upstream. It checks, on a build made by tools/check.sh:
#   1. clang-format: the files follow the KDE style (the file of
#      extra-cmake-modules that KDEClangFormat uses),
#   2. compiler warnings: the log of the build has none located in these
#      files (the log of a full build; tools/check.sh keeps it),
#   3. clang-tidy with the checks of .clang-tidy: no finding in these files.
#      Headers are analysed through every source file that includes them,
#      a file of KDE included; only what is located in a file of Emporium
#      counts.
#
# Usage: tools/check-cpp.sh [--list]
#   --list   print the files of Emporium and stop
#
# Needs clang-format and clang-tidy (Mageia: dnf install clang
# clang-tools-extra).
#
# Environment:
#   EMPORIUM_BUILD_DIR      build directory (default: <repo>/build-check)
#   EMPORIUM_UPSTREAM_BASE  upstream tag the fork is based on (default: the
#                           one tools/upstream-base.sh prints)

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BUILD_DIR=${EMPORIUM_BUILD_DIR:-$ROOT/build-check}
UPSTREAM_BASE=${EMPORIUM_UPSTREAM_BASE:-$("$ROOT/tools/upstream-base.sh")}
LOG_DIR=$BUILD_DIR/cpp-logs
# The style KDEClangFormat copies to .clang-format at configure time
KDE_STYLE=/usr/share/ECM/kde-modules/clang-format.cmake

step() { printf '\n==> %s\n' "$*"; }
fail() { printf '\nFAILED: %s\n' "$*" >&2; exit 1; }

cd "$ROOT"
mapfile -t OURS < <(
    {
        git diff --name-only --no-renames --diff-filter=A "$UPSTREAM_BASE" -- '*.cpp' '*.h'
        git ls-files --others --exclude-standard -- '*.cpp' '*.h'
    } | sort -u
)
[ "${#OURS[@]}" -gt 0 ] || fail "no C++ file was added since $UPSTREAM_BASE: wrong EMPORIUM_UPSTREAM_BASE?"

if [ "${1:-}" = "--list" ]; then
    printf '%s\n' "${OURS[@]}"
    exit 0
fi
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
    sed -n '4,/^$/{/^$/!p}' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 0
fi

mkdir -p "$LOG_DIR"

# --- 1. clang-format ------------------------------------------------------------

step "clang-format on the ${#OURS[@]} C++ files of Emporium"
command -v clang-format > /dev/null || fail "clang-format not found (Mageia: dnf install clang)"
[ -f "$KDE_STYLE" ] || fail "$KDE_STYLE not found (Mageia: dnf install extra-cmake-modules)"
if ! clang-format --style="file:$KDE_STYLE" --dry-run --Werror "${OURS[@]}" > "$LOG_DIR/clang-format.log" 2>&1; then
    head -n 60 "$LOG_DIR/clang-format.log"
    fail "clang-format: fix with: clang-format --style=file:$KDE_STYLE -i <file> (log: $LOG_DIR/clang-format.log)"
fi
echo "OK"

# --- 2. Compiler warnings -------------------------------------------------------

step "Compiler warnings located in these files"
BUILD_LOG=$BUILD_DIR/check-logs/build.log
[ -f "$BUILD_LOG" ] || fail "$BUILD_LOG not found: run tools/check.sh first"
# A warning counts when it is located in one of our files, or when GCC says
# it comes from code of one of them ("In function …" or "inlined from … at
# FILE:LINE" above the warning: a warning located in a header of Qt can be
# about our code).
python3 - "$BUILD_LOG" "$ROOT" "${OURS[@]}" << 'PY' > "$LOG_DIR/warnings.log"
import re
import sys

log, root, ours = sys.argv[1], sys.argv[2], set(sys.argv[3:])


def is_ours(path):
    path = path.strip()
    if path.startswith(root + "/"):
        path = path[len(root) + 1:]
    return path in ours


location = re.compile(r"^(?P<file>[^\s:][^:]*):\d+(?::\d+)?: (?P<kind>warning|error|note): ")
context = re.compile(r"(?:^(?P<function>[^\s:][^:]*): In |inlined from .* at (?P<inlined>[^\s:][^:]*):\d+)")
status = re.compile(r"^\[\d+/\d+\] ")
found = []
above = []
for line in open(log, encoding="utf-8", errors="replace"):
    line = line.rstrip("\n")
    if status.match(line):
        above = []
        continue
    here = location.match(line)
    if here and here.group("kind") == "warning":
        about = is_ours(here.group("file"))
        via = ""
        for earlier in above:
            match = context.search(earlier)
            if match and is_ours(match.group("function") or match.group("inlined")):
                about = True
                via = " (from " + (match.group("function") or match.group("inlined")) + ")"
        if about:
            found.append(line + via)
        above = []
    elif here and here.group("kind") == "error":
        above = []
    elif not here:
        above.append(line)
if found:
    print("\n".join(sorted(set(found))))
PY
if [ -s "$LOG_DIR/warnings.log" ]; then
    cat "$LOG_DIR/warnings.log"
    fail "the compiler warns about $(wc -l < "$LOG_DIR/warnings.log") place(s) in code of Emporium: fix them (log: $BUILD_LOG)"
fi
# An incremental build only compiles what changed: its log proves less
if grep -q -E '^\[1/[0-9]+\]' "$BUILD_LOG"; then
    echo "OK: none in $(grep -c -E '^\[[0-9]+/[0-9]+\] Building CXX' "$BUILD_LOG") compilations of $BUILD_LOG"
else
    echo "OK: none in $BUILD_LOG"
fi

# --- 3. clang-tidy --------------------------------------------------------------

step "clang-tidy (.clang-tidy) on these files"
command -v clang-tidy > /dev/null || fail "clang-tidy not found (Mageia: dnf install clang-tools-extra)"
DATABASE=$BUILD_DIR/compile_commands.json
[ -f "$DATABASE" ] || fail "$DATABASE not found: run tools/check.sh first"

# The source files to analyse: ours, and every file of the tree that
# includes one of our headers (KDE's own files, for the headers that only
# they include).
TIDY_DIR=$BUILD_DIR/clang-tidy
mkdir -p "$TIDY_DIR"
printf '%s\n' "${OURS[@]}" > "$TIDY_DIR/ours.txt"
# The database is written by CMake for GCC: the options clang does not know
# are left out. Prints the source files to analyse.
python3 - "$DATABASE" "$TIDY_DIR" "$ROOT" << 'EOF' > "$TIDY_DIR/sources.txt"
import json
import os
import re
import shlex
import sys

database, tidy_dir, root = sys.argv[1:4]
ours = [line.strip() for line in open(os.path.join(tidy_dir, "ours.txt")) if line.strip()]
headers = {os.path.basename(path) for path in ours if path.endswith(".h")}
our_sources = {os.path.join(root, path) for path in ours if path.endswith(".cpp")}
include = re.compile(r'^\s*#\s*include\s*[<"]([^">]+)[">]', re.M)

# Options of GCC that clang 20 refuses or warns about
dropped = {"-fno-direct-access-external-data", "-mno-direct-extern-access", "-fconcepts-diagnostics-depth=2"}

entries = []
sources = []
for entry in json.load(open(database)):
    path = os.path.normpath(os.path.join(entry["directory"], entry["file"]))
    if not path.startswith(root + os.sep) or "_autogen" in path or path.startswith(os.path.dirname(database) + os.sep):
        continue
    wanted = path in our_sources
    if not wanted:
        try:
            text = open(path, encoding="utf-8", errors="replace").read()
        except OSError:
            continue
        wanted = any(os.path.basename(name) in headers for name in include.findall(text))
    if not wanted:
        continue
    arguments = entry.get("arguments") or shlex.split(entry["command"])
    entry = dict(entry)
    entry.pop("command", None)
    entry["arguments"] = [argument for argument in arguments if argument not in dropped]
    entries.append(entry)
    sources.append(path)

json.dump(entries, open(os.path.join(tidy_dir, "compile_commands.json"), "w"), indent=1)
print("\n".join(sorted(set(sources))))
EOF
mapfile -t SOURCES < "$TIDY_DIR/sources.txt"
[ "${#SOURCES[@]}" -gt 0 ] || fail "no source file of $DATABASE includes a file of Emporium"

# Headers that no analysed source file includes are not analysed at all
for file in "${OURS[@]}"; do
    case $file in
        *.h)
            grep -q -l -F "\"$(basename "$file")\"" "${SOURCES[@]}" 2> /dev/null \
                || grep -q -l -E "#include .*[/\"<]$(basename "$file")[\">]" "${SOURCES[@]}" 2> /dev/null \
                || fail "$file is included by no source file of the build: clang-tidy cannot analyse it"
            ;;
    esac
done

# Only what is located in our files: the name of each one, for --line-filter
LINE_FILTER=$(printf '%s\n' "${OURS[@]}" | sed -e 's/.*/{"name":"&"}/' | paste -sd ',')
JOBS=$(nproc 2> /dev/null || echo 2)
TIDY_LOG=$LOG_DIR/clang-tidy.log
: > "$TIDY_LOG"
status=0
printf '%s\0' "${SOURCES[@]}" | xargs -0 -n 1 -P "$JOBS" \
    clang-tidy -p "$TIDY_DIR" --quiet --header-filter='.*' "--line-filter=[$LINE_FILTER]" \
    >> "$TIDY_LOG" 2> "$LOG_DIR/clang-tidy.stderr" || status=$?
# A source file clang cannot compile would be a file that was not analysed
if grep -a -E '(^|\s)error: ' "$TIDY_LOG" "$LOG_DIR/clang-tidy.stderr" | grep -v -E '\[[a-z0-9.,-]+\]$' > "$LOG_DIR/clang-tidy.errors"; then
    head -n 30 "$LOG_DIR/clang-tidy.errors"
    fail "clang-tidy could not compile some files (log: $TIDY_LOG, $LOG_DIR/clang-tidy.stderr)"
fi
FINDINGS=$(grep -a -c -E ': (warning|error): .*\[[a-z0-9.,-]+\]$' "$TIDY_LOG" || true)
if [ "$FINDINGS" != 0 ] || [ "$status" != 0 ]; then
    grep -a -E ': (warning|error): .*\[[a-z0-9.,-]+\]$' "$TIDY_LOG" | sort -u | head -n 80
    fail "clang-tidy: $FINDINGS finding(s) in files of Emporium, exit status $status (log: $TIDY_LOG)"
fi
echo "OK: ${#SOURCES[@]} source files analysed, no finding in the ${#OURS[@]} files of Emporium"

printf '\nAll C++ checks passed.\n'
