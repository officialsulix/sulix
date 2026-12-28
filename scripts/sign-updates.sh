#!/bin/bash
# Sign the packages in work/rpms and lay out the update channel in work/site.
# GitHub runs this (.github/workflows/updates.yml) with the key from its secrets.
#
# Needs:  rpmsign, createrepo_c, gpg, SULIX_SIGNING_KEY (the private key in base64)
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SITE=${ROOT}/work/site
PUBLIC=${ROOT}/packaging/RPM-GPG-KEY-sulix
[[ -n "${SULIX_SIGNING_KEY:-}" ]] || { echo "the secret SULIX_SIGNING_KEY is empty" >&2; exit 1; }

GNUPGHOME=$(mktemp -d)
export GNUPGHOME
trap 'gpgconf --kill all; rm -rf "$GNUPGHOME"' EXIT
base64 -d <<< "$SULIX_SIGNING_KEY" | gpg --batch --quiet --import
id=$(gpg --batch --list-secret-keys --with-colons | awk -F: '$1 == "fpr" {print $10; exit}')

# Computers only trust the key that came with their ISO.
known=$(gpg --batch --show-keys --with-colons "$PUBLIC" | awk -F: '$1 == "fpr" {print $10; exit}')
[[ "$id" == "$known" ]] || { echo "the secret does not belong to ${PUBLIC#"$ROOT"/}" >&2; exit 1; }

rm -rf "$SITE"
mkdir -p "${SITE}/updates"
cp "${ROOT}"/work/rpms/*.rpm "${SITE}/updates/"
rpmsign --define "_gpg_name ${id}" --define "__gpg $(command -v gpg)" --addsign "${SITE}"/updates/*.rpm
createrepo_c --quiet "${SITE}/updates"
gpg --batch --local-user "$id" --detach-sign --armor "${SITE}/updates/repodata/repomd.xml"
cp "$PUBLIC" "${SITE}/updates/"
cat > "${SITE}/index.html" <<'HTML'
<!doctype html><meta charset="utf-8"><title>SuliX updates</title>
<meta http-equiv="refresh" content="0; url=https://sulix.base44.app/">
<p>This is where SuliX computers get their updates. <a href="https://sulix.base44.app/">Go to the SuliX website</a>.</p>
HTML
