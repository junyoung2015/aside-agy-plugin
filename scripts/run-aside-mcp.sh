#!/usr/bin/env bash
set -euo pipefail

IS_WIN=0
case "$(uname -s 2>/dev/null || true)" in
  MINGW*|MSYS*|CYGWIN*) IS_WIN=1 ;;
esac

to_posix_path() {
  local raw="$1"
  if [[ -z "${raw}" ]]; then
    return 0
  fi
  if [[ "${IS_WIN}" -eq 1 ]] && command -v cygpath >/dev/null 2>&1; then
    cygpath -u "${raw}"
  else
    printf '%s\n' "${raw}"
  fi
}

trim_ws() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "${s}"
}

TRIMMED_ASIDE_BIN="$(trim_ws "${ASIDE_BIN:-}")"
ASIDE_BIN_FOUND=""
if [[ -n "${TRIMMED_ASIDE_BIN}" ]]; then
  EXPLICIT_ASIDE_BIN="$(to_posix_path "${TRIMMED_ASIDE_BIN}")"
  if [[ -f "${EXPLICIT_ASIDE_BIN}" && -x "${EXPLICIT_ASIDE_BIN}" ]]; then
    ASIDE_BIN_FOUND="${EXPLICIT_ASIDE_BIN}"
  else
    echo "Error: ASIDE_BIN='${TRIMMED_ASIDE_BIN}' is not an executable file." >&2
    exit 1
  fi
else
  CANDIDATES=()

  if [[ "${IS_WIN}" -eq 1 ]]; then
    WIN_PATH_EXE="$(command -v aside.exe 2>/dev/null || true)"
    if [[ -n "${WIN_PATH_EXE}" ]]; then
      CANDIDATES+=("${WIN_PATH_EXE}")
    fi
  fi

  PATH_BIN="$(command -v aside 2>/dev/null || true)"
  if [[ -n "${PATH_BIN}" ]]; then
    CANDIDATES+=("${PATH_BIN}")
  fi

  if [[ "${IS_WIN}" -eq 1 ]]; then
    if [[ -n "${ASIDE_CLI_INSTALL_DIR:-}" ]]; then
      CANDIDATES+=("$(to_posix_path "${ASIDE_CLI_INSTALL_DIR}")/current/aside.exe")
    fi
    if [[ -n "${LOCALAPPDATA:-}" ]]; then
      CANDIDATES+=("$(to_posix_path "${LOCALAPPDATA}")/Aside/CLI/current/aside.exe")
    fi
    CANDIDATES+=("${HOME}/.local/bin/aside.exe")
  fi

  CANDIDATES+=(
    "${HOME}/.local/bin/aside"
    "/opt/homebrew/bin/aside"
    "/usr/local/bin/aside"
  )

  for candidate in "${CANDIDATES[@]}"; do
    if [[ -n "${candidate}" && -f "${candidate}" && -x "${candidate}" ]]; then
      ASIDE_BIN_FOUND="${candidate}"
      break
    fi
  done
fi

if [[ -z "${ASIDE_BIN_FOUND}" ]]; then
  if [[ "${IS_WIN}" -eq 1 ]]; then
    echo "Error: 'aside' CLI binary not found. Download https://releases.aside.com/install.ps1 to a file and run it (do not use 'irm | iex'), and run 'aside login'." >&2
  else
    echo "Error: 'aside' CLI binary not found. Install from https://releases.aside.com/install.sh and run 'aside login'." >&2
  fi
  exit 1
fi

exec "${ASIDE_BIN_FOUND}" mcp "$@"
