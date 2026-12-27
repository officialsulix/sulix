#!/bin/bash
# Download the Fedora COSMIC live ISO that SuliX is built on and verify it.
#
#   ./scripts/fetch-base.sh
#
# Needs:  curl, sha256sum
# Reads:  work/Fedora-Spins-45-1.4-x86_64-CHECKSUM
# Writes: work/base/Fedora-COSMIC-Live-45-1.4.x86_64.iso
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
NAME=Fedora-COSMIC-Live-45-1.4.x86_64.iso
URL=${BASE_URL:-https://download.fedoraproject.org/pub/fedora/linux/releases/45/Spins/x86_64/iso}/${NAME}
SUMS=${ROOT}/work/Fedora-Spins-45-1.4-x86_64-CHECKSUM
DEST=${ROOT}/work/base/${NAME}

want=$(awk -v f="(${NAME})" '$1 == "SHA256" && $2 == f {print $4}' "$SUMS")
[[ "$want" =~ ^[0-9a-f]{64}$ ]] || { echo "no SHA256 for ${NAME} in ${SUMS}" >&2; exit 1; }

matches() { [[ "$(sha256sum "$1" | cut -d' ' -f1)" == "$want" ]]; }

if [[ -f "$DEST" ]] && matches "$DEST"; then
  echo "already have ${DEST}"
  exit 0
fi

mkdir -p "$(dirname "$DEST")"
echo "downloading ${URL}"
curl -fL --retry 3 -C - -o "${DEST}.part" "$URL"
if ! matches "${DEST}.part"; then
  rm -f "${DEST}.part"
  echo "checksum mismatch for ${NAME}; deleted the download, run this again" >&2
  exit 1
fi
mv -f "${DEST}.part" "$DEST"
echo "verified ${DEST}"
