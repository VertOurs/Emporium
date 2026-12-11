#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 VertOurs (Raphaël Perrin)
# SPDX-License-Identifier: BSD-3-Clause
#
# Render two versions of the icon side by side, to judge a change of
# branding/emporium.svg: each at 16, 22, 32, 48 and 256 px, then the four
# small sizes enlarged four times without smoothing (what the pixels really
# are), on a light and on a dark background. First row of each background:
# the old icon; second row: the new one.
#
# Usage: tools/icon-compare.sh OLD.svg NEW.svg OUT.png
#   e.g. git show HEAD~1:branding/emporium.svg > /tmp/old.svg
#        tools/icon-compare.sh /tmp/old.svg branding/emporium.svg docs/screenshots/icon-compare.png
# Needs rsvg-convert (librsvg) and convert (ImageMagick).

set -euo pipefail
[ $# = 3 ] || { sed -n '5,14p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 2; }
old=$1 new=$2 out=$3
# ImageMagick 7 (Mageia 10) calls the command "magick" and warns at every "convert"
if command -v magick > /dev/null; then
    convert() { magick "$@"; }
fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
height=288
for bg in light dark; do
    color='#EFF0F1'
    [ "$bg" = dark ] && color='#232629'
    for which in old new; do
        src=$old
        [ "$which" = new ] && src=$new
        cells=()
        for size in 16 22 32 48; do
            rsvg-convert -w "$size" -h "$size" "$src" -o "$tmp/$which-$size.png"
            convert -size "$((size + 24))x$height" "xc:$color" "$tmp/$which-$size.png" -gravity center -composite "$tmp/cell-$size.png"
            cells+=("$tmp/cell-$size.png")
        done
        for size in 16 22 32 48; do
            convert "$tmp/$which-$size.png" -filter point -resize 400% "$tmp/zoom.png"
            convert -size "$((size * 4 + 24))x$height" "xc:$color" "$tmp/zoom.png" -gravity center -composite "$tmp/cell-zoom-$size.png"
            cells+=("$tmp/cell-zoom-$size.png")
        done
        rsvg-convert -w 256 -h 256 "$src" -o "$tmp/$which-256.png"
        convert -size "$((256 + 32))x$height" "xc:$color" "$tmp/$which-256.png" -gravity center -composite "$tmp/cell-256.png"
        cells+=("$tmp/cell-256.png")
        convert "${cells[@]}" +append "$tmp/row-$bg-$which.png"
    done
done
convert "$tmp/row-light-old.png" "$tmp/row-light-new.png" "$tmp/row-dark-old.png" "$tmp/row-dark-new.png" -append "$out"
echo "Written: $out"
