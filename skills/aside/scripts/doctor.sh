#!/usr/bin/env bash
set -euo pipefail

INSTALL_MISSING=0

usage() {
  cat <<'EOF'
Usage: doctor.sh [--install] [--help]

Verify Aside CLI, Aside login state, unified ~/.agents/skills/aside hub,
zero-copy references/builtin symlink, Antigravity/Claude/Codex skill links
and MCP registrations, and live aside mcp tool discovery.

Options:
  --install   Install/repair missing Aside CLI, skill symlinks, stub archives,
              and MCP registrations across Antigravity, Claude Code, and Codex.
  -h, --help  Show this help message and exit.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --install)
      INSTALL_MISSING=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

FAILURES=0
ok()   { printf '[OK]   %s\n' "$1"; }
fail() { printf '[FAIL] %s\n' "$1" >&2; FAILURES=$((FAILURES + 1)); }

CANON_DIR="${HOME}/.agents/skills/aside"
BACKUP_DIR="${HOME}/.aside/cli/aside-browser-stub.bak"

# 1. Aside binary
ASIDE_BIN=""
for candidate in "$(command -v aside 2>/dev/null || true)" "${HOME}/.local/bin/aside" "/opt/homebrew/bin/aside" "/usr/local/bin/aside"; do
  if [[ -n "${candidate}" && -x "${candidate}" ]]; then
    ASIDE_BIN="${candidate}"
    break
  fi
done

if [[ -z "${ASIDE_BIN}" && "${INSTALL_MISSING}" -eq 1 ]]; then
  echo "Installing Aside CLI..."
  curl -fsSL https://releases.aside.com/install.sh | bash
  for candidate in "$(command -v aside 2>/dev/null || true)" "${HOME}/.local/bin/aside" "/opt/homebrew/bin/aside" "/usr/local/bin/aside"; do
    if [[ -n "${candidate}" && -x "${candidate}" ]]; then
      ASIDE_BIN="${candidate}"
      break
    fi
  done
fi

if [[ -n "${ASIDE_BIN}" && -x "${ASIDE_BIN}" ]]; then
  ASIDE_VER="$("${ASIDE_BIN}" --version 2>/dev/null | head -n 1 || true)"
  ok "aside binary: ${ASIDE_BIN} (${ASIDE_VER:-unknown})"
else
  fail "aside binary not found (run with --install or install from https://releases.aside.com/install.sh)"
fi

# 2. Aside account login + dynamic builtin path discovery
BUILTIN_SRC=""
if [[ -n "${ASIDE_BIN}" && -x "${ASIDE_BIN}" ]]; then
  ACCOUNT_OUT="$("${ASIDE_BIN}" account list 2>&1 || true)"
  if printf '%s\n' "${ACCOUNT_OUT}" | grep -q 'signed in'; then
    ok "aside account: signed in"
  else
    fail "aside account not signed in (run: ${ASIDE_BIN} login)"
  fi

  MEM_PATH="$("${ASIDE_BIN}" memory path 2>/dev/null | head -n 1 || true)"
  if [[ -n "${MEM_PATH}" ]]; then
    CAND_BUILTIN="$(dirname "${MEM_PATH}")/skills/builtin"
    if [[ -d "${CAND_BUILTIN}" ]]; then
      BUILTIN_SRC="${CAND_BUILTIN}"
    fi
  fi
fi

if [[ -z "${BUILTIN_SRC}" && -d "${HOME}/.aside/u/0/skills/builtin" ]]; then
  BUILTIN_SRC="${HOME}/.aside/u/0/skills/builtin"
fi

# 3. Canonical skill + builtin symlink
if [[ -f "${CANON_DIR}/SKILL.md" ]] && grep -q '^name: aside$' "${CANON_DIR}/SKILL.md"; then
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
  if [[ ! -L "${CANON_DIR}/references/builtin" ]]; then
    rm -rf "${CANON_DIR}/references/builtin"
  fi
  ln -sfn "${BUILTIN_SRC}" "${CANON_DIR}/references/builtin"
fi

if [[ -f "${CANON_DIR}/references/builtin/chrome/SKILL.md" && -f "${CANON_DIR}/references/builtin/site-specific/amazon/SKILL.md" ]]; then
  ok "builtin symlink: ${CANON_DIR}/references/builtin -> $(readlink "${CANON_DIR}/references/builtin" 2>/dev/null || echo "${BUILTIN_SRC}")"
else
  fail "builtin symlink broken or missing (${CANON_DIR}/references/builtin)"
fi

# 4. Repair & verify harness skill symlinks + stub archiving
if [[ "${INSTALL_MISSING}" -eq 1 ]]; then
  mkdir -p "${BACKUP_DIR}" "${HOME}/.gemini/config/skills" "${HOME}/.claude/skills" "${HOME}/.codex/skills"
  if [[ -e "${HOME}/.agents/skills/aside-browser" ]]; then
    rm -rf "${BACKUP_DIR}/agents-aside-browser"
    mv "${HOME}/.agents/skills/aside-browser" "${BACKUP_DIR}/agents-aside-browser"
  fi
  if [[ -e "${HOME}/.claude/skills/aside-browser" ]]; then
    rm -rf "${BACKUP_DIR}/claude-aside-browser"
    mv "${HOME}/.claude/skills/aside-browser" "${BACKUP_DIR}/claude-aside-browser"
  fi
  ln -sfn "${CANON_DIR}" "${HOME}/.gemini/config/skills/aside"
  ln -sfn "../../.agents/skills/aside" "${HOME}/.claude/skills/aside"
  ln -sfn "${CANON_DIR}" "${HOME}/.codex/skills/aside"

  SKILLS_MANIFEST="${HOME}/.gemini/config/skills.json"
  python3 - "${SKILLS_MANIFEST}" <<'PY'
import json, os, sys
p = sys.argv[1]
os.makedirs(os.path.dirname(p), exist_ok=True)
data = {}
if os.path.exists(p):
    with open(p, "r", encoding="utf-8") as f:
        data = json.load(f)
exc = data.get("exclude", [])
if "aside-browser" not in exc:
    exc.append("aside-browser")
data["exclude"] = exc
with open(p, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
PY
fi

SYMLINK_CHECK="$(python3 - "${CANON_DIR}" <<'PY'
import os, sys
canon = os.path.realpath(os.path.join(sys.argv[1], "SKILL.md"))
targets = {
    "antigravity": os.path.expanduser("~/.gemini/config/skills/aside/SKILL.md"),
    "claude": os.path.expanduser("~/.claude/skills/aside/SKILL.md"),
    "codex": os.path.expanduser("~/.codex/skills/aside/SKILL.md"),
}
bad = []
for name, path in targets.items():
    if not os.path.exists(path) or os.path.realpath(path) != canon:
        bad.append(f"{name}={os.path.realpath(path)}")
if bad:
    print("FAIL " + ", ".join(bad))
else:
    print("OK antigravity,claude,codex -> " + canon)
PY
)"
if [[ "${SYMLINK_CHECK}" == OK* ]]; then
  ok "harness skill symlinks: ${SYMLINK_CHECK#OK }"
else
  fail "harness skill symlinks mismatch: ${SYMLINK_CHECK}"
fi

# 5. Shadowing aside-browser stub checks
STUBS_FOUND=0
for stub in "${HOME}/.agents/skills/aside-browser" "${HOME}/.claude/skills/aside-browser"; do
  if [[ -e "${stub}" ]]; then
    fail "shadowing stub present: ${stub} (run with --install to archive)"
    STUBS_FOUND=1
  fi
done
if [[ "${STUBS_FOUND}" -eq 0 ]]; then
  ok "no shadowing aside-browser stub in ~/.agents/skills or ~/.claude/skills"
fi

SKILLS_MANIFEST="${HOME}/.gemini/config/skills.json"
if [[ -f "${SKILLS_MANIFEST}" ]] && grep -q '"aside-browser"' "${SKILLS_MANIFEST}"; then
  ok "antigravity skills.json excludes aside-browser"
else
  fail "antigravity skills.json missing aside-browser exclusion at ${SKILLS_MANIFEST}"
fi

# 6. Antigravity MCP registration
TARGET_BIN="${ASIDE_BIN:-${HOME}/.local/bin/aside}"
MCP_CONFIG="${HOME}/.gemini/config/mcp_config.json"
if [[ "${INSTALL_MISSING}" -eq 1 ]]; then
  if command -v agy >/dev/null 2>&1; then
    agy mcp add aside "${TARGET_BIN}" mcp >/dev/null
  fi
  python3 - "${MCP_CONFIG}" "${TARGET_BIN}" <<'PY'
import json, os, sys
cfg_path, target_bin = sys.argv[1], sys.argv[2]
os.makedirs(os.path.dirname(cfg_path), exist_ok=True)
data = {}
if os.path.exists(cfg_path):
    with open(cfg_path, "r", encoding="utf-8") as f:
        data = json.load(f)
servers = data.setdefault("mcpServers", {})
entry = servers.get("aside", {})
entry["command"] = target_bin
entry["args"] = ["mcp"]
entry["disabled"] = False
if int(entry.get("timeoutSeconds", 0) or 0) < 600:
    entry["timeoutSeconds"] = 600
servers["aside"] = entry
with open(cfg_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
PY
fi

if [[ -f "${MCP_CONFIG}" ]]; then
  MCP_CHECK="$(python3 - "${MCP_CONFIG}" <<'PY'
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    data = json.load(f)
aside = data.get("mcpServers", {}).get("aside")
if not isinstance(aside, dict):
    print("MISSING")
elif aside.get("disabled"):
    print("DISABLED")
else:
    print(f"OK command={aside.get('command')} timeoutSeconds={aside.get('timeoutSeconds')}")
PY
)"
  if [[ "${MCP_CHECK}" == OK* ]]; then
    ok "antigravity mcp_config.json: ${MCP_CHECK#OK }"
  else
    fail "antigravity mcp_config.json aside entry: ${MCP_CHECK} (run with --install)"
  fi
else
  fail "antigravity mcp_config.json not found at ${MCP_CONFIG}"
fi

if command -v agy >/dev/null 2>&1; then
  AGY_LIST_OUT="$(agy mcp list 2>/dev/null || true)"
  if printf '%s\n' "${AGY_LIST_OUT}" | grep -E -q '^aside[[:space:]]+stdio[[:space:]]+enabled'; then
    ok "agy mcp list: aside stdio enabled"
  else
    fail "agy mcp list does not show aside enabled"
  fi
fi

# 7. Claude Code MCP registration
CLAUDE_BIN=""
for candidate in "$(command -v claude 2>/dev/null || true)" "${HOME}/.local/bin/claude"; do
  if [[ -n "${candidate}" && -x "${candidate}" ]]; then
    CLAUDE_BIN="${candidate}"
    break
  fi
done

CLAUDE_JSON="${HOME}/.claude.json"
if [[ "${INSTALL_MISSING}" -eq 1 && -n "${CLAUDE_BIN}" ]]; then
  if ! "${CLAUDE_BIN}" mcp get aside >/dev/null 2>&1; then
    "${CLAUDE_BIN}" mcp add -s user aside -- "${TARGET_BIN}" mcp >/dev/null
  fi
fi

if [[ -n "${CLAUDE_BIN}" ]]; then
  if [[ -f "${CLAUDE_JSON}" ]]; then
    CLAUDE_MCP_CHECK="$(python3 - "${CLAUDE_JSON}" <<'PY'
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    data = json.load(f)
aside = data.get("mcpServers", {}).get("aside")
if not isinstance(aside, dict):
    print("MISSING")
else:
    print(f"OK command={aside.get('command')} args={aside.get('args')}")
PY
)"
    if [[ "${CLAUDE_MCP_CHECK}" == OK* ]]; then
      ok "claude ~/.claude.json: ${CLAUDE_MCP_CHECK#OK }"
    else
      fail "claude ~/.claude.json aside entry: ${CLAUDE_MCP_CHECK} (run with --install)"
    fi
  else
    fail "claude config not found at ${CLAUDE_JSON}"
  fi

  CLAUDE_GET_OUT="$("${CLAUDE_BIN}" mcp get aside 2>/dev/null || true)"
  if printf '%s\n' "${CLAUDE_GET_OUT}" | grep -q 'User config'; then
    ok "claude mcp get aside: User config registered"
  else
    fail "claude mcp get aside missing or not user-scoped"
  fi
else
  ok "claude CLI not installed (skipped Claude Code checks)"
fi

# 8. Codex MCP registration
CODEX_BIN=""
for candidate in "$(command -v codex 2>/dev/null || true)" "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex"; do
  if [[ -n "${candidate}" && -x "${candidate}" ]]; then
    CODEX_BIN="${candidate}"
    break
  fi
done

CODEX_TOML="${HOME}/.codex/config.toml"
if [[ "${INSTALL_MISSING}" -eq 1 && -n "${CODEX_BIN}" ]]; then
  if ! "${CODEX_BIN}" mcp get aside >/dev/null 2>&1; then
    "${CODEX_BIN}" mcp add aside -- "${TARGET_BIN}" mcp >/dev/null
  fi
fi

if [[ -n "${CODEX_BIN}" ]]; then
  if [[ -f "${CODEX_TOML}" ]]; then
    if grep -q '^\[mcp_servers\.aside\]' "${CODEX_TOML}"; then
      ok "codex ~/.codex/config.toml: [mcp_servers.aside] present"
    else
      fail "codex ~/.codex/config.toml missing [mcp_servers.aside] (run with --install)"
    fi
  else
    fail "codex config not found at ${CODEX_TOML}"
  fi

  CODEX_GET_OUT="$("${CODEX_BIN}" mcp get aside 2>/dev/null || true)"
  if printf '%s\n' "${CODEX_GET_OUT}" | grep -q 'enabled: true'; then
    ok "codex mcp get aside: enabled: true"
  else
    fail "codex mcp get aside missing or disabled"
  fi
else
  ok "codex CLI not installed (skipped Codex checks)"
fi

# 9. Live aside mcp JSON-RPC probe
if [[ -n "${ASIDE_BIN}" && -x "${ASIDE_BIN}" ]]; then
  PROBE_OUT="$(python3 - "${ASIDE_BIN}" <<'PY'
import json, subprocess, sys
bin_path = sys.argv[1]
proc = subprocess.Popen(
    [bin_path, "mcp"],
    stdin=subprocess.PIPE,
    stdout=subprocess.PIPE,
    stderr=subprocess.PIPE,
    text=True,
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
fi

if [[ "${FAILURES}" -gt 0 ]]; then
  exit 1
fi
exit 0
