#!/bin/bash
# Rebuild a bootable SuliX live ISO from the extracted Fedora 45 COSMIC tree.
#
#   ./scripts/build-iso.sh
#
# Needs: fakeroot, fsck.erofs, mkfs.erofs, xorriso, convert
# Reads:  iso-work/iso-tree  (Fedora COSMIC live tree plus its EROFS root)
# Writes: work/SuliX-45-COSMIC-x86_64.iso
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
BUILD=${ROOT}/work/build
STAGE=${BUILD}/iso-tree
VOLID=SULIX_45_COSMIC
OUT=${ROOT}/work/SuliX-45-COSMIC-x86_64.iso
BASE_ISO=${ROOT}/work/.sulix-mkisofs.iso

for cmd in fakeroot fsck.erofs mkfs.erofs xorriso convert python3 rsync; do
  command -v "$cmd" >/dev/null || { echo "missing ${cmd}" >&2; exit 1; }
done
[[ -d ${ROOT}/iso-work/iso-tree/boot/grub2 ]] || { echo "iso-work/iso-tree is incomplete" >&2; exit 1; }
[[ -f "$BASE_ISO" ]] || { echo "missing ${BASE_ISO} (needed for the hybrid system area)" >&2; exit 1; }

export ROOTFS=${BUILD}/rootfs
fakeroot -- bash "${ROOT}/scripts/stage-rootfs.sh"

echo "staging ISO tree"
rm -rf "$STAGE"
mkdir -p "$STAGE"
rsync -a --exclude 'LiveOS/squashfs.img' "${ROOT}/iso-work/iso-tree/" "${STAGE}/"
install -d "${STAGE}/LiveOS"
mv -f "${BUILD}/squashfs.img" "${STAGE}/LiveOS/squashfs.img"

grub_src=${STAGE}/boot/grub2/grub.cfg.bak
[[ -f "$grub_src" ]] || grub_src=${STAGE}/boot/grub2/grub.cfg
sed \
  -e 's/set default="1"/set default="0"/' \
  -e 's/Fedora-CSMC-Live-45/SULIX_45_COSMIC/g' \
  -e 's/Start Fedora-COSMIC-Live in basic graphics mode/Start SuliX in basic graphics mode/' \
  -e 's/Test this media \& start Fedora-COSMIC-Live/Test this media \& start SuliX/' \
  -e 's/Start Fedora-COSMIC-Live/Start SuliX/' \
  -e 's/ selinux=0//g' \
  "$grub_src" > "${STAGE}/boot/grub2/grub.cfg"

if grep -R -n --binary-files=without-match --exclude-dir=LiveOS 'Fedora-CSMC-Live-45' "$STAGE" >&2; then
  echo "volume label still referenced in the ISO tree" >&2
  exit 1
fi
grep -q 'root=live:CDLABEL=SULIX_45_COSMIC' "${STAGE}/boot/grub2/grub.cfg"
grep -q 'selinux=0' "${STAGE}/boot/grub2/grub.cfg" && { echo "selinux=0 is still on the kernel command line" >&2; exit 1; }

dd if="$BASE_ISO" of="${BUILD}/system-area.img" bs=512 count=16 status=none

echo "writing ${OUT}"
rm -f "$OUT"
xorriso -as mkisofs \
  -o "$OUT" \
  -V "$VOLID" \
  -iso-level 3 \
  -r -J \
  -G "${BUILD}/system-area.img" \
  -c '/boot.catalog' \
  -b '/[BOOT]/1-Boot-NoEmul.img' \
  -no-emul-boot \
  -boot-load-size 4 \
  -boot-info-table \
  -eltorito-alt-boot \
  -e '/[BOOT]/2-Boot-NoEmul.img' \
  -no-emul-boot \
  -boot-load-size 61440 \
  "$STAGE"

check=${BUILD}/grub.check.cfg
xorriso -osirrox on -indev "$OUT" -extract /boot/grub2/grub.cfg "$check" >/dev/null
vol=$(xorriso -indev "$OUT" -pvd_info 2>/dev/null | awk -F: '/Volume Id/{gsub(/ /,"",$2); print $2}')
if [[ "$vol" != "$VOLID" ]]; then
  echo "volume id is '${vol}', expected ${VOLID}" >&2
  exit 1
fi
if ! grep -q "root=live:CDLABEL=${VOLID}" "$check"; then
  echo "grub CDLABEL does not match ${VOLID}" >&2
  exit 1
fi
if ! xorriso -indev "$OUT" -report_el_torito plain 2>/dev/null | grep -q 'El Torito boot img'; then
  echo "ISO has no El Torito boot image" >&2
  exit 1
fi

rm -rf "$ROOTFS"
echo "built ${OUT}"
ls -lh "$OUT"
