#!/usr/bin/env bash
set -euo pipefail

IS_WIN=0
case "$(uname -s 2>/dev/null || true)" in
  MINGW*|MSYS*|CYGWIN*) IS_WIN=1 ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SRC_SKILL="${PLUGIN_ROOT}/skills/aside"
DEST_SKILL="${HOME}/.agents/skills/aside"

remove_path_safe() {
  local target="$1"
  if [[ -L "${target}" ]]; then
    if [[ "${IS_WIN}" -eq 1 ]]; then
      local win_target
      win_target="$(cygpath -w "${target}")"
      MSYS_NO_PATHCONV=1 cmd.exe /c rmdir "${win_target}" >/dev/null 2>&1 || rm -f "${target}"
    else
      rm -f "${target}"
    fi
    return
  fi
  rm -rf "${target}"
}

if [[ ! -f "${SRC_SKILL}/SKILL.md" ]]; then
  echo "Error: skill source not found at ${SRC_SKILL}" >&2
  exit 1
fi

mkdir -p "${HOME}/.agents/skills"
if [[ -L "${DEST_SKILL}" ]]; then
  remove_path_safe "${DEST_SKILL}"
fi
mkdir -p "${DEST_SKILL}"
remove_path_safe "${DEST_SKILL}/SKILL.md"
remove_path_safe "${DEST_SKILL}/references"
remove_path_safe "${DEST_SKILL}/scripts"
cp "${SRC_SKILL}/SKILL.md" "${DEST_SKILL}/SKILL.md"
mkdir -p "${DEST_SKILL}/references"
for ref_entry in "${SRC_SKILL}/references"/* "${SRC_SKILL}/references"/.[!.]* "${SRC_SKILL}/references"/..?*; do
  [[ -e "${ref_entry}" || -L "${ref_entry}" ]] || continue
  ref_name="$(basename "${ref_entry}")"
  if [[ "$(printf '%s' "${ref_name}" | tr '[:upper:]' '[:lower:]')" == "builtin" ]]; then
    continue
  fi
  cp -R "${ref_entry}" "${DEST_SKILL}/references/"
done
cp -R "${SRC_SKILL}/scripts" "${DEST_SKILL}/scripts"
remove_path_safe "${DEST_SKILL}/references/builtin"
chmod +x "${DEST_SKILL}/scripts/doctor.sh" 2>/dev/null || true

if [[ "${IS_WIN}" -eq 1 ]] && command -v powershell.exe >/dev/null 2>&1; then
  exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "${DEST_SKILL}/scripts/doctor.ps1")" --install
fi

exec "${DEST_SKILL}/scripts/doctor.sh" --install
