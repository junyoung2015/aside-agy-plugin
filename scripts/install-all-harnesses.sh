#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SRC_SKILL="${PLUGIN_ROOT}/skills/aside"
DEST_SKILL="${HOME}/.agents/skills/aside"

if [[ ! -f "${SRC_SKILL}/SKILL.md" ]]; then
  echo "Error: skill source not found at ${SRC_SKILL}" >&2
  exit 1
fi

mkdir -p "${HOME}/.agents/skills"
if [[ -L "${DEST_SKILL}" ]]; then
  rm -f "${DEST_SKILL}"
elif [[ -d "${DEST_SKILL}" ]]; then
  rm -rf "${DEST_SKILL}"
fi

cp -R "${SRC_SKILL}" "${DEST_SKILL}"
rm -rf "${DEST_SKILL}/references/builtin"
chmod +x "${DEST_SKILL}/scripts/doctor.sh"

exec "${DEST_SKILL}/scripts/doctor.sh" --install
