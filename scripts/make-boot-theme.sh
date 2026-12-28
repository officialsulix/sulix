#!/bin/bash
# Draw the SuliX boot screen (a Plymouth theme) from the pictures in assets/boot.
# Usage: make-boot-theme.sh ROOTFS
#
# Plymouth does not turn pictures itself, so the turning spinner is drawn here
# as one picture per step, with a word under it. The word is part of the
# picture, so restarting and powering off have their own themes. The drop-ins in
# overlay/usr/lib/systemd/system/plymouth-*.service.d choose them.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
ART=${ROOT}/assets/boot
THEMES=$1/usr/share/plymouth/themes
OUT=${THEMES}/sulix

SCALE=50   # percent of the size in the 1920x1080 design, so it fits small screens
STEPS=45   # Plymouth shows 30 pictures a second: one turn takes 1.5 seconds

px() { echo $(( $1 * SCALE / 100 )); }
# White on black becomes white on transparent, so the background shows through.
cutout=(-colorspace gray -alpha copy -fill white -colorize 100)

convert "${ART}/background.png" "${OUT}/background-tile.png"
convert "${ART}/logo.png" -fuzz 15% -trim +repage -resize "$(px 1240)x" \
  "${cutout[@]}" "${OUT}/watermark.png"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
ring=$(px 140)
gap=$(px 36)

# spinner WORD OUTDIR: draw every step of the spinner with the word under it.
spinner() {
  local word=$1 out=$2 text_w text_h height i
  # The word pictures share one letter size: 397 pixels there are 300 in the design.
  text_w=$(identify -format '%w' "${ART}/${word}.png")
  convert "${ART}/${word}.png" -resize "$(( text_w * $(px 300) / 397 ))x" \
    "${cutout[@]}" "${tmp}/text.png"
  read -r text_w text_h < <(identify -format '%w %h\n' "${tmp}/text.png")
  # As much empty space above the ring as the word takes below it: Plymouth
  # places the middle of the picture, and that must be the middle of the ring.
  height=$(( ring + 2 * (gap + text_h) ))
  for ((i = 0; i < STEPS; i++)); do
    # A positive angle turns clockwise.
    convert "${ART}/spinner.png" -virtual-pixel black \
      -distort SRT "$(( i * 360 / STEPS ))" -resize "${ring}x${ring}" \
      "${cutout[@]}" "${tmp}/ring.png"
    convert -size "${text_w}x${height}" xc:none \
      "${tmp}/ring.png" -gravity Center -composite \
      "${tmp}/text.png" -gravity South -composite \
      "$(printf '%s/throbber-%04d.png' "$out" "$(( i + 1 ))")"
  done
}

# variant NAME WORD POSITION: the same screen with another word. Longer words
# sit further right, to stay clear of the logo on a 1024 pixel wide screen.
variant() {
  local out=${THEMES}/$1 file
  mkdir -p "$out"
  for file in "${OUT}"/*.png; do
    [[ "$file" == */throbber-* ]] || ln -sf "../sulix/${file##*/}" "$out/"
  done
  sed -e "s|^ImageDir=.*|ImageDir=/usr/share/plymouth/themes/$1|" \
    -e "s|^HorizontalAlignment=.*|HorizontalAlignment=$3|" \
    "${OUT}/sulix.plymouth" > "${out}/$1.plymouth"
  spinner "$2" "$out"
  chmod 644 "${out}/$1.plymouth" "$out"/throbber-*
}

# Fedora's own pictures for the disk password box.
for name in bullet capslock entry keyboard keymap-render lock; do
  cp "${THEMES}/spinner/${name}.png" "${OUT}/"
done

spinner loading "$OUT"
chmod 644 "${OUT}"/*
variant sulix-reboot rebooting .78
variant sulix-poweroff powering-off .81
