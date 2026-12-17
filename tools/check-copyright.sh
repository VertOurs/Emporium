#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# Checks that the copyright lines that Emporium writes name VertOurs, the
# name its owner signs with, and only that name ("License" in
# CONTRIBUTING.md, rule 18 of CLAUDE.md). It checks what must be, never
# what is forbidden: no other name is written in this file.
#
#   1. In every file added since the upstream base, and in every file not
#      tracked yet, each SPDX-FileCopyrightText line dated 2026 names
#      exactly VertOurs.
#   2. In every file of KDE modified since the base, each copyright line
#      that speaks of Emporium ("for Emporium") names VertOurs, and each
#      SPDX-FileCopyrightText line dated 2026 that the file did not have at
#      the base names VertOurs, with or without "(changes for Emporium, see
#      CHANGELOG.md)". The copyright lines of KDE (other authors) are
#      neither checked nor changed.
#   3. The places that name the author outside the headers say VertOurs:
#      REUSE.toml, COPYING, the line © of README.md, the <developer><name>
#      of the metainfo and of its template in tools/sync-upstream-l10n.py,
#      the copyright and the author of KAboutData (discover/main.cpp), the
#      Last-Translator of po/fr/emporium.po.
#
# Only the start of a line counts as a header line (after a comment mark),
# so a document that quotes an SPDX line in its text is not checked.
# A failure gives the file, the line and what was expected, never the text
# of the line.
#
# Usage: tools/check-copyright.sh
#
# Environment:
#   EMPORIUM_UPSTREAM_BASE  upstream tag the fork is based on (default: the
#                           default of tools/check.sh)

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"

if [ -n "${EMPORIUM_UPSTREAM_BASE:-}" ]; then
    BASE=$EMPORIUM_UPSTREAM_BASE
else
    # One place for the default: the line UPSTREAM_BASE=… of tools/check.sh
    # (the CI reads it the same way)
    # shellcheck disable=SC2016  # the single quotes keep ${ literal
    BASE=$(sed -n 's/^UPSTREAM_BASE=\${EMPORIUM_UPSTREAM_BASE:-\(.*\)}$/\1/p' tools/check.sh)
fi
git rev-parse --verify --quiet "$BASE^{commit}" > /dev/null \
    || { echo "tools/check-copyright.sh: upstream base '$BASE' not found (git fetch --tags?)" >&2; exit 2; }

AUTHOR=VertOurs
CHANGES_SUFFIX='(changes for Emporium, see CHANGELOG.md)'
YEAR=2026

# Files taken from another project that carry a copyright line of their own
# dated 2026 (rule 18 of CLAUDE.md): "path|holder as written after the
# year", one per entry, each with a comment that names the pull request
# that declared the reuse. None today.
EXCEPTIONS=(
)

PROBLEMS=0
problem() {
    # $1 file, $2 line (or empty), $3 what was expected
    printf '%s%s: %s\n' "$1" "${2:+:$2}" "$3" >&2
    PROBLEMS=$((PROBLEMS + 1))
}

is_exception() {
    local entry
    for entry in "${EXCEPTIONS[@]}"; do
        [ "$entry" = "$1|$2" ] && return 0
    done
    return 1
}

# A header line: optional comment mark, then SPDX-FileCopyrightText and ":"
# (or " = " in REUSE.toml), then an optional "©" or "(C)", the years and the
# holder.
HEADER_RE='^[[:space:]]*(#+|//+|/?\*+|<!--|;+|--|%+)?[[:space:]]*SPDX-FileCopyrightText[[:space:]]*(:|=)[[:space:]]*"?(.*)$'
DATED_RE='^((©|\([Cc]\))[[:space:]]*)?([0-9]{4}([[:space:]]*[-,][[:space:]]*[0-9]{4})*)[[:space:]]+(.*)$'
TRAILER_RE='^(.*[^[:space:]])[[:space:]]*(-->|\*/|")[[:space:]]*$'
# A copyright line that speaks of Emporium, as it must be
EMPORIUM_LINE_RE="(SPDX-FileCopyrightText:[[:space:]]*|©[[:space:]]*|Copyright[[:space:]]+)$YEAR $AUTHOR( \\(changes)? for Emporium"

# Prints the holder of a header line dated $YEAR, or nothing.
holder_of() {
    local line=$1 rest years holder
    [[ $line =~ $HEADER_RE ]] || return 0
    rest=${BASH_REMATCH[3]}
    [[ $rest =~ $DATED_RE ]] || return 0
    years=${BASH_REMATCH[3]}
    holder=${BASH_REMATCH[5]}
    [[ $years == *$YEAR* ]] || return 0
    # Without the end of a comment or of a TOML string
    [[ $holder =~ $TRAILER_RE ]] && holder=${BASH_REMATCH[1]}
    printf '%s' "$holder"
}

# --- 1. Files added since the base ------------------------------------------

mapfile -d '' -t ADDED < <(
    {
        git diff -z --name-only --no-renames --diff-filter=A "$BASE" --
        git ls-files -z --others --exclude-standard
    } | sort -z -u
)
added_lines=0
# "file:line:text" of every line that holds the word, binary files left out
while IFS= read -r hit; do
    file=${hit%%:*}
    rest=${hit#*:}
    lineno=${rest%%:*}
    line=${rest#*:}
    holder=$(holder_of "$line")
    [ -n "$holder" ] || continue
    added_lines=$((added_lines + 1))
    [ "$holder" = "$AUTHOR" ] && continue
    is_exception "$file" "$holder" && continue
    problem "$file" "$lineno" "a copyright line dated $YEAR must name exactly $AUTHOR"
done < <([ "${#ADDED[@]}" -eq 0 ] || grep -I -s -n -H -F 'SPDX-FileCopyrightText' -- "${ADDED[@]}" || true)
echo "Files added since $BASE: ${#ADDED[@]}; copyright lines dated $YEAR: $added_lines"

# --- 2. Files of KDE modified since the base --------------------------------

mapfile -d '' -t MODIFIED < <(git diff -z --name-only --no-renames --diff-filter=M "$BASE" --)
modified_lines=0
if [ "${#MODIFIED[@]}" -gt 0 ]; then
    # Copyright lines that speak of Emporium, anywhere in the file
    while IFS= read -r hit; do
        file=${hit%%:*}
        rest=${hit#*:}
        lineno=${rest%%:*}
        line=${rest#*:}
        modified_lines=$((modified_lines + 1))
        [[ $line =~ $EMPORIUM_LINE_RE ]] && continue
        problem "$file" "$lineno" "a copyright line for Emporium must name $AUTHOR"
    done < <(grep -I -n -H -E '(SPDX-FileCopyrightText|©|Copyright).*for Emporium' -- "${MODIFIED[@]}" || true)

    # Header lines dated $YEAR that the file did not have at the base: the
    # added lines of the diff, with their line numbers in the working tree
    while IFS= read -r hit; do
        file=${hit%%:*}
        rest=${hit#*:}
        lineno=${rest%%:*}
        line=${rest#*:}
        holder=$(holder_of "$line")
        [ -n "$holder" ] || continue
        modified_lines=$((modified_lines + 1))
        [ "$holder" = "$AUTHOR" ] && continue
        [ "$holder" = "$AUTHOR $CHANGES_SUFFIX" ] && continue
        is_exception "$file" "$holder" && continue
        problem "$file" "$lineno" "a copyright line dated $YEAR added for Emporium must name $AUTHOR"
    done < <(git diff -U0 --no-renames --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ "$BASE" -- "${MODIFIED[@]}" | awk '
        /^diff --git / { header = 1; file = ""; next }
        header && /^\+\+\+ b\// { file = substr($0, 7); next }
        /^@@ /         { header = 0; split($3, at, ","); n = substr(at[1], 2) + 0; next }
        header         { next }
        /^\+/          { if (file != "" && index($0, "SPDX-FileCopyrightText")) print file ":" n ":" substr($0, 2); n++ }')
fi
echo "Files of KDE modified since $BASE: ${#MODIFIED[@]}; copyright lines of Emporium: $modified_lines"

# --- 3. The places that name the author --------------------------------------

# $1 file, $2 lines to look at (ERE), $3 what each of them must be (ERE),
# $4 what is expected, in words. At least one line must be there.
expect_all() {
    local file=$1 select=$2 want=$3 words=$4 found=0 i
    local -a lines
    [ -f "$file" ] || { problem "$file" "" "file not found ($words)"; return; }
    mapfile -t lines < "$file"
    for i in "${!lines[@]}"; do
        [[ ${lines[i]} =~ $select ]] || continue
        found=$((found + 1))
        [[ ${lines[i]} =~ $want ]] || problem "$file" "$((i + 1))" "$words"
    done
    [ "$found" -gt 0 ] || problem "$file" "" "no line found: $words"
}

# The <name> of <developer>: the line after the opening tag
expect_developer() {
    local file=$1 lineno
    lineno=$(grep -n -E '^[[:space:]]*<developer( |>)' "$file" | head -n 1 | cut -d: -f1 || true)
    if [ -z "$lineno" ]; then
        problem "$file" "" "no <developer> element"
        return
    fi
    lineno=$((lineno + 1))
    sed -n "${lineno}p" "$file" | grep -q -x -E "[[:space:]]*<name>$AUTHOR</name>" \
        || problem "$file" "$lineno" "the <name> of <developer> must be $AUTHOR"
}

# Every annotation of REUSE.toml dated 2026 is checked by part 1 (the file
# is Emporium's); at least one of them must name the author.
grep -q -x -F "SPDX-FileCopyrightText = \"$YEAR $AUTHOR\"" REUSE.toml \
    || problem REUSE.toml "" "no annotation names $AUTHOR"
expect_all COPYING "^Copyright $YEAR " "^Copyright $YEAR $AUTHOR\$" \
    "the copyright of Emporium must be \"Copyright $YEAR $AUTHOR\""
expect_all README.md "^© $YEAR " "^© $YEAR $AUTHOR for Emporium;" \
    "the line © must start with \"© $YEAR $AUTHOR for Emporium;\""
expect_developer discover/io.github.vertours.Emporium.metainfo.xml
expect_developer tools/sync-upstream-l10n.py
expect_all discover/main.cpp 'addAuthor\(' "addAuthor\\(QStringLiteral\\(\"$AUTHOR\"\\)," \
    "the author of KAboutData must be \"$AUTHOR\""
expect_all discover/main.cpp "\"© $YEAR " "\"© $YEAR $AUTHOR\\\\n" \
    "the copyright of KAboutData must start with \"© $YEAR $AUTHOR\""
expect_all po/fr/emporium.po '^"Last-Translator: ' "^\"Last-Translator: $AUTHOR\\\\n\"\$" \
    "the Last-Translator must be $AUTHOR"
echo "Places that name the author: checked"

if [ "$PROBLEMS" -gt 0 ]; then
    echo "$PROBLEMS copyright line(s) do not name $AUTHOR (see above)" >&2
    exit 1
fi
echo "Copyright lines: OK"
