#!/usr/bin/env bash
set -euo pipefail

IS_WIN=0
case "$(uname -s 2>/dev/null || true)" in
  MINGW*|MSYS*|CYGWIN*) IS_WIN=1 ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ORIG_ARGS=()
INSTALL_MISSING=0
FORCE_BASH=0

usage() {
  cat <<'EOF'
Usage: doctor.sh [--install] [--force-bash] [--help]

Verify Aside CLI, Aside login state, unified ~/.agents/skills/aside hub,
zero-copy references/builtin link (symlink on macOS/Linux, NTFS junction on Windows),
Antigravity/Claude/Codex skill links and MCP registrations, and live aside mcp
tool discovery.

Options:
  --install     Install/repair missing Aside CLI, skill links, stub archives,
                and MCP registrations across Antigravity, Claude Code, and Codex.
  --force-bash  On Windows Git Bash/MSYS2, run the hardened bash implementation
                instead of delegating to doctor.ps1.
  -h, --help    Show this help message and exit.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --install)
      INSTALL_MISSING=1
      ORIG_ARGS+=("$1")
      shift
      ;;
    --force-bash)
      FORCE_BASH=1
      shift
      ;;
    -h|--help)
      if [[ "${IS_WIN}" -eq 1 && "${FORCE_BASH}" -eq 0 && -f "${SCRIPT_DIR}/doctor.ps1" ]] && command -v powershell.exe >/dev/null 2>&1; then
        exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "${SCRIPT_DIR}/doctor.ps1")" "$1"
      fi
      usage
      exit 0
      ;;
    *)
      if [[ "${IS_WIN}" -eq 1 && "${FORCE_BASH}" -eq 0 && -f "${SCRIPT_DIR}/doctor.ps1" ]] && command -v powershell.exe >/dev/null 2>&1; then
        ORIG_ARGS+=("$1")
        shift
        continue
      fi
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ "${IS_WIN}" -eq 1 && "${FORCE_BASH}" -eq 0 && -f "${SCRIPT_DIR}/doctor.ps1" ]] && command -v powershell.exe >/dev/null 2>&1; then
  exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "${SCRIPT_DIR}/doctor.ps1")" "${ORIG_ARGS[@]+${ORIG_ARGS[@]}}"
fi

FAILURES=0
PY_HINT=""
if [[ "${IS_WIN}" -eq 1 ]]; then
  PY_HINT=" (use doctor.ps1 on Windows)"
fi
ok()   { printf '[OK]   %s\n' "$1"; }
fail() { printf '[FAIL] %s\n' "$1" >&2; FAILURES=$((FAILURES + 1)); }

strip_cr() {
  printf '%s' "${1%$'\r'}"
}

to_posix_path() {
  local p="$1"
  if [[ -z "${p}" ]]; then
    printf ''
    return
  fi
  if [[ "${IS_WIN}" -eq 1 ]] && command -v cygpath >/dev/null 2>&1; then
    cygpath -u "${p}"
  else
    printf '%s' "${p}"
  fi
}

to_win_path() {
  local p="$1"
  if [[ -z "${p}" ]]; then
    printf ''
    return
  fi
  if [[ "${IS_WIN}" -eq 1 ]] && command -v cygpath >/dev/null 2>&1; then
    cygpath -w "${p}"
  else
    printf '%s' "${p}"
  fi
}

is_cmd_wrapper() {
  local lower
  lower="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
  [[ "${lower}" == *.cmd || "${lower}" == *.bat ]]
}

is_runnable() {
  local candidate="$1"
  if [[ -z "${candidate}" ]]; then
    return 1
  fi
  if [[ -x "${candidate}" && ! -d "${candidate}" ]]; then
    return 0
  fi
  if [[ "${IS_WIN}" -eq 1 && -f "${candidate}" ]] && is_cmd_wrapper "${candidate}"; then
    return 0
  fi
  return 1
}

run_bin() {
  local bin="$1"
  shift
  if [[ "${IS_WIN}" -eq 1 ]] && is_cmd_wrapper "${bin}"; then
    local win_bin
    win_bin="$(to_win_path "${bin}")"
    MSYS_NO_PATHCONV=1 cmd.exe /d /s /c call "${win_bin}" "$@"
  else
    "${bin}" "$@"
  fi
}

remove_path_safe() {
  local target="$1"
  if [[ -L "${target}" ]]; then
    if [[ "${IS_WIN}" -eq 1 ]]; then
      local win_target
      win_target="$(to_win_path "${target}")"
      MSYS_NO_PATHCONV=1 cmd.exe /c rmdir "${win_target}" >/dev/null 2>&1 || rm -f "${target}"
    else
      rm -f "${target}"
    fi
    return
  fi
  rm -rf "${target}"
}

link_dir() {
  local target="$1"
  local link="$2"
  if [[ "${IS_WIN}" -eq 1 ]]; then
    local abs_target win_target win_link
    abs_target="$(cd "${target}" && pwd -P)"
    win_target="$(to_win_path "${abs_target}")"
    win_link="$(to_win_path "${link}")"
    mkdir -p "$(dirname "${link}")"
    if [[ -e "${link}" || -L "${link}" ]]; then
      remove_path_safe "${link}"
    fi
    MSYS_NO_PATHCONV=1 cmd.exe /c mklink /J "${win_link}" "${win_target}" >/dev/null
  else
    mkdir -p "$(dirname "${link}")"
    if [[ ! -L "${link}" ]]; then
      rm -rf "${link}"
    fi
    ln -sfn "${target}" "${link}"
  fi
}

PYTHON_CMD=()
find_python() {
  PYTHON_CMD=()
  local cand
  for cand in "$(command -v python3 2>/dev/null || true)" "$(command -v python 2>/dev/null || true)"; do
    if [[ -z "${cand}" || "${cand}" == *WindowsApps* ]]; then
      continue
    fi
    if "${cand}" -c "import sys; sys.exit(0 if sys.version_info >= (3, 7) else 1)" >/dev/null 2>&1; then
      PYTHON_CMD=("${cand}")
      return 0
    fi
  done
  if [[ "${IS_WIN}" -eq 1 ]]; then
    if command -v py >/dev/null 2>&1; then
      if py -3 -c "import sys; sys.exit(0 if sys.version_info >= (3, 7) else 1)" >/dev/null 2>&1; then
        PYTHON_CMD=("py" "-3")
        return 0
      fi
    fi
    for cand in "${HOME}/.local/bin"/python3*.exe; do
      if [[ -f "${cand}" ]] && "${cand}" -c "import sys; sys.exit(0 if sys.version_info >= (3, 7) else 1)" >/dev/null 2>&1; then
        PYTHON_CMD=("${cand}")
        return 0
      fi
    done
  fi
  return 1
}

run_python() {
  if [[ "${#PYTHON_CMD[@]}" -eq 0 ]]; then
    find_python || return 1
  fi
  "${PYTHON_CMD[@]}" "$@"
}

find_aside_bin() {
  local candidates=()
  if [[ "${IS_WIN}" -eq 1 ]]; then
    candidates+=("$(command -v aside.exe 2>/dev/null || true)")
    candidates+=("$(command -v aside 2>/dev/null || true)")
    candidates+=("$(command -v aside.cmd 2>/dev/null || true)")
    if [[ -n "${ASIDE_CLI_INSTALL_DIR:-}" ]]; then
      candidates+=("$(to_posix_path "${ASIDE_CLI_INSTALL_DIR}")/current/aside.exe")
    fi
    if [[ -n "${LOCALAPPDATA:-}" ]]; then
      candidates+=("$(to_posix_path "${LOCALAPPDATA}")/Aside/CLI/current/aside.exe")
    fi
    candidates+=("${HOME}/.local/bin/aside.exe")
  else
    candidates+=("$(command -v aside 2>/dev/null || true)")
  fi
  candidates+=("${HOME}/.local/bin/aside" "/opt/homebrew/bin/aside" "/usr/local/bin/aside")
  local candidate
  for candidate in "${candidates[@]}"; do
    if is_runnable "${candidate}"; then
      printf '%s' "${candidate}"
      return 0
    fi
  done
  return 1
}

find_agy_bin() {
  local candidates=()
  if [[ "${IS_WIN}" -eq 1 ]]; then
    candidates+=("$(command -v agy.exe 2>/dev/null || true)")
    candidates+=("$(command -v agy 2>/dev/null || true)")
    candidates+=("$(command -v agy.cmd 2>/dev/null || true)")
    if [[ -n "${LOCALAPPDATA:-}" ]]; then
      candidates+=("$(to_posix_path "${LOCALAPPDATA}")/agy/bin/agy.exe")
    fi
  else
    candidates+=("$(command -v agy 2>/dev/null || true)")
  fi
  local candidate
  for candidate in "${candidates[@]}"; do
    if is_runnable "${candidate}"; then
      printf '%s' "${candidate}"
      return 0
    fi
  done
  return 1
}

find_claude_bin() {
  local candidates=()
  if [[ "${IS_WIN}" -eq 1 ]]; then
    candidates+=("$(command -v claude.exe 2>/dev/null || true)")
    candidates+=("$(command -v claude 2>/dev/null || true)")
    candidates+=("$(command -v claude.cmd 2>/dev/null || true)")
    candidates+=("${HOME}/.local/bin/claude.exe")
    if [[ -n "${APPDATA:-}" ]]; then
      candidates+=("$(to_posix_path "${APPDATA}")/npm/claude.cmd")
    fi
  else
    candidates+=("$(command -v claude 2>/dev/null || true)")
  fi
  candidates+=("${HOME}/.local/bin/claude")
  local candidate
  for candidate in "${candidates[@]}"; do
    if is_runnable "${candidate}"; then
      printf '%s' "${candidate}"
      return 0
    fi
  done
  return 1
}

find_codex_bin() {
  local candidates=()
  if [[ "${IS_WIN}" -eq 1 ]]; then
    candidates+=("$(command -v codex.exe 2>/dev/null || true)")
    candidates+=("$(command -v codex 2>/dev/null || true)")
    candidates+=("$(command -v codex.cmd 2>/dev/null || true)")
    if [[ -n "${LOCALAPPDATA:-}" ]]; then
      candidates+=("$(to_posix_path "${LOCALAPPDATA}")/Programs/OpenAI/Codex/bin/codex.exe")
    fi
    if [[ -n "${APPDATA:-}" ]]; then
      candidates+=("$(to_posix_path "${APPDATA}")/npm/codex.cmd")
    fi
  else
    candidates+=("$(command -v codex 2>/dev/null || true)")
  fi
  candidates+=("/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex")
  local candidate
  for candidate in "${candidates[@]}"; do
    if is_runnable "${candidate}"; then
      printf '%s' "${candidate}"
      return 0
    fi
  done
  return 1
}

install_aside_cli() {
  if [[ "${IS_WIN}" -eq 1 ]]; then
    echo "Installing Aside CLI for Windows..."
    local tmp_base tmp_ps1 rc=0
    tmp_base="$(mktemp)"
    tmp_ps1="${tmp_base}.ps1"
    rm -f "${tmp_base}"
    if curl -fsSL https://releases.aside.com/install.ps1 -o "${tmp_ps1}"; then
      powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(to_win_path "${tmp_ps1}")" || rc=$?
    else
      rc=$?
    fi
    rm -f "${tmp_ps1}"
    return "${rc}"
  fi
  echo "Installing Aside CLI..."
  curl -fsSL https://releases.aside.com/install.sh | bash
}

CANON_DIR="${HOME}/.agents/skills/aside"
BACKUP_DIR="${HOME}/.aside/cli/aside-browser-stub.bak"
if [[ "${IS_WIN}" -eq 1 && -n "${LOCALAPPDATA:-}" ]]; then
  DEFAULT_ASIDE_BIN="$(to_posix_path "${LOCALAPPDATA}")/Aside/CLI/current/aside.exe"
else
  DEFAULT_ASIDE_BIN="${HOME}/.local/bin/aside"
fi

# 1. Aside binary
ASIDE_BIN="$(find_aside_bin || true)"

if [[ -z "${ASIDE_BIN}" && "${INSTALL_MISSING}" -eq 1 ]]; then
  install_aside_cli || fail "Aside CLI installation failed"
  ASIDE_BIN="$(find_aside_bin || true)"
fi

if [[ -n "${ASIDE_BIN}" ]] && is_runnable "${ASIDE_BIN}"; then
  ASIDE_VER="$(strip_cr "$(run_bin "${ASIDE_BIN}" --version 2>/dev/null | head -n 1 || true)")"
  ok "aside binary: ${ASIDE_BIN} (${ASIDE_VER:-unknown})"
else
  if [[ "${IS_WIN}" -eq 1 ]]; then
    fail "aside binary not found (run with --install, or download and execute https://releases.aside.com/install.ps1 as a file)"
  else
    fail "aside binary not found (run with --install or install from https://releases.aside.com/install.sh)"
  fi
fi

# 2. Aside account login + dynamic builtin path discovery
BUILTIN_SRC=""
if [[ -n "${ASIDE_BIN}" ]] && is_runnable "${ASIDE_BIN}"; then
  ACCOUNT_OUT="$(run_bin "${ASIDE_BIN}" account list 2>&1 || true)"
  if printf '%s\n' "${ACCOUNT_OUT}" | grep -q 'signed in'; then
    ok "aside account: signed in"
  else
    fail "aside account not signed in (run: ${ASIDE_BIN} login)"
  fi

  MEM_PATH="$(strip_cr "$(run_bin "${ASIDE_BIN}" memory path 2>/dev/null | head -n 1 || true)")"
  if [[ -n "${MEM_PATH}" ]]; then
    MEM_POSIX="$(to_posix_path "${MEM_PATH}")"
    CAND_BUILTIN="$(dirname "${MEM_POSIX}")/skills/builtin"
    if [[ -d "${CAND_BUILTIN}" ]]; then
      BUILTIN_SRC="${CAND_BUILTIN}"
    fi
  fi
fi

if [[ -z "${BUILTIN_SRC}" && -d "${HOME}/.aside/u/0/skills/builtin" ]]; then
  BUILTIN_SRC="${HOME}/.aside/u/0/skills/builtin"
fi

# 3. Canonical skill + builtin link (symlink on Unix, NTFS junction on Windows)
if [[ -f "${CANON_DIR}/SKILL.md" ]] && grep -Eq '^name:[[:space:]]*aside[[:space:]]*$' "${CANON_DIR}/SKILL.md"; then
  ok "canonical skill: ${CANON_DIR}/SKILL.md"
else
  fail "canonical skill missing or invalid frontmatter at ${CANON_DIR}/SKILL.md"
fi

if [[ -f "${CANON_DIR}/references/builtin-catalog.md" ]]; then
  ok "builtin catalog: ${CANON_DIR}/references/builtin-catalog.md"
else
  fail "builtin catalog missing at ${CANON_DIR}/references/builtin-catalog.md"
fi

if [[ "${INSTALL_MISSING}" -eq 1 && -n "${BUILTIN_SRC}" && -d "${BUILTIN_SRC}" ]]; then
  mkdir -p "${CANON_DIR}/references"
  link_dir "${BUILTIN_SRC}" "${CANON_DIR}/references/builtin"
fi

if [[ -L "${CANON_DIR}/references/builtin" && -f "${CANON_DIR}/references/builtin/chrome/SKILL.md" && -f "${CANON_DIR}/references/builtin/site-specific/amazon/SKILL.md" ]]; then
  ok "builtin link: ${CANON_DIR}/references/builtin -> $(readlink "${CANON_DIR}/references/builtin" 2>/dev/null || echo "${BUILTIN_SRC}")"
else
  fail "builtin link broken, missing, or copied (${CANON_DIR}/references/builtin)"
fi

# 4. Repair & verify harness skill links + stub archiving
if [[ "${INSTALL_MISSING}" -eq 1 ]]; then
  mkdir -p "${BACKUP_DIR}" "${HOME}/.gemini/config/skills" "${HOME}/.claude/skills" "${HOME}/.codex/skills"
  for stub_pair in \
    "${HOME}/.agents/skills/aside-browser|agents-aside-browser" \
    "${HOME}/.claude/skills/aside-browser|claude-aside-browser" \
    "${HOME}/.gemini/config/skills/aside-browser|gemini-aside-browser" \
    "${HOME}/.codex/skills/aside-browser|codex-aside-browser"; do
    stub_src="${stub_pair%|*}"
    stub_dst="${BACKUP_DIR}/${stub_pair#*|}"
    if [[ -e "${stub_src}" || -L "${stub_src}" ]]; then
      remove_path_safe "${stub_dst}"
      mv "${stub_src}" "${stub_dst}"
    fi
  done
  link_dir "${CANON_DIR}" "${HOME}/.gemini/config/skills/aside"
  if [[ "${IS_WIN}" -eq 1 ]]; then
    # NTFS junctions resolve relative targets against CWD, so always pass an absolute path.
    link_dir "${CANON_DIR}" "${HOME}/.claude/skills/aside"
  else
    link_dir "../../.agents/skills/aside" "${HOME}/.claude/skills/aside"
  fi
  link_dir "${CANON_DIR}" "${HOME}/.codex/skills/aside"

  SKILLS_MANIFEST="${HOME}/.gemini/config/skills.json"
  if find_python; then
    if ! SKILLS_UPD_ERR="$(run_python - "$(to_win_path "${SKILLS_MANIFEST}")" 2>&1 <<'PY'
import json, os, sys
p = sys.argv[1]
os.makedirs(os.path.dirname(p) or ".", exist_ok=True)
try:
    data = {}
    if os.path.exists(p):
        with open(p, "r", encoding="utf-8-sig") as f:
            raw = f.read()
        data = json.loads(raw) if raw.strip() else {}
    if not isinstance(data, dict):
        raise ValueError("root JSON value must be an object")
    raw_exc = data.get("exclude")
    if raw_exc is None:
        raw_items = []
    elif isinstance(raw_exc, list):
        raw_items = raw_exc
    else:
        raw_items = [raw_exc]
    exc = []
    for item in raw_items:
        if item is None:
            continue
        s = str(item)
        if s.strip() and s not in exc:
            exc.append(s)
    if "aside-browser" not in exc:
        exc.append("aside-browser")
    data["exclude"] = exc
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
except Exception as e:
    print(str(e), file=sys.stderr)
    sys.exit(1)
PY
    )"; then
      fail "failed updating skills.json: ${SKILLS_UPD_ERR}"
    fi
  else
    fail "no usable Python runtime found to update ${SKILLS_MANIFEST}${PY_HINT}"
  fi
fi

if find_python; then
  SYMLINK_CHECK="$(run_python - "$(to_win_path "${CANON_DIR}")" "$(to_win_path "${HOME}")" <<'PY'
import os, sys
canon_dir, home_dir = sys.argv[1], sys.argv[2]
canon = os.path.normcase(os.path.realpath(os.path.join(canon_dir, "SKILL.md")))
targets = {
    "antigravity": os.path.join(home_dir, ".gemini", "config", "skills", "aside", "SKILL.md"),
    "claude": os.path.join(home_dir, ".claude", "skills", "aside", "SKILL.md"),
    "codex": os.path.join(home_dir, ".codex", "skills", "aside", "SKILL.md"),
}
bad = []
for name, path in targets.items():
    resolved = os.path.normcase(os.path.realpath(path))
    if not os.path.exists(path) or resolved != canon:
        bad.append(f"{name}={resolved}")
if bad:
    print("FAIL " + ", ".join(bad))
else:
    print("OK antigravity,claude,codex -> " + canon)
PY
)"
  LINKS_ARE_SYMLINKS=1
  for ldir in "${HOME}/.gemini/config/skills/aside" "${HOME}/.claude/skills/aside" "${HOME}/.codex/skills/aside"; do
    if [[ ! -L "${ldir}" ]]; then
      LINKS_ARE_SYMLINKS=0
    fi
  done
  if [[ "${SYMLINK_CHECK}" == OK* && "${LINKS_ARE_SYMLINKS}" -eq 1 ]]; then
    ok "harness skill links: ${SYMLINK_CHECK#OK }"
  else
    fail "harness skill links mismatch or non-reparse copy: ${SYMLINK_CHECK} (links_are_symlinks=${LINKS_ARE_SYMLINKS})"
  fi
else
  fail "no usable Python runtime found to verify harness skill links${PY_HINT}"
fi

# 5. Shadowing aside-browser stub checks
STUBS_FOUND=0
for stub in \
  "${HOME}/.agents/skills/aside-browser" \
  "${HOME}/.claude/skills/aside-browser" \
  "${HOME}/.gemini/config/skills/aside-browser" \
  "${HOME}/.codex/skills/aside-browser"; do
  if [[ -e "${stub}" || -L "${stub}" ]]; then
    fail "shadowing stub present: ${stub} (run with --install to archive)"
    STUBS_FOUND=1
  fi
done
if [[ "${STUBS_FOUND}" -eq 0 ]]; then
  ok "no shadowing aside-browser stub in ~/.agents/skills, ~/.claude/skills, ~/.gemini/config/skills, or ~/.codex/skills"
fi

SKILLS_MANIFEST="${HOME}/.gemini/config/skills.json"
if [[ -f "${SKILLS_MANIFEST}" ]]; then
  if find_python; then
    SKILLS_CHECK="$(run_python - "$(to_win_path "${SKILLS_MANIFEST}")" <<'PY'
import json, sys
try:
    with open(sys.argv[1], "r", encoding="utf-8-sig") as f:
        raw = f.read()
    data = json.loads(raw) if raw.strip() else {}
    if not isinstance(data, dict):
        print("ERROR root JSON value is not an object")
    else:
        exc = data.get("exclude")
        if isinstance(exc, list) and "aside-browser" in exc:
            print("OK")
        else:
            print("MISSING")
except Exception as e:
    print(f"ERROR {e}")
PY
)" || SKILLS_CHECK="ERROR python check failed"
    if [[ "${SKILLS_CHECK}" == "OK" ]]; then
      ok "antigravity skills.json excludes aside-browser"
    elif [[ "${SKILLS_CHECK}" == ERROR* ]]; then
      fail "antigravity skills.json unreadable: ${SKILLS_CHECK#ERROR }"
    else
      fail "antigravity skills.json missing aside-browser exclusion array at ${SKILLS_MANIFEST}"
    fi
  else
    fail "no usable Python runtime found to verify ${SKILLS_MANIFEST}${PY_HINT}"
  fi
else
  fail "antigravity skills.json missing aside-browser exclusion array at ${SKILLS_MANIFEST}"
fi

# 6. Antigravity MCP registration
TARGET_BIN="$(to_win_path "${ASIDE_BIN:-${DEFAULT_ASIDE_BIN}}")"
AGY_BIN="$(find_agy_bin || true)"
MCP_CONFIG="${HOME}/.gemini/config/mcp_config.json"

if [[ "${INSTALL_MISSING}" -eq 1 ]]; then
  if [[ -n "${AGY_BIN}" ]]; then
    run_bin "${AGY_BIN}" mcp add aside "${TARGET_BIN}" mcp >/dev/null || true
  fi
  if find_python; then
    if ! MCP_UPD_ERR="$(run_python - "$(to_win_path "${MCP_CONFIG}")" "${TARGET_BIN}" 2>&1 <<'PY'
import json, os, sys
cfg_path, target_bin = sys.argv[1], sys.argv[2]
os.makedirs(os.path.dirname(cfg_path) or ".", exist_ok=True)
try:
    data = {}
    if os.path.exists(cfg_path):
        with open(cfg_path, "r", encoding="utf-8-sig") as f:
            raw = f.read()
        data = json.loads(raw) if raw.strip() else {}
    if not isinstance(data, dict):
        raise ValueError("root JSON value must be an object")
    servers = data.get("mcpServers")
    if servers is None:
        servers = {}
        data["mcpServers"] = servers
    elif not isinstance(servers, dict):
        raise ValueError("mcpServers must be an object")
    entry = servers.get("aside")
    if not isinstance(entry, dict):
        entry = {}
    entry["command"] = target_bin
    entry["args"] = ["mcp"]
    entry["disabled"] = False
    raw_timeout = entry.get("timeoutSeconds")
    try:
        cur_timeout = int(raw_timeout) if raw_timeout is not None and not isinstance(raw_timeout, bool) else 0
    except (TypeError, ValueError):
        cur_timeout = 0
    if cur_timeout < 600:
        entry["timeoutSeconds"] = 600
    servers["aside"] = entry
    with open(cfg_path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
except Exception as e:
    print(str(e), file=sys.stderr)
    sys.exit(1)
PY
    )"; then
      fail "failed updating mcp_config.json: ${MCP_UPD_ERR}"
    fi
  else
    fail "no usable Python runtime found to update ${MCP_CONFIG}${PY_HINT}"
  fi
fi

if [[ -f "${MCP_CONFIG}" ]]; then
  if find_python; then
    MCP_CHECK="$(run_python - "$(to_win_path "${MCP_CONFIG}")" <<'PY'
import json, sys
try:
    with open(sys.argv[1], "r", encoding="utf-8-sig") as f:
        raw = f.read()
    data = json.loads(raw) if raw.strip() else {}
    if not isinstance(data, dict):
        print("ERROR root JSON value is not an object")
    else:
        servers = data.get("mcpServers")
        aside = servers.get("aside") if isinstance(servers, dict) else None
        if not isinstance(aside, dict):
            print("MISSING")
        elif aside.get("disabled"):
            print("DISABLED")
        else:
            print(f"OK command={aside.get('command')} timeoutSeconds={aside.get('timeoutSeconds')}")
except Exception as e:
    print(f"ERROR {e}")
PY
)" || MCP_CHECK="ERROR python check failed"
    if [[ "${MCP_CHECK}" == OK* ]]; then
      ok "antigravity mcp_config.json: ${MCP_CHECK#OK }"
    elif [[ "${MCP_CHECK}" == ERROR* ]]; then
      fail "antigravity mcp_config.json unreadable: ${MCP_CHECK#ERROR }"
    else
      fail "antigravity mcp_config.json aside entry: ${MCP_CHECK} (run with --install)"
    fi
  else
    fail "no usable Python runtime found to verify ${MCP_CONFIG}${PY_HINT}"
  fi
else
  fail "antigravity mcp_config.json not found at ${MCP_CONFIG}"
fi

if [[ -n "${AGY_BIN}" ]]; then
  AGY_LIST_OUT="$(run_bin "${AGY_BIN}" mcp list 2>/dev/null || true)"
  if printf '%s\n' "${AGY_LIST_OUT}" | grep -E -q '^aside[[:space:]]+stdio[[:space:]]+enabled'; then
    ok "agy mcp list: aside stdio enabled"
  else
    fail "agy mcp list does not show aside enabled"
  fi
fi

# 7. Claude Code MCP registration
CLAUDE_BIN="$(find_claude_bin || true)"
CLAUDE_JSON="${HOME}/.claude.json"
if [[ "${INSTALL_MISSING}" -eq 1 && -n "${CLAUDE_BIN}" ]]; then
  if ! run_bin "${CLAUDE_BIN}" mcp get aside >/dev/null 2>&1; then
    run_bin "${CLAUDE_BIN}" mcp add -s user aside -- "${TARGET_BIN}" mcp >/dev/null
  fi
fi

if [[ -n "${CLAUDE_BIN}" ]]; then
  if [[ -f "${CLAUDE_JSON}" ]]; then
    if find_python; then
      CLAUDE_MCP_CHECK="$(run_python - "$(to_win_path "${CLAUDE_JSON}")" <<'PY'
import json, sys
try:
    with open(sys.argv[1], "r", encoding="utf-8-sig") as f:
        raw = f.read()
    data = json.loads(raw) if raw.strip() else {}
    if not isinstance(data, dict):
        print("ERROR root JSON value is not an object")
    else:
        servers = data.get("mcpServers")
        aside = servers.get("aside") if isinstance(servers, dict) else None
        if not isinstance(aside, dict):
            print("MISSING")
        else:
            print(f"OK command={aside.get('command')} args={aside.get('args')}")
except Exception as e:
    print(f"ERROR {e}")
PY
)" || CLAUDE_MCP_CHECK="ERROR python check failed"
      if [[ "${CLAUDE_MCP_CHECK}" == OK* ]]; then
        ok "claude ~/.claude.json: ${CLAUDE_MCP_CHECK#OK }"
      elif [[ "${CLAUDE_MCP_CHECK}" == ERROR* ]]; then
        fail "claude ~/.claude.json unreadable: ${CLAUDE_MCP_CHECK#ERROR }"
      else
        fail "claude ~/.claude.json aside entry: ${CLAUDE_MCP_CHECK} (run with --install)"
      fi
    else
      fail "no usable Python runtime found to verify ${CLAUDE_JSON}${PY_HINT}"
    fi
  else
    fail "claude config not found at ${CLAUDE_JSON}"
  fi

  CLAUDE_GET_OUT="$(run_bin "${CLAUDE_BIN}" mcp get aside 2>/dev/null || true)"
  if printf '%s\n' "${CLAUDE_GET_OUT}" | grep -q 'User config'; then
    ok "claude mcp get aside: User config registered"
  else
    fail "claude mcp get aside missing or not user-scoped"
  fi
else
  ok "claude CLI not installed (skipped Claude Code checks)"
fi

# 8. Codex MCP registration
CODEX_BIN="$(find_codex_bin || true)"
CODEX_TOML="${HOME}/.codex/config.toml"
if [[ "${INSTALL_MISSING}" -eq 1 && -n "${CODEX_BIN}" ]]; then
  if ! run_bin "${CODEX_BIN}" mcp get aside >/dev/null 2>&1; then
    run_bin "${CODEX_BIN}" mcp add aside -- "${TARGET_BIN}" mcp >/dev/null
  fi
fi

if [[ -n "${CODEX_BIN}" ]]; then
  if [[ -f "${CODEX_TOML}" ]]; then
    if grep -Eq '^\[mcp_servers\.aside\][[:space:]]*$' "${CODEX_TOML}"; then
      ok "codex ~/.codex/config.toml: [mcp_servers.aside] present"
    else
      fail "codex ~/.codex/config.toml missing [mcp_servers.aside] (run with --install)"
    fi
  else
    fail "codex config not found at ${CODEX_TOML}"
  fi

  CODEX_GET_OUT="$(run_bin "${CODEX_BIN}" mcp get aside 2>/dev/null || true)"
  if printf '%s\n' "${CODEX_GET_OUT}" | grep -Eq 'enabled:[[:space:]]*true'; then
    ok "codex mcp get aside: enabled: true"
  else
    fail "codex mcp get aside missing or disabled"
  fi
else
  ok "codex CLI not installed (skipped Codex checks)"
fi

# 9. Live aside mcp JSON-RPC probe
if [[ -n "${ASIDE_BIN}" ]] && is_runnable "${ASIDE_BIN}"; then
  if find_python; then
    PROBE_OUT="$(run_python - "$(to_win_path "${ASIDE_BIN}")" <<'PY'
import json, subprocess, sys
bin_path = sys.argv[1]
proc = subprocess.Popen(
    [bin_path, "mcp"],
    stdin=subprocess.PIPE,
    stdout=subprocess.PIPE,
    stderr=subprocess.PIPE,
    text=True,
    encoding="utf-8",
    errors="replace",
)
reqs = [
    {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2024-11-05", "capabilities": {}, "clientInfo": {"name": "aside-doctor", "version": "1.0"}}},
    {"jsonrpc": "2.0", "method": "notifications/initialized"},
    {"jsonrpc": "2.0", "id": 2, "method": "tools/list", "params": {}},
]
payload = "".join(json.dumps(r) + "\n" for r in reqs)
try:
    out, err = proc.communicate(payload, timeout=8)
except subprocess.TimeoutExpired:
    proc.kill()
    try:
        proc.wait(timeout=2)
    except Exception:
        pass
    print("FAIL timeout")
    sys.exit(1)

tools = []
for line in out.splitlines():
    line = line.strip()
    if not line:
        continue
    try:
        msg = json.loads(line)
    except Exception:
        continue
    if msg.get("id") == 2:
        tools = [t.get("name") for t in msg.get("result", {}).get("tools", [])]

required = {"exec", "repl", "browser_profiles", "memory_search"}
missing = sorted(required - set(tools))
if missing:
    print(f"FAIL missing={missing} got={tools}")
    sys.exit(1)
print(f"OK tools={','.join(tools)}")
PY
)" || true
    if [[ "${PROBE_OUT}" == OK* ]]; then
      ok "aside mcp live probe: ${PROBE_OUT#OK }"
    else
      fail "aside mcp live probe failed: ${PROBE_OUT:-no output}"
    fi
  else
    fail "no usable Python runtime found for aside mcp live probe${PY_HINT}"
  fi
fi

if [[ "${FAILURES}" -gt 0 ]]; then
  exit 1
fi
exit 0
