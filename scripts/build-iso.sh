#!/bin/bash
# Build a bootable SuliX live ISO from the official Fedora 45 COSMIC live ISO.
#
#   sudo ./scripts/build-iso.sh
#
# Needs: root, fsck.erofs, mkfs.erofs, xorriso, implantisomd5, convert,
#        python3, rsync, curl, cpio, rpmbuild
# Reads:  the Fedora ISO (fetched and verified by fetch-base.sh), overlay, assets
# Writes: work/SuliX-x86_64.v<VERSION>.iso and its .sha256
#
# Set SRC to use a different live root image, for example one changed by hand:
#   sudo SRC=$PWD/iso-work/squashfs-orig.img ./scripts/build-iso.sh
set -euo pipefail
# Some computers set this to give every file the same date. Then the font cache no
# longer matches the fonts, and SuliX rebuilds it at every start, which is slow.
unset SOURCE_DATE_EPOCH

ROOT=$(cd "$(dirname "$0")/.." && pwd)
BUILD=${ROOT}/work/build
BASE_ISO=${ROOT}/work/base/Fedora-COSMIC-Live-45-1.4.x86_64.iso
BASE_VOLID=Fedora-CSMC-Live-45
VERSION=$(cat "${ROOT}/VERSION")
VOLID=SULIX_${VERSION//./_}
OUT=${ROOT}/work/SuliX-x86_64.v${VERSION}.iso

[[ $EUID -eq 0 ]] || { echo "run this with sudo: it installs packages inside the new system" >&2; exit 1; }
for cmd in fsck.erofs mkfs.erofs xorriso implantisomd5 checkisomd5 convert python3 rsync curl cpio rpmbuild unshare; do
  command -v "$cmd" >/dev/null || { echo "missing ${cmd}" >&2; exit 1; }
done

bash "${ROOT}/scripts/fetch-base.sh"
bash "${ROOT}/scripts/build-rpms.sh"
mkdir -p "$BUILD"

if [[ -z "${SRC:-}" ]]; then
  SRC=${BUILD}/base-squashfs.img
  rm -f "$SRC"
  xorriso -osirrox on -indev "$BASE_ISO" \
    -extract /LiveOS/squashfs.img "$SRC" 2>/dev/null
fi
export SRC
export ROOTFS=${BUILD}/rootfs
OUT_IMG=${BUILD}/squashfs.img
OUT=$OUT_IMG bash "${ROOT}/scripts/stage-rootfs.sh"

echo "rebranding the boot menu"
base_cfg=${BUILD}/grub.base.cfg
cfg=${BUILD}/grub.cfg
rm -f "$base_cfg" "$cfg"
xorriso -osirrox on -indev "$BASE_ISO" -extract /boot/grub2/grub.cfg "$base_cfg" 2>/dev/null
sed \
  -e 's/set default="1"/set default="0"/' \
  -e "s/${BASE_VOLID}/${VOLID}/g" \
  -e 's/Fedora-COSMIC-Live/SuliX/g' \
  "$base_cfg" > "$cfg"
if grep -qE "${BASE_VOLID}|Fedora-COSMIC-Live|selinux=0" "$cfg"; then
  echo "boot menu still has Fedora names or selinux=0" >&2
  exit 1
fi
grep -q "root=live:CDLABEL=${VOLID}" "$cfg" || { echo "boot menu does not point at ${VOLID}" >&2; exit 1; }

# The boot loader looks on every disk for one small file, then uses the boot menu
# next to it. Fedora's file name is the same in every ISO built from this base,
# so with an older SuliX stick or disc connected it could start that one instead.
# A name made from the version makes this ISO find only itself. The old file
# stays, because the BIOS boot image may still look for it.
old_marker=$(grep -oE '/boot/0x[0-9a-f]{8}' "$cfg" | head -n 1)
[[ -n "$old_marker" ]] || { echo "boot menu has no disk marker" >&2; exit 1; }
marker=/boot/0x$(printf '%s' "$VOLID" | sha256sum | cut -c1-8)
bootcfg=${BUILD}/bootcfg
rm -rf --one-file-system "$bootcfg"
mkdir -p "$bootcfg"
printf '%s\n' "$VOLID" > "${bootcfg}/marker"
sed -i "s|${old_marker}|${marker}|g" "$cfg"
marker_maps=(-map "${bootcfg}/marker" "$marker")
for f in /boot/grub2/earlyboot.cfg /EFI/BOOT/grub.cfg /EFI/fedora/grub.cfg; do
  mkdir -p "${bootcfg}${f%/*}"
  xorriso -osirrox on -indev "$BASE_ISO" -extract "$f" "${bootcfg}${f}" 2>/dev/null
  chmod u+w "${bootcfg}${f}"
  sed -i "s|${old_marker}|${marker}|g" "${bootcfg}${f}"
  grep -q "$marker" "${bootcfg}${f}" || { echo "${f} does not point at ${marker}" >&2; exit 1; }
  marker_maps+=(-map "${bootcfg}${f}" "$f" -chown 0 "$f" -- -chgrp 0 "$f" -- -chmod 0644 "$f" --)
done

# The boot screen starts before the live system is opened, so its files also go
# into the startup image. The kernel reads archives added to the end of it, and
# later files win.
echo "adding the boot screen"
initrd=${BUILD}/initrd
rm -f "$initrd"
xorriso -osirrox on -indev "$BASE_ISO" -extract /boot/x86_64/loader/initrd "$initrd" 2>/dev/null
chmod u+w "$initrd"
truncate -s %4 "$initrd"
(cd "$ROOTFS" && find etc/plymouth usr/share/plymouth/themes/sulix | sort \
  | cpio -o -H newc -R 0:0 --quiet) >> "$initrd"

# Start from Fedora's ISO and replay its boot setup, so xorriso writes boot
# records and a partition table that fit the new image. Copying the first
# sectors of another ISO leaves them pointing at the wrong place, and the
# result does not start from a USB stick.
echo "writing ${OUT}"
rm -f "$OUT" "${OUT}.sha256"
xorriso -indev "$BASE_ISO" -outdev "$OUT" \
  -boot_image any replay \
  -volid "$VOLID" \
  -map "$cfg" /boot/grub2/grub.cfg \
  -map "$OUT_IMG" /LiveOS/squashfs.img \
  -map "$initrd" /boot/x86_64/loader/initrd \
  "${marker_maps[@]}" \
  -chown 0 /boot/grub2/grub.cfg /LiveOS/squashfs.img /boot/x86_64/loader/initrd -- \
  -chgrp 0 /boot/grub2/grub.cfg /LiveOS/squashfs.img /boot/x86_64/loader/initrd -- \
  -chmod 0644 /boot/grub2/grub.cfg /LiveOS/squashfs.img /boot/x86_64/loader/initrd --

# The EFI partition holds its own copy of the boot loader's config. The names have
# the same length, so they are replaced in place.
python3 - "$OUT" "$old_marker" "$marker" << 'PY'
import struct, sys
path, old, new = sys.argv[1], sys.argv[2].encode(), sys.argv[3].encode()
assert len(old) == len(new)
esp = bytes.fromhex("28732ac11ff8d211ba4b00a0c93ec93b")
with open(path, "r+b") as f:
    f.seek(1024)
    entries = [e for e in (f.read(128) for _ in range(128)) if e[:16] == esp]
    if not entries:
        sys.exit("ISO has no EFI partition")
    first, last = struct.unpack("<QQ", entries[0][32:48])
    f.seek(first * 512)
    data = f.read((last - first + 1) * 512)
    if old not in data:
        sys.exit("the EFI partition does not name the disk marker")
    f.seek(first * 512)
    f.write(data.replace(old, new))
PY

# "Test this media" in the boot menu needs this checksum.
implantisomd5 "$OUT" >/dev/null

echo "checking ${OUT}"
python3 - "$OUT" "$VOLID" << 'PY'
import struct, sys
path, volid = sys.argv[1:]
with open(path, "rb") as f:
    f.seek(32768 + 40)
    found = f.read(32).decode("ascii").strip()
    if found != volid:
        sys.exit(f"volume id is '{found}', expected {volid}")
    f.seek(512)
    if f.read(8) != b"EFI PART":
        sys.exit("ISO has no GPT, so it will not start from USB in UEFI mode")
    esp = bytes.fromhex("28732ac11ff8d211ba4b00a0c93ec93b")
    f.seek(1024)
    starts = [struct.unpack("<Q", e[32:40])[0]
              for e in (f.read(128) for _ in range(128)) if e[:16] == esp]
    if not starts:
        sys.exit("ISO has no EFI partition")
    f.seek(starts[0] * 512)
    sector = f.read(512)
    if b"FAT" not in sector or sector[510:] != b"\x55\xaa":
        sys.exit("the EFI partition entry does not point at a FAT filesystem")
PY
xorriso -indev "$OUT" -report_el_torito plain 2>/dev/null | grep 'El Torito boot img' >/dev/null || {
  echo "ISO has no El Torito boot image" >&2
  exit 1
}
checkisomd5 "$OUT" >/dev/null || { echo "media checksum does not match" >&2; exit 1; }
(cd "$(dirname "$OUT")" && sha256sum "$(basename "$OUT")" > "$(basename "$OUT").sha256")

rm -rf --one-file-system "$ROOTFS" "$OUT_IMG" "$initrd" "$bootcfg" "${BUILD}/base-squashfs.img"
mv "${ROOT}/work/packages.txt" "${OUT%.iso}.packages.txt"
echo "built ${OUT}"
ls -lh "$OUT"
