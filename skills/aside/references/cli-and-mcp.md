# Aside CLI, MCP & Cross-Mac Installation Reference

Portable setup, multi-harness wiring, tool schemas, CLI flags, session controls, memory, and troubleshooting for the unified `aside` skill.

## 1. Installing on Another macOS (GitHub / Multi-Harness)

### Prerequisites on the Target Mac
1. **Install Aside Browser & CLI** (if missing):
   ```bash
   curl -fsSL https://releases.aside.com/install.sh | bash
   aside update -y
   aside login
   aside account status
   ```

### Option A: Antigravity-Only 1-Line Plugin Install (Recommended for Antigravity App / `agy`)
```bash
agy plugin install https://github.com/<owner>/<repo>
```
- Uses `${PLUGIN_ROOT}/scripts/run-aside-mcp.sh` inside `mcp_config.json` to locate `aside` dynamically (`PATH`, `$HOME/.local/bin/aside`, `/opt/homebrew/bin/aside`, `/usr/local/bin/aside`) with `timeoutSeconds: 600`.
- Exposes the `aside_mcp` server and `/aside` skill across all workspaces automatically.

### Option B: All Harnesses on This Mac (`Antigravity` + `Claude Code` + `Codex`)
1. Install the skill globally (either via `npx skills` or `git clone`):
   ```bash
   # Via Skills CLI:
   npx skills add <owner>/<repo> -g -y

   # Or via git clone of the plugin repository:
   git clone https://github.com/<owner>/<repo>.git "$HOME/.agents/aside-plugin"
   "$HOME/.agents/aside-plugin/scripts/install-all-harnesses.sh"
   ```
2. Or manually wire each harness using `$HOME` (never hardcode `/Users/<name>`):
   - **Antigravity (`App` & `agy`)**:
     ```bash
     ASIDE_BIN="$(command -v aside || echo "$HOME/.local/bin/aside")"
     agy mcp add aside "$ASIDE_BIN" mcp
     ```
     Ensure `"timeoutSeconds": 600` in `$HOME/.gemini/config/mcp_config.json` and `"exclude": ["aside-browser"]` in `$HOME/.gemini/config/skills.json`.
   - **Claude Code** (`-s user` makes it global across all projects):
     ```bash
     ASIDE_BIN="$(command -v aside || echo "$HOME/.local/bin/aside")"
     claude mcp add -s user aside -- "$ASIDE_BIN" mcp
     claude mcp get aside
     ```
   - **Codex** (`~/.codex/config.toml`):
     ```bash
     ASIDE_BIN="$(command -v aside || echo "$HOME/.local/bin/aside")"
     CODEX_BIN="$(command -v codex || echo "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex")"
     "$CODEX_BIN" mcp add aside -- "$ASIDE_BIN" mcp
     "$CODEX_BIN" mcp get aside
     ```

### Health Check & Auto-Repair
```bash
"$HOME/.agents/skills/aside/scripts/doctor.sh"
"$HOME/.agents/skills/aside/scripts/doctor.sh" --install
```

### Reloading After Setup
- **Antigravity CLI (`agy`)**: `/skills reload` and `/mcp`.
- **Antigravity App**: Skills apply on the next turn; restart/check `aside` (or `aside_mcp`) under **Customizations > Installed > MCP Servers**.
- **Claude Code / Codex**: Start a new session to load updated global skills and MCP servers.

## 2. Unified Multi-Agent Layout

- **Canonical skill hub**: `$HOME/.agents/skills/aside/`
- **Zero-copy builtin symlink**: `$HOME/.agents/skills/aside/references/builtin` → active Aside account's `skills/builtin` (typically `$HOME/.aside/u/0/skills/builtin`)
- **Harness skill symlinks**:
  - **Antigravity**: `$HOME/.gemini/config/skills/aside` → `$HOME/.agents/skills/aside`
  - **Claude Code**: `$HOME/.claude/skills/aside` → `../../.agents/skills/aside`
  - **Codex**: `$HOME/.codex/skills/aside` → `$HOME/.agents/skills/aside`

## 3. Aside MCP Tools (`aside mcp`)

| Tool | Role | Key Arguments |
| :--- | :--- | :--- |
| `exec` | Simple read-only lookups in the user's signed-in Aside Browser (`Stays off the chat list`). | `prompt` *(required)*, `session_id`, `session_title`, `profile_id` |
| `repl` | Direct Playwright-style JS manipulation in the user's signed-in Aside Browser (persistent scope, 120s timeout). | `title` *(required)*, `code` *(required)*, `profile_id`, `session_title` |
| `browser_profiles` | List `profileId`, labels, and connection status for this host/account. | *(none)* |
| `memory_search` | Semantic search over Aside's Markdown user memory (`MEMORY.md`, `USER.md`, `projects/*`, `episodic/*`). | `queries` *(1–3 strings, required)*, `max_results` *(1–10, default 5)* |

## 4. `aside exec` CLI Fallback & Quota Outage Fallback

```bash
aside exec --json --timeout 5m "Read <url> and return <fields> only."
```

- **Upstream quota/provider outage fallback**: If `aside` MCP `exec` returns a usage-limit or provider error, preserve the `session_id` + error and perform the read-only lookup via MCP `repl` (`await openTab(url)` → `await snapshot(page)` → `await closeTab(page)`), with zero UI mutations.
- Common `exec` flags: `--json`, `--timeout <DURATION>`, `--effort <off|minimal|low|medium|high|xhigh|max|ultrabrowse>`, `-s, --speed <default|fast>`, `-m, --model <MODEL>`, `-p, --provider <PROVIDER>`, `--account <u0|u0:PROFILE_ID>`, `--profile <PROFILE_ID>`, `--host <HOST>`, `--incognito`, `--permission <ask|guard|full-access>`.
- Exit codes: `0` completed, `1` failed or `--timeout` elapsed, `2` invalid usage.

## 5. Session Inspection & Steering

```bash
aside session list
aside session resume <session-id>
aside session resume <session-id> "Additional lookup instructions"
aside session steer <session-id> "Focus on section X"
aside session queue <session-id> "Return JSON summary"
aside session stop <session-id>
aside session archive <session-id>
aside session delete <session-id> --yes   # only with explicit user confirmation
```

## 6. Memory, Settings & Remote Hosts

```bash
aside memory search "<query>" --json
aside memory list --json
aside memory show MEMORY.md
aside memory path
aside host list
aside host profiles --host <id-or-name>
aside host use <host>
aside settings get
aside settings save-sessions enable|disable
```
