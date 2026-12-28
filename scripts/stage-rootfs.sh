#!/bin/bash
# Turn Fedora's COSMIC live system into SuliX and pack it. build-iso.sh runs this as root.
#
# The system is changed from the inside, with its own dnf, so packages are
# installed, updated and removed exactly as on a running computer.
set -euo pipefail
umask 022
unset SOURCE_DATE_EPOCH  # see build-iso.sh

# Private mounts: they disappear with this script, whatever happens to it.
if [[ "${SULIX_UNSHARED:-}" != 1 ]]; then
  SULIX_UNSHARED=1 exec unshare --mount --propagation private -- bash "$0" "$@"
fi

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SRC=${SRC:-${ROOT}/work/build/base-squashfs.img}
ROOTFS=${ROOTFS:-${ROOT}/work/build/rootfs}
OUT=${OUT:-${ROOT}/work/build/squashfs.img}
VERSION=$(cat "${ROOT}/VERSION")

if [[ ! -f "$SRC" ]]; then
  echo "live root image not found: ${SRC}" >&2
  exit 1
fi

echo "extracting ${SRC}"
rm -rf --one-file-system "$ROOTFS"
mkdir -p "$ROOTFS"
fsck.erofs --extract="$ROOTFS" --preserve --xattrs --overwrite "$SRC"
cp -a "${ROOTFS}/etc/machine-id" "${ROOT}/work/build/machine-id"

cache=${ROOT}/work/dnf-cache
mkdir -p "$cache" "${ROOTFS}/var/cache/libdnf5"
mount -t proc proc "${ROOTFS}/proc"
mount --rbind /sys "${ROOTFS}/sys"
mount --rbind /dev "${ROOTFS}/dev"
mount -t tmpfs tmpfs "${ROOTFS}/run"
mount -t tmpfs tmpfs "${ROOTFS}/tmp"
mount --bind "$cache" "${ROOTFS}/var/cache/libdnf5"
# The internet settings of this computer, only while building.
if [[ -L "${ROOTFS}/etc/resolv.conf" ]]; then
  mkdir -p "${ROOTFS}/run/systemd/resolve"
  cp -L /etc/resolv.conf "${ROOTFS}/run/systemd/resolve/stub-resolv.conf"
else
  touch "${ROOTFS}/etc/resolv.conf"
  mount --bind "$(realpath /etc/resolv.conf)" "${ROOTFS}/etc/resolv.conf"
fi

inside() { chroot "$ROOTFS" env -i PATH=/usr/bin:/usr/sbin HOME=/root LANG=C.UTF-8 "$@"; }
names() { awk -v sign="$1" '$1 == sign {print $2}' "${ROOT}/scripts/packages.txt"; }
mapfile -t add < <(names +)
mapfile -t remove < <(names -)

echo "updating packages"
# The kernel stays: the ISO starts with Fedora's own copy of it, and both must match.
inside dnf -y --quiet upgrade --exclude='kernel*'
echo "adding packages"
inside dnf -y --quiet install --setopt=install_weak_deps=False "${add[@]}"
inside dnf -y --quiet mark user "${add[@]}"
echo "removing packages"
inside dnf -y --quiet remove "${remove[@]}"

echo "installing the SuliX packages"
cp "${ROOT}"/work/rpms/*.rpm "${ROOTFS}/tmp/"
inside bash -c 'dnf -y --quiet install --nogpgcheck --allowerasing /tmp/sulix-*.rpm'

inside rpm -q "${add[@]}" sulix-release sulix-desktop
for name in "${remove[@]}" fedora-release-common fedora-release-identity-cosmic; do
  if inside rpm -q "$name" >/dev/null; then
    echo "${name} is still installed" >&2
    exit 1
  fi
done
inside dnf check --dependencies
inside rpm -qa --qf '%{NAME} %{VERSION}-%{RELEASE}\n' | sort > "${ROOT}/work/packages.txt"

if mountpoint -q "${ROOTFS}/etc/resolv.conf"; then
  umount "${ROOTFS}/etc/resolv.conf"
  rm "${ROOTFS}/etc/resolv.conf"
fi
umount -R "${ROOTFS}"/{var/cache/libdnf5,tmp,run,dev,sys,proc}
rm -f "${ROOTFS}"/var/log/dnf5.log*
cp -a "${ROOT}/work/build/machine-id" "${ROOTFS}/etc/machine-id"

echo "branding the live session and the installer"
rsync -rl --chown=0:0 --chmod=D755,F644 "${ROOT}/live/" "${ROOTFS}/"
sed -i "s/@VERSION@/${VERSION}/g" "${ROOTFS}/.buildstamp"
chmod 755 "${ROOTFS}/usr/libexec/sulix/brand-live-session"
for size in 48 128 256; do
  install -d "${ROOTFS}/usr/share/icons/hicolor/${size}x${size}/apps"
  convert "${ROOT}/assets/sulix-install.png" -resize "${size}x${size}" \
    "${ROOTFS}/usr/share/icons/hicolor/${size}x${size}/apps/sulix-install.png"
done
install -m 644 "${ROOT}/assets/sulix-install.png" \
  "${ROOTFS}/usr/share/cockpit/branding/sulix/logo.png"
python3 "${ROOT}/scripts/brand-installer.py" "$ROOTFS"

if [[ ! -L "${ROOTFS}/etc/hostname" ]]; then
  printf '%s\n' sulix > "${ROOTFS}/etc/hostname"
fi

livesys="${ROOTFS}/usr/libexec/livesys/livesys-main"
sed -i 's/hostnamectl set-hostname "localhost-live"/hostnamectl set-hostname "sulix-live"/' "$livesys"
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

# Same compression as Fedora's own live image.
COMPRESS=${COMPRESS:-lzma,level=6}
ctx="${ROOTFS}/etc/selinux/targeted/contexts/files/file_contexts"
[[ -f "$ctx" ]] || { echo "no SELinux labels at ${ctx}" >&2; exit 1; }
mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
echo "packing ${OUT}"
mkfs.erofs --preserve-mtime -b4096 -C1048576 -z"$COMPRESS" --file-contexts="$ctx" "$OUT" "$ROOTFS"
echo "rootfs image $(du -h "$OUT" | awk '{print $1}')"
