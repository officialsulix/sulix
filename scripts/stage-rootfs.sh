#!/bin/bash
# Extract the Fedora COSMIC live root, apply the SuliX overlay, pack EROFS.
# Run under fakeroot so original owners and this overlay's root ownership survive.
set -euo pipefail
umask 022

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SRC=${SRC:-${ROOT}/work/build/base-squashfs.img}
ROOTFS=${ROOTFS:-${ROOT}/work/build/rootfs}
OUT=${OUT:-${ROOT}/work/build/squashfs.img}

if [[ ! -f "$SRC" ]]; then
  echo "live root image not found: ${SRC}" >&2
  exit 1
fi

if [[ "${SULIX_REUSE_ROOTFS:-}" == 1 && -f "${ROOTFS}/usr/lib/os-release" ]]; then
  echo "reusing extracted root at ${ROOTFS}"
else
  echo "extracting ${SRC}"
  rm -rf "$ROOTFS"
  mkdir -p "$ROOTFS"
  fsck.erofs --extract="$ROOTFS" --preserve --xattrs --overwrite "$SRC"
fi

echo "adding packages"
# Unpack the files and record them in SuliX's package database, so dnf can update
# and remove them. rpm --root would need real root. Only for packages without
# install scripts, which this would skip.
db=${ROOTFS}/usr/lib/sysimage/rpm
grep -v '^#' "${ROOT}/scripts/packages.txt" | while read -r _ path; do
  pkg=${ROOT}/work/packages/$(basename "$path")
  if [[ -n "$(rpm -qp --nosignature --scripts --triggers --filetriggers "$pkg")" ]]; then
    echo "$(basename "$pkg") has install scripts, which this build cannot run" >&2
    exit 1
  fi
  rpm2cpio "$pkg" | (cd "$ROOTFS" && cpio -idmu --quiet)
done
mapfile -t pkgs < <(awk -v d="${ROOT}/work/packages" '!/^#/ {n = split($2, p, "/"); print d "/" p[n]}' "${ROOT}/scripts/packages.txt")
rpm --dbpath "$db" --define '_db_backend sqlite' -U --replacepkgs --justdb --noscripts --notriggers --nosignature "${pkgs[@]}"
rpm --dbpath "$db" --define '_db_backend sqlite' -q fastfetch git-core rsms-inter-fonts ImageMagick 7zip

echo "applying overlay"
# Not cp -a: that also copies the build user's folder permissions onto /usr and /etc.
# Fixed modes, so private files here don't become unreadable wallpapers in SuliX.
rsync -rl --chmod=D755,F644 "${ROOT}/overlay/" "${ROOTFS}/"

install -d \
  "${ROOTFS}/usr/share/pixmaps" \
  "${ROOTFS}/usr/share/icons/hicolor/256x256/apps" \
  "${ROOTFS}/usr/share/icons/hicolor/48x48/apps"
convert "${ROOT}/assets/logo.png" -resize 256x256 \
  "${ROOTFS}/usr/share/icons/hicolor/256x256/apps/sulix-logo.png"
convert "${ROOT}/assets/logo.png" -resize 48x48 \
  "${ROOTFS}/usr/share/icons/hicolor/48x48/apps/sulix-logo.png"
install -m 644 "${ROOT}/assets/logo.png" "${ROOTFS}/usr/share/pixmaps/sulix-logo.png"

for size in 48 128 256; do
  install -d "${ROOTFS}/usr/share/icons/hicolor/${size}x${size}/apps"
  convert "${ROOT}/assets/sulix-install.png" -resize "${size}x${size}" \
    "${ROOTFS}/usr/share/icons/hicolor/${size}x${size}/apps/sulix-install.png"
done
install -m 644 "${ROOT}/assets/sulix-install.png" \
  "${ROOTFS}/usr/share/cockpit/branding/sulix/logo.png"
python3 "${ROOT}/scripts/brand-installer.py" "$ROOTFS"
bash "${ROOT}/scripts/make-boot-theme.sh" "$ROOTFS"

# VERSION_ID in os-release stays at Fedora's number: package tools read it to
# find the matching repositories.
VERSION=$(cat "${ROOT}/VERSION")
sed -i "s/@VERSION@/${VERSION}/g" \
  "${ROOTFS}/usr/lib/os-release" "${ROOTFS}/usr/lib/sulix-release" "${ROOTFS}/.buildstamp"

rm -f "${ROOTFS}/etc/skel/.config/cosmic/com.system76.CosmicTheme.Mode/v1/sulix.ron"

if [[ ! -L "${ROOTFS}/etc/hostname" ]]; then
  printf '%s\n' sulix > "${ROOTFS}/etc/hostname"
fi
if [[ ! -e "${ROOTFS}/etc/motd" || -f "${ROOTFS}/etc/motd" ]]; then
  cat > "${ROOTFS}/etc/motd" << EOF
SuliX v${VERSION}
Fedora 45 base. SELinux stays on.
EOF
fi

# New users, including the live one, get this copy.
bashrc="${ROOTFS}/etc/skel/.bashrc"
logo=/usr/share/important/fastfetch/sulix-fastfetch
if ! grep -q '^alias fastfetch=' "$bashrc"; then
  cat >> "$bashrc" <<EOF

# SuliX logo and system details
alias fastfetch='fastfetch -l ${logo}'
alias clff='clear && fastfetch -l ${logo}'

# Show them when a terminal opens. Not in scripts or file copies over SSH, which extra text breaks.
if [[ \$- == *i* ]]; then
  fastfetch
fi
EOF
fi

livesys="${ROOTFS}/usr/libexec/livesys/livesys-main"
sed -i 's/hostnamectl set-hostname "localhost-live"/hostnamectl set-hostname "sulix-live"/' "$livesys"
if ! grep -q 'sulix/brand-live-session' "$livesys"; then
  python3 - "$livesys" << 'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text()
needle = "chown -R liveuser:liveuser /home/liveuser/\n"
hook = (
    "if [ -x /usr/libexec/sulix/brand-live-session ]; then\n"
    "  /usr/libexec/sulix/brand-live-session\n"
    "fi\n"
)
if needle not in text:
    sys.exit("livesys-main has no liveuser chown hook point")
path.write_text(text.replace(needle, hook + needle, 1))
PY
fi

chmod 755 \
  "${ROOTFS}/usr/libexec/sulix/brand-live-session" \
  "${ROOTFS}/usr/bin/sulix-wallpaper" \
  "$livesys"

# Overlay files come from the build user. Record them as root inside fakeroot.
chown -R 0:0 \
  "${ROOTFS}/usr/lib/os-release" \
  "${ROOTFS}/usr/lib/sulix-release" \
  "${ROOTFS}/usr/libexec/sulix" \
  "${ROOTFS}/usr/bin/sulix-wallpaper" \
  "${ROOTFS}/usr/share/sulix" \
  "${ROOTFS}/usr/share/important" \
  "${ROOTFS}/etc/xdg/fastfetch" \
  "${ROOTFS}/usr/share/backgrounds/sulix" \
  "${ROOTFS}/usr/share/pixmaps/sulix-logo.png" \
  "${ROOTFS}/usr/share/icons/hicolor/256x256/apps/sulix-logo.png" \
  "${ROOTFS}/usr/share/icons/hicolor/48x48/apps/sulix-logo.png" \
  "${ROOTFS}"/usr/share/icons/hicolor/{48x48,128x128,256x256}/apps/sulix-install.png \
  "${ROOTFS}/usr/share/cockpit/branding/sulix" \
  "${ROOTFS}/usr/share/cockpit/anaconda-webui" \
  "${ROOTFS}/usr/share/applications/liveinst.desktop" \
  "${ROOTFS}/etc/anaconda/profile.d/sulix.conf" \
  "${ROOTFS}/.buildstamp" \
  "${ROOTFS}/usr/share/plymouth/themes/sulix" \
  "${ROOTFS}/usr/share/plymouth/themes/sulix-reboot" \
  "${ROOTFS}/usr/share/plymouth/themes/sulix-poweroff" \
  "${ROOTFS}/usr/lib/systemd/system/plymouth-reboot.service.d" \
  "${ROOTFS}/usr/lib/systemd/system/plymouth-poweroff.service.d" \
  "${ROOTFS}/etc/plymouth/plymouthd.conf" \
  "${ROOTFS}/usr/share/icons/Universe - Blue" \
  "${ROOTFS}/usr/lib/systemd/user/sulix-wallpaper.path" \
  "${ROOTFS}/usr/lib/systemd/user/sulix-wallpaper.service" \
  "${ROOTFS}/usr/lib/systemd/user/default.target.wants" \
  "${ROOTFS}/usr/share/cosmic/com.system76.CosmicTk" \
  "${ROOTFS}/usr/share/cosmic/com.system76.CosmicBackground/v1/all" \
  "${ROOTFS}/usr/share/cosmic/com.system76.CosmicBackground/v1/same-on-all" \
  "${ROOTFS}/etc/skel/.config/cosmic" \
  "${ROOTFS}/etc/skel/.local" \
  "${ROOTFS}/etc/hostname" \
  "${ROOTFS}/etc/motd"

# Same compression as Fedora's own live image.
COMPRESS=${COMPRESS:-lzma,level=6}
ctx="${ROOTFS}/etc/selinux/targeted/contexts/files/file_contexts"
mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
echo "packing ${OUT}"
if [[ -f "$ctx" ]]; then
  mkfs.erofs -b4096 -C1048576 -z"$COMPRESS" --file-contexts="$ctx" "$OUT" "$ROOTFS"
else
  echo "warning: no file_contexts; SELinux labels will be missing" >&2
  mkfs.erofs -b4096 -C1048576 -z"$COMPRESS" "$OUT" "$ROOTFS"
fi
echo "rootfs image $(du -h "$OUT" | awk '{print $1}')"
