#!/bin/bash
# Build the two SuliX packages, which hold everything that makes SuliX SuliX.
# The ISO contains them, and the update channel hands out newer ones.
#
#   ./scripts/build-rpms.sh
#
# Needs:  rpmbuild, convert, rsync
# Writes: work/rpms/*.rpm
set -euo pipefail
umask 022

ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=$(cat "${ROOT}/VERSION")
OUT=${ROOT}/work/rpms
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
release=${tmp}/payload/release
desktop=${tmp}/payload/desktop
mkdir -p "$release" "$desktop"
# Fixed modes, so private files here don't become unreadable in SuliX.
copy() { rsync -rl --chmod=D755,F644 "$@"; }

copy "${ROOT}/packaging/release/" "$release/"
mkdir -p "${release}/etc/issue.d"
sed -i "s/@VERSION@/${VERSION}/g" "${release}"/usr/lib/{os-release,sulix-release,motd.d/sulix}
# Without the public key there is no update channel to point at.
key=${ROOT}/packaging/RPM-GPG-KEY-sulix
if [[ -f "$key" ]]; then
  install -Dm644 "$key" "${release}/etc/pki/rpm-gpg/RPM-GPG-KEY-sulix"
  install -Dm644 "${ROOT}/packaging/sulix.repo" "${release}/etc/yum.repos.d/sulix.repo"
fi

copy "${ROOT}/overlay/" "$desktop/"
mkdir -p "${desktop}/usr/share/sulix/defaults"
copy "${ROOT}/packaging/defaults/" "${desktop}/usr/share/sulix/defaults/"
copy "${ROOT}/packaging/theme" "${desktop}/usr/share/sulix/"
install -Dm644 "${ROOT}/assets/logo.png" "${desktop}/usr/share/pixmaps/sulix-logo.png"
for size in 48 128 256; do
  icons=${desktop}/usr/share/icons/hicolor/${size}x${size}/apps
  mkdir -p "$icons"
  convert "${ROOT}/assets/logo.png" -resize "${size}x${size}" "${icons}/sulix-logo.png"
  # The welcome window has the same icon as the installer. It ships in this
  # package under its own name, so it stays after the installer is gone.
  convert "${ROOT}/assets/sulix-install.png" -resize "${size}x${size}" "${icons}/sulix-welcome.png"
done
# Small copies of the wallpapers, so the welcome window opens quickly.
mkdir -p "${desktop}/usr/share/sulix/welcome"
for file in "${desktop}"/usr/share/backgrounds/sulix/*.png; do
  convert "$file" -resize 320x180^ -gravity center -extent 320x180 -quality 88 \
    "${desktop}/usr/share/sulix/welcome/$(basename "$file" .png).jpg"
done
bash "${ROOT}/scripts/make-boot-theme.sh" "$desktop"

# list DIR: every file with its mode and owner, and the folders only SuliX uses.
list() {
  (cd "$1" && find . \( -type f -o -type l \) -printf '/%P\n') | sort | while read -r path; do
    case $path in
      /usr/bin/* | /usr/libexec/*) echo "%attr(0755,root,root) \"${path}\"" ;;
      /etc/yum.repos.d/* | /etc/dnf/* | /etc/xdg/*) echo "%config(noreplace) \"${path}\"" ;;
      *) echo "\"${path}\"" ;;
    esac
  done
  (cd "$1" && find . -mindepth 1 -type d -printf '/%P\n') | sort \
    | grep -E 'sulix|Universe|/important|/etc/issue\.d$|/etc/skel/' \
    | sed 's/.*/%dir "&"/'
}
list "$release" > "${tmp}/payload/release.files"
list "$desktop" > "${tmp}/payload/desktop.files"

mkdir -p "$OUT"
rm -f "$OUT"/*.rpm
rpmbuild -bb --quiet \
  --define "_topdir ${tmp}/rpmbuild" --define "_rpmdir ${OUT}" --define "_rpmfilename %%{name}-%%{version}-%%{release}.%%{arch}.rpm" \
  --define "payload ${tmp}/payload" --define "sulix_version ${VERSION}" \
  --define "_binary_payload w9.gzdio" --define "_binary_filedigest_algorithm 8" \
  "${ROOT}/packaging/sulix.spec"
ls -lh "$OUT"
