#!/bin/bash
# Join SuliX ISO parts if needed and check the image and its boot records.
#
#   ./scripts/check-iso.sh [path/to/SuliX-x86_64.vX.Y.Z.iso]
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
say() { printf '%s\n' "$*"; }
die() { printf 'check-iso: %s\n' "$*" >&2; exit 1; }

iso=${1:-}
if [[ -z "$iso" ]]; then
  shopt -s nullglob
  isos=("${ROOT}"/work/*.iso)
  ((${#isos[@]})) || die "no .iso given and none found in ${ROOT}/work"
  iso=${isos[0]}
fi

# Join downloaded parts when they exist and the ISO is missing or incomplete.
if [[ ! -f "$iso" ]]; then
  part0="${iso}.part0" part1="${iso}.part1"
  if [[ -f "$part0" && -f "$part1" ]]; then
    say "Joining ${part0##*/} + ${part1##*/} -> ${iso##*/}"
    cat "$part0" "$part1" > "$iso"
  else
    die "ISO not found: ${iso}"
  fi
fi

if [[ -f "${iso}.sha256" ]]; then
  say "Checking ${iso}.sha256"
  (cd "$(dirname "$iso")" && sha256sum -c "$(basename "${iso}.sha256")")
else
  say "No .sha256 file next to ${iso}; checksum is:"
  sha256sum "$iso"
fi

if command -v checkisomd5 >/dev/null 2>&1; then
  say "Checking ISO media checksum"
  checkisomd5 "$iso" || die "media checksum failed"
fi

say "Checking volume ID, GPT, EFI partition and El Torito boot image"
python3 - "$iso" << 'PY'
import struct, sys
with open(sys.argv[1], "rb") as f:
    f.seek(32768 + 40)
    volid = f.read(32).decode("ascii").strip()
    if not volid.startswith("SULIX"):
        sys.exit(f"volume id is '{volid}', expected a SULIX_* id")
    print("  volume id:", volid)
    f.seek(512)
    if f.read(8) != b"EFI PART":
        sys.exit("no GPT: USB UEFI boot will not work")
    esp = bytes.fromhex("28732ac11ff8d211ba4b00a0c93ec93b")
    f.seek(1024)
    starts = [struct.unpack("<Q", e[32:40])[0]
              for e in (f.read(128) for _ in range(128)) if e[:16] == esp]
    if not starts:
        sys.exit("no EFI system partition")
    f.seek(starts[0] * 512)
    sector = f.read(512)
    if b"FAT" not in sector or sector[510:] != b"\x55\xaa":
        sys.exit("EFI partition entry does not point at a FAT filesystem")
    print("  GPT + EFI partition: ok")
PY

if command -v xorriso >/dev/null 2>&1; then
  xorriso -indev "$iso" -report_el_torito plain 2>/dev/null |
    grep 'El Torito boot img' >/dev/null || die "no El Torito boot image"
fi

say "OK: ${iso} is ready to write to a USB stick."
