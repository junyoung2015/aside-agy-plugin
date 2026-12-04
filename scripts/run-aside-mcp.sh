#!/usr/bin/env bash
set -euo pipefail

ASIDE_BIN=""
for candidate in "$(command -v aside 2>/dev/null || true)" "${HOME}/.local/bin/aside" "/opt/homebrew/bin/aside" "/usr/local/bin/aside"; do
  if [[ -n "${candidate}" && -x "${candidate}" ]]; then
    ASIDE_BIN="${candidate}"
    break
  fi
done

if [[ -z "${ASIDE_BIN}" ]]; then
  echo "Error: 'aside' CLI binary not found. Install from https://releases.aside.com/install.sh and run 'aside login'." >&2
  exit 1
fi

exec "${ASIDE_BIN}" mcp "$@"
