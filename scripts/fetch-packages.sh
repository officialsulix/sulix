#!/bin/bash
# Download the extra Fedora packages listed in packages.txt and verify them.
#
#   ./scripts/fetch-packages.sh
#
# Needs:  curl, sha256sum
# Writes: work/packages/*.rpm
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
URL=${PACKAGES_URL:-https://download.fedoraproject.org/pub/fedora/linux/releases/45/Everything/x86_64/os/Packages}
DEST=${ROOT}/work/packages
mkdir -p "$DEST"

grep -v '^#' "${ROOT}/scripts/packages.txt" | while read -r want path; do
  file=${DEST}/$(basename "$path")
  if [[ ! -f "$file" ]]; then
    echo "downloading ${path}"
    curl -fsSL --retry 3 -o "${file}.part" "${URL}/${path}"
    mv -f "${file}.part" "$file"
  fi
  if ! echo "${want}  ${file}" | sha256sum --check --status; then
    rm -f "$file"
    echo "checksum mismatch for ${path}; deleted the download, run this again" >&2
    exit 1
  fi
done
