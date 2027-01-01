#!/bin/bash
# Check the scripts in overlay/ and scripts/ before building an ISO.
# Handles both shell and Python scripts, and ignores non-script data files.
#
#   ./scripts/lint-overlay.sh
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
errors=0 checked=0

check() {
  local file=$1 shebang mode
  shebang=$(head -n1 "$file")
  [[ "$shebang" == \#!* ]] || return 0  # data file, e.g. scripts/packages.txt
  checked=$((checked + 1))

  if grep -q $'\r' "$file"; then
    printf 'CRLF line endings: %s\n' "$file" >&2
    errors=$((errors + 1))
  fi

  if [[ "$shebang" == *python* ]]; then
    python3 -c 'import ast,sys; ast.parse(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1])' "$file" ||
      { printf 'Python syntax error: %s\n' "$file" >&2; errors=$((errors + 1)); }
  elif [[ "$shebang" == *bash* || "$shebang" == *sh* ]]; then
    if ! bash -n "$file" 2>/dev/null; then
      printf 'shell syntax error: %s\n' "$file" >&2
      bash -n "$file" || true
      errors=$((errors + 1))
    fi
  fi

  mode=$(stat -c '%a' "$file")
  if [[ "$file" == */usr/bin/* || "$file" == */usr/libexec/* ]]; then
    if [[ "${mode: -1}" -lt 5 ]]; then
      # build-rpms.sh sets /usr/bin/* and /usr/libexec/* to 0755 in the package.
      printf 'note: not executable in tree (%s): %s\n' "$mode" "$file"
    fi
  fi
}

while IFS= read -r -d '' file; do check "$file"; done < <(
  find "${ROOT}/overlay/usr/bin" "${ROOT}/overlay/usr/libexec" \
       "${ROOT}/scripts" -maxdepth 1 -type f -print0 2>/dev/null || true
)

printf 'Checked %d script(s), %d error(s).\n' "$checked" "$errors"
(( errors == 0 ))
