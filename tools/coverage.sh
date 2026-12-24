#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# Line coverage of the C++ files of Emporium: the .cpp and .h files added
# since the upstream tag, without the tests themselves. It reads the counts
# left in a build made by "tools/check.sh --coverage" by every program that
# ran to its end since (the unit tests, the keyboard paths, and the real
# scenarios of "EMPORIUM_BUILD_DIR=build-cov tools/check-real.sh"), and
# compares the result with the reference, tools/coverage-baseline.txt:
#   - below the reference, it fails;
#   - the reference only goes up: it fails when the file holds a lower
#     number than the same file on the main branch.
#
# What is not measured: the QML (no tool here counts the lines of QML that
# run), the files of KDE, and the functions of a header that no program
# uses (the compiler does not emit them, so they count for nothing).
#
# Usage: tools/coverage.sh [--update-baseline]
#   --update-baseline   write the measured number to the reference, when it
#                       is higher
#
# Needs gcovr (the version of .github/requirements-ci.txt).
#
# Environment:
#   EMPORIUM_BUILD_DIR       build directory (default: <repo>/build-cov)
#   EMPORIUM_UPSTREAM_BASE   upstream tag the fork is based on (default: the
#                            one tools/upstream-base.sh prints)
#   EMPORIUM_COVERAGE_REF    where the reference must not be higher
#                            (default: origin/Main, skipped when absent)

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BUILD_DIR=${EMPORIUM_BUILD_DIR:-$ROOT/build-cov}
UPSTREAM_BASE=${EMPORIUM_UPSTREAM_BASE:-$("$ROOT/tools/upstream-base.sh")}
MAIN_REF=${EMPORIUM_COVERAGE_REF:-origin/Main}
BASELINE=$ROOT/tools/coverage-baseline.txt
LOG_DIR=$BUILD_DIR/coverage
UPDATE=0

case ${1:-} in
    --update-baseline) UPDATE=1 ;;
    -h|--help) sed -n '4,/^$/{/^$/!p}' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    "") ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
esac

fail() { printf '\nFAILED: %s\n' "$*" >&2; exit 1; }

command -v gcovr > /dev/null || fail "gcovr not found (pip install -r .github/requirements-ci.txt)"
[ -n "$(find "$BUILD_DIR" -name '*.gcda' -print -quit 2> /dev/null)" ] \
    || fail "no coverage data in $BUILD_DIR: run tools/check.sh --coverage first"

cd "$ROOT"
mapfile -t OURS < <(git diff --name-only --no-renames --diff-filter=A "$UPSTREAM_BASE" -- '*.cpp' '*.h' \
    | grep -v -E '(^|/)(tests|autotests)/' | sort -u)
[ "${#OURS[@]}" -gt 0 ] || fail "no C++ file was added since $UPSTREAM_BASE: wrong EMPORIUM_UPSTREAM_BASE?"

# One --filter per file: a regular expression on the path, relative to the
# directory gcovr runs in (the root of the tree)
FILTERS=()
for file in "${OURS[@]}"; do
    FILTERS+=(--filter "$(printf '%s' "$file" | sed 's/[.[\*^$+?(){}|]/\\&/g')\$")
done

mkdir -p "$LOG_DIR"
gcovr --root "$ROOT" "${FILTERS[@]}" \
    --txt "$LOG_DIR/coverage.txt" \
    --json-summary "$LOG_DIR/coverage.json" --json-summary-pretty \
    "$BUILD_DIR" > "$LOG_DIR/gcovr.log" 2>&1 || { tail -n 20 "$LOG_DIR/gcovr.log"; fail "gcovr (log: $LOG_DIR/gcovr.log)"; }

cat "$LOG_DIR/coverage.txt"

# The number: lines that ran out of the lines of code, one decimal, rounded down
read -r COVERED TOTAL PERCENT MEASURED_FILES < <(python3 - "$LOG_DIR/coverage.json" << 'PY'
import json
import math
import sys

summary = json.load(open(sys.argv[1]))
covered, total = summary["line_covered"], summary["line_total"]
percent = math.floor(1000 * covered / total) / 10 if total else 0.0
print(covered, total, f"{percent:.1f}", len(summary["files"]))
PY
)
[ "$TOTAL" -gt 0 ] || fail "gcovr found no line of the files of Emporium in $BUILD_DIR"

# A file that is in no program of the build has no data: say so, it does not
# count in the number
MISSING=()
for file in "${OURS[@]}"; do
    grep -q -F "\"$file\"" "$LOG_DIR/coverage.json" || MISSING+=("$file")
done

number_of() { sed -n 's/^lines \([0-9][0-9]*\.[0-9]\)$/\1/p' "$1" | head -n 1; }
lower() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 < b + 0) }'; }

[ -f "$BASELINE" ] || fail "$BASELINE is missing"
REFERENCE=$(number_of "$BASELINE")
[ -n "$REFERENCE" ] || fail "$BASELINE has no line \"lines NN.N\""

if [ "$UPDATE" = 1 ] && lower "$REFERENCE" "$PERCENT"; then
    sed -i "s/^lines [0-9][0-9]*\.[0-9]\$/lines $PERCENT/" "$BASELINE"
    echo "tools/coverage-baseline.txt: $REFERENCE -> $PERCENT"
    REFERENCE=$PERCENT
fi

echo
echo "Line coverage of the C++ files of Emporium: $PERCENT % ($COVERED of $TOTAL lines, $MEASURED_FILES files); reference: $REFERENCE %"
if [ "${#MISSING[@]}" -gt 0 ]; then
    echo "No data (in no program that ran): ${MISSING[*]}"
fi

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    {
        echo "### Line coverage of the C++ files of Emporium: $PERCENT % (reference: $REFERENCE %)"
        echo
        echo "$COVERED of $TOTAL lines, $MEASURED_FILES files, during the unit tests, the keyboard paths and the real scenarios. The QML is not measured."
        echo
        echo '```'
        cat "$LOG_DIR/coverage.txt"
        echo '```'
        if [ "${#MISSING[@]}" -gt 0 ]; then
            echo
            echo "No data: ${MISSING[*]}"
        fi
    } >> "$GITHUB_STEP_SUMMARY"
fi

# The reference only goes up
if git rev-parse --verify --quiet "$MAIN_REF:tools/coverage-baseline.txt" > /dev/null; then
    MAIN_REFERENCE=$(git show "$MAIN_REF:tools/coverage-baseline.txt" | sed -n 's/^lines \([0-9][0-9]*\.[0-9]\)$/\1/p' | head -n 1)
    if [ -n "$MAIN_REFERENCE" ] && lower "$REFERENCE" "$MAIN_REFERENCE"; then
        fail "the reference went down: $REFERENCE in this tree, $MAIN_REFERENCE on $MAIN_REF. It only goes up."
    fi
fi

if lower "$PERCENT" "$REFERENCE"; then
    fail "the coverage, $PERCENT %, is below the reference, $REFERENCE %: add the test that is missing"
fi
echo "Coverage OK."
