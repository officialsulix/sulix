#!/bin/bash
# Draw the SuliX boot screen (a Plymouth theme) from the pictures in assets/boot.
# Usage: make-boot-theme.sh ROOTFS
#
# Plymouth does not turn pictures itself, so the turning spinner is drawn here
# as one picture per step, with the word "Loading" beside it.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
ART=${ROOT}/assets/boot
THEMES=$1/usr/share/plymouth/themes
OUT=${THEMES}/sulix

SCALE=70   # percent of the size in the 1920x1080 design, so it fits small screens
STEPS=45   # Plymouth shows 30 pictures a second: one turn takes 1.5 seconds

px() { echo $(( $1 * SCALE / 100 )); }
# White on black becomes white on transparent, so the background shows through.
cutout=(-colorspace gray -alpha copy -fill white -colorize 100)

convert "${ART}/background.png" "${OUT}/background-tile.png"
convert "${ART}/logo.png" -fuzz 15% -trim +repage -resize "$(px 1062)x" \
  "${cutout[@]}" "${OUT}/watermark.png"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
convert "${ART}/loading.png" -resize "${SCALE}%" "${cutout[@]}" "${tmp}/text.png"
read -r text_w text_h < <(identify -format '%w %h\n' "${tmp}/text.png")
ring=$(px 107)
gap=$(px 46)
height=$(( ring > text_h ? ring : text_h ))
for ((i = 0; i < STEPS; i++)); do
  # A positive angle turns clockwise.
  convert "${ART}/spinner.png" -virtual-pixel black \
    -distort SRT "$(( i * 360 / STEPS ))" -resize "${ring}x${ring}" \
    "${cutout[@]}" "${tmp}/ring.png"
  convert -size "$(( text_w + gap + ring ))x${height}" xc:none \
    "${tmp}/text.png" -gravity West -composite \
    "${tmp}/ring.png" -gravity East -composite \
    "$(printf '%s/throbber-%04d.png' "$OUT" "$(( i + 1 ))")"
done

# Fedora's own pictures for the disk password box.
for name in bullet capslock entry keyboard keymap-render lock; do
  cp "${THEMES}/spinner/${name}.png" "${OUT}/"
done
chmod 644 "${OUT}"/*
