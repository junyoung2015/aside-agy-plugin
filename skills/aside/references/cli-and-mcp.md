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
agy plugin install https://github.com/junyoung2015/aside-agy-plugin
```
- Uses `${PLUGIN_ROOT}/scripts/run-aside-mcp.sh` inside `mcp_config.json` to locate `aside` dynamically (`PATH`, `$HOME/.local/bin/aside`, `/opt/homebrew/bin/aside`, `/usr/local/bin/aside`) with `timeoutSeconds: 600`.
- Exposes the `aside_mcp` server and `/aside` skill across all workspaces automatically.

### Option B: All Harnesses on This Mac (`Antigravity` + `Claude Code` + `Codex`)
1. Install the skill globally (either via `npx skills` or `git clone`):
   ```bash
   # Via Skills CLI:
   npx skills add junyoung2015/aside-agy-plugin -g -y
   "$HOME/.agents/skills/aside/scripts/doctor.sh" --install

   # Or via git clone of the plugin repository:
   git clone https://github.com/junyoung2015/aside-agy-plugin.git "$HOME/.agents/aside-agy-plugin"
   "$HOME/.agents/aside-agy-plugin/scripts/install-all-harnesses.sh"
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

### Health Check & Auto-Repair (Also Run After `aside update -y`)
```bash
"$HOME/.agents/skills/aside/scripts/doctor.sh"
"$HOME/.agents/skills/aside/scripts/doctor.sh" --install
```
> `aside update -y` recreates `~/.agents/skills/aside-browser` and `~/.claude/skills/aside-browser` stubs; re-running `doctor.sh --install` archives them automatically so `/aside` is never shadowed.

### Reloading After Setup
- **Antigravity CLI (`agy`)**: `/skills reload` and `/mcp`.
- **Antigravity App**: Skills apply on the next turn; restart/check `aside` (or `aside_mcp`) under **Plugins (left sidebar) > Installed > MCP Servers**.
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
| `exec` | Simple read-only lookups in the user's signed-in Aside Browser (`Stays off the chat list`). | `prompt` *(required)*, `agent` *(dynamic per harness: `"antigravity"` \| `"claude-code"` \| `"chatgpt"` \| `"opencode"` \| `"hermes"` \| `"grok-bot"` \| `"other"`)*, `title`, `session_id`, `profile_id` *(omit when continuing with `session_id`)*, `session_title` |
| `repl` | Direct Playwright-style JS manipulation in the user's signed-in Aside Browser (persistent scope, 120s timeout). | `code` *(required)*, `agent` *(dynamic per harness — each agent passes its own ID, never hardcoded)*, `title` *(recommended for Agent Activity UI)*, `profile_id` *(changing it resets REPL variables and attached tabs)*, `session_title` |
| `browser_profiles` | List `profileId`, labels, and connection status for this host/account. | *(none)* |
| `memory_search` | Semantic search over Aside's Markdown user memory (`MEMORY.md`, `USER.md`, `projects/*`, `episodic/*`). | `queries` *(1–3 strings, required)*, `max_results` *(1–10, default 5)* |

- **Read-only memory/history MCP mode**: Run `aside mcp --memory` to expose only `memory_search`, `memory_read`, `history_search`, and `history_read` with no browser control.
- **Native-app Computer Use MCP mode**: Run `aside mcp --computer-use [--app <NAME_OR_BUNDLE_ID>]` (repeatable `--app` allowlist) to expose only a `repl` tool whose sole app API is `computer` (local host only; keeps a task on the chat list; requires `aside settings computer-use enable` first).

## 4. CLI Fallbacks & Unseen Secrets

### `aside exec` Fallback & Quota Outage Fallback

```bash
aside exec --agent <agent-id> --title "<task>" --json --timeout 5m "Read <url> and return <fields> only."
```

- **Default model policy**: Keep the default model configured in Aside unless the user explicitly asks for `-m`/`-p` (`openai` uses an OpenAI API key; `openai-codex` uses a connected ChatGPT subscription).
- **Upstream quota/provider outage fallback**: If `aside` MCP `exec` returns a usage-limit or provider error, preserve the `session_id` + error and perform the read-only lookup via MCP `repl` (`await openTab(url)` → `await snapshot(page)` → `await closeTab(page)`), with zero UI mutations.
- Common `exec` flags: `--agent <AGENT>`, `--title <TITLE>`, `--json`, `--timeout <DURATION>`, `--effort <off|minimal|low|medium|high|xhigh|max|ultrabrowse>`, `-s, --speed <default|fast|ultrafast>`, `-m, --model <MODEL>`, `-p, --provider <PROVIDER>`, `--account <u0|u0:PROFILE_ID>`, `--profile <PROFILE_ID>`, `--host <HOST>`, `--incognito`, `--permission <ask|guard|full-access>`.
- Exit codes: `0` completed, `1` failed or `--timeout` elapsed, `2` invalid usage.

### Unseen Secrets (`aside secret` & `aside repl --secret`)

Keep credentials out of prompts, code, and disk. Stored secrets live in RAM for **30 minutes** on the local host only (remote `--host` REPLs cannot read them):

```bash
op read "op://Work/admin/password" | aside secret set pw   # reads stdin (or hidden prompt on a TTY)
aside secret list                                         # names & expiry only, never values
aside secret clear pw                                     # forget one secret (omit name to clear all)
```

Or pass a secret for a single `aside repl` invocation (`NAME=-` reads stdin, `NAME=env:VAR` reads an env var; repeatable; also finds `aside secret set` values):

```bash
op read "op://Work/admin/password" | aside repl --secret pw=- "await page.locator('e12').fill(secret('pw'))"
```

## 5. Session Inspection & Steering

```bash
aside session list
aside session list -n 20 --offset <n>
aside session inspect <session-id>
aside session resume <session-id>
aside session resume <session-id> "Additional lookup instructions"
aside session steer <session-id> "Focus on section X"
aside session queue <session-id> "Return JSON summary"
aside session stop <session-id>
aside session archive <session-id>
aside session delete <session-id> --yes   # only with explicit user confirmation
```

- `list`, `inspect`, `stop`, `archive`, and `resume` support remote hosts.
- `steer`, `queue`, and `delete` reject non-local hosts; pass `--host local` to target this machine explicitly.

## 6. Accounts, Profiles, Memory, History, Settings & Remote Hosts

```bash
aside account list
aside account status
aside account use <u0|u0:PROFILE_ID|default>   # default CLI account/profile (local host only)
aside memory search "<query>" --json
aside memory list --json
aside memory show MEMORY.md
aside memory path
aside history search "<query>"   # captured browsing/app activity (requires Context Awareness on)
aside history read <id>...       # inspect captures/summaries behind ids from history search
aside host list
aside host profiles --host <id-or-name>
aside host use <host>
aside settings get
aside settings save-sessions enable|disable
aside settings computer-use enable|disable
```
