#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# Before and after report of the screenshots: compares the pictures of
# docs/screenshots/ in the working tree (as "tools/check.sh --screenshots"
# has just rendered them) with the ones of a git reference, and writes one
# HTML file that shows, for each picture that changed, the old one, the new
# one and their difference. Pictures that did not change are only counted.
#
# It judges nothing and always ends with code 0 when it could compare: a
# person reads the report.
#
# Usage: tools/screenshot-report.sh [REFERENCE] [OUTPUT.html]
#   REFERENCE    where the "before" pictures are (default: origin/Main)
#   OUTPUT.html  the report (default: <build directory>/screenshot-report.html)
#
# Needs ImageMagick (Mageia: dnf install imagemagick).
#
# Environment:
#   EMPORIUM_BUILD_DIR         build directory (default: <repo>/build-check)
#   EMPORIUM_SCREENSHOT_FUZZ   how far a colour may move and still count as
#                              the same (default: 2%)
#   EMPORIUM_SCREENSHOT_PIXELS how many pixels may differ before a picture
#                              counts as changed (default: 0)
#
# tools/screenshot-variation.txt lists the pictures that vary from one run
# to the next by nature (an animation, a random order of the test backend),
# with a number of pixels of their own and the reason.

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BUILD_DIR=${EMPORIUM_BUILD_DIR:-$ROOT/build-check}
REFERENCE=${1:-origin/Main}
OUTPUT=${2:-$BUILD_DIR/screenshot-report.html}
FUZZ=${EMPORIUM_SCREENSHOT_FUZZ:-2%}
ALLOWED=${EMPORIUM_SCREENSHOT_PIXELS:-0}
VARIATION=$ROOT/tools/screenshot-variation.txt
SHOTS=docs/screenshots

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
    sed -n '4,/^$/{/^$/!p}' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 0
fi

fail() { printf 'tools/screenshot-report.sh: %s\n' "$*" >&2; exit 1; }

if command -v compare > /dev/null; then
    COMPARE=(compare)
elif command -v magick > /dev/null; then
    COMPARE=(magick compare)
else
    fail "ImageMagick not found (Mageia: dnf install imagemagick)"
fi

cd "$ROOT"
git rev-parse --verify --quiet "$REFERENCE^{commit}" > /dev/null || fail "$REFERENCE is not a commit of this repository"

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/before" "$WORK/diff" "$(dirname "$OUTPUT")"

# The pictures of the reference, by name. Only the top of docs/screenshots/,
# where tools/check.sh renders: the pictures of the README, in
# docs/screenshots/readme/, are taken in a VM and never rendered again.
mapfile -t BEFORE < <(git ls-tree --name-only "$REFERENCE" -- "$SHOTS/" | grep '\.png$' | sed "s|^$SHOTS/||" | sort)
for name in "${BEFORE[@]}"; do
    mkdir -p "$WORK/before/$(dirname "$name")"
    git show "$REFERENCE:$SHOTS/$name" > "$WORK/before/$name"
done
mapfile -t AFTER < <(cd "$SHOTS" && find . -maxdepth 1 -name '*.png' | sed 's|^\./||' | sort)
mapfile -t NAMES < <(printf '%s\n' "${BEFORE[@]}" "${AFTER[@]}" | grep -v '^$' | sort -u)

# allowed_for NAME: how many pixels of this picture may differ
allowed_for() {
    local pattern pixels reason
    if [ -f "$VARIATION" ]; then
        while read -r pattern pixels reason; do
            case $pattern in "" | "#"*) continue ;; esac
            # shellcheck disable=SC2254  # a pattern on purpose
            case $1 in
                $pattern)
                    if [[ $pixels =~ ^[0-9]+$ ]] && [ -n "$reason" ]; then
                        echo "$pixels"
                        return
                    fi
                    ;;
            esac
        done < "$VARIATION"
    fi
    echo "$ALLOWED"
}

embed() { printf 'data:image/png;base64,%s' "$(base64 -w 0 "$1")"; }
escape() { printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g'; }

ROWS=$WORK/rows.html
: > "$ROWS"
changed=0 added=0 removed=0 same=0 varied=0
LIST=()
VARIED=()
for name in "${NAMES[@]}"; do
    old=$WORK/before/$name
    new=$SHOTS/$name
    label=$(escape "$name")
    if [ ! -f "$old" ]; then
        added=$((added + 1))
        LIST+=("$name (new)")
        printf '<tr><th>%s<br><small>new</small></th><td></td><td><img src="%s" alt="after"></td><td></td></tr>\n' "$label" "$(embed "$new")" >> "$ROWS"
        continue
    fi
    if [ ! -f "$new" ]; then
        removed=$((removed + 1))
        LIST+=("$name (removed)")
        printf '<tr><th>%s<br><small>removed</small></th><td><img src="%s" alt="before"></td><td></td><td></td></tr>\n' "$label" "$(embed "$old")" >> "$ROWS"
        continue
    fi
    if cmp -s "$old" "$new"; then
        same=$((same + 1))
        continue
    fi
    diff=$WORK/diff/$(printf '%s' "$name" | tr '/' '_')
    # compare prints the number of pixels that differ on its error output and
    # ends with code 1 when there are some, 2 when it cannot compare (two sizes)
    # ("17.4549 (1.70458e-05)" with ImageMagick 7: the first number, rounded up)
    pixels=$("${COMPARE[@]}" -metric AE -fuzz "$FUZZ" "$old" "$new" "$diff" 2>&1 > /dev/null || true)
    pixels=${pixels%% *}
    if [[ $pixels =~ ^[0-9]+(\.[0-9]+)?(e[+-]?[0-9]+)?$ ]]; then
        pixels=$(awk -v n="$pixels" 'BEGIN { p = int(n); if (p < n) p++; print p }')
        limit=$(allowed_for "$name")
        if [ "$pixels" -le "$limit" ]; then
            if [ "$pixels" -gt "$ALLOWED" ]; then
                varied=$((varied + 1))
                VARIED+=("$name ($pixels pixels differ, up to $limit are its usual variation)")
            else
                same=$((same + 1))
            fi
            continue
        fi
        note="$pixels pixels differ"
    else
        note="not the same size"
        diff=
    fi
    changed=$((changed + 1))
    LIST+=("$name ($note)")
    {
        printf '<tr><th>%s<br><small>%s</small></th>' "$label" "$note"
        printf '<td><img src="%s" alt="before"></td>' "$(embed "$old")"
        printf '<td><img src="%s" alt="after"></td>' "$(embed "$new")"
        if [ -n "$diff" ] && [ -f "$diff" ]; then
            printf '<td><img src="%s" alt="difference"></td>' "$(embed "$diff")"
        else
            printf '<td></td>'
        fi
        printf '</tr>\n'
    } >> "$ROWS"
done

SUMMARY="$changed changed, $added new, $removed removed, $same unchanged, $varied within their usual variation (compared with $REFERENCE, $(git rev-parse --short "$REFERENCE"))"
{
    cat << EOF
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Emporium: screenshots before and after</title>
<style>
body { font-family: sans-serif; margin: 1.5em; }
table { border-collapse: collapse; width: 100%; }
th, td { border: 1px solid #999; padding: 6px; vertical-align: top; text-align: left; }
td { width: 30%; }
img { max-width: 100%; height: auto; }
small { font-weight: normal; }
</style>
</head>
<body>
<h1>Emporium: screenshots before and after</h1>
<p>$(escape "$SUMMARY"). Pictures rendered by <code>tools/check.sh --screenshots</code>; two colours closer than $(escape "$FUZZ") count as the same. Only the pictures that changed are shown.</p>
EOF
    if [ -s "$ROWS" ]; then
        echo '<table>'
        echo '<tr><th>Picture</th><th>Before</th><th>After</th><th>Difference</th></tr>'
        cat "$ROWS"
        echo '</table>'
    else
        echo '<p>No picture changed.</p>'
    fi
    if [ "${#VARIED[@]}" -gt 0 ]; then
        echo '<p>Not shown, within the variation these pictures have from one run to the next (<code>tools/screenshot-variation.txt</code>):</p><ul>'
        for line in "${VARIED[@]}"; do
            printf '<li>%s</li>\n' "$(escape "$line")"
        done
        echo '</ul>'
    fi
    echo '</body></html>'
} > "$OUTPUT"

echo "Screenshots: $SUMMARY"
if [ "${#LIST[@]}" -gt 0 ]; then
    printf '  %s\n' "${LIST[@]}"
fi
if [ "${#VARIED[@]}" -gt 0 ]; then
    printf '  not shown: %s\n' "${VARIED[@]}"
fi
echo "Report: $OUTPUT"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    {
        echo "### Screenshots: $SUMMARY"
        echo
        if [ "${#LIST[@]}" -gt 0 ]; then
            printf -- '- %s\n' "${LIST[@]}"
        fi
        if [ "${#VARIED[@]}" -gt 0 ]; then
            printf -- '- not shown: %s\n' "${VARIED[@]}"
        fi
    } >> "$GITHUB_STEP_SUMMARY"
fi
