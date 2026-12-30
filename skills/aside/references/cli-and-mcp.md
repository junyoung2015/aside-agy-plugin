# Aside CLI, MCP & Cross-Platform Installation Reference

Portable setup, multi-harness wiring, tool schemas, CLI flags, session controls, memory, and troubleshooting for the unified `aside` skill on **macOS**, **Linux**, and **Windows**.

## 1. Installing Cross-Platform (GitHub / Multi-Harness)

### Prerequisites on the Target Machine

**macOS / Linux:**
```bash
curl -fsSL https://releases.aside.com/install.sh | bash
aside update -y
aside login
aside account status
```

**Windows (PowerShell 5.1+):**
```powershell
# Download the Authenticode-signed installer to a file first — NEVER use `irm | iex`
# (install.ps1 rejects piped execution when $PSCommandPath is unset).
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$tmp = Join-Path ([IO.Path]::GetTempPath()) "aside-install-$([guid]::NewGuid().ToString('N')).ps1"
try {
  Invoke-WebRequest -UseBasicParsing -Uri 'https://releases.aside.com/install.ps1' -OutFile $tmp
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tmp
} finally {
  Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
}

$asideBin = Join-Path $env:LOCALAPPDATA 'Aside\CLI\current\aside.exe'
& $asideBin update -y
& $asideBin login
& $asideBin account status
```
> **Windows `PATH` & Env-Var Notes:**
> - Aside Desktop does **not** bundle `aside.exe`; `install.ps1` installs `aside.exe` separately under `%LOCALAPPDATA%\Aside\CLI\versions\win-<arch>\<ver>\`, links `%LOCALAPPDATA%\Aside\CLI\current` as an NTFS Directory Junction, and appends `current` to User `PATH` (`HKCU\Environment\Path`). Already-running GUI apps (Antigravity, terminals) keep their stale inherited `PATH` until restarted, so the plugin launcher (`scripts/run-aside-mcp.mjs`) and `doctor.ps1` auto-discover `%LOCALAPPDATA%\Aside\CLI\current\aside.exe` directly.
> - `install.ps1` accepts `-InstallDirectory` (from `ASIDE_CLI_INSTALL_DIR`, default `%LOCALAPPDATA%\Aside\CLI`) and `-SkipPathUpdate` (or `ASIDE_CLI_SKIP_PATH=1` to skip editing User `PATH`). The inner Windows installer temporarily sets `$env:ASIDE_CLI_INSTALL_DIR` while running `aside.exe prepare-native-cache`, which explains why `aside.exe --help` describes `ASIDE_CLI_INSTALL_DIR` as the state directory for `auth.json` and `config.json` (default `~/.aside/cli`). Launchers guard any `ASIDE_CLI_INSTALL_DIR` probe with an executable-file check.
> - `https://releases.aside.com/install.cmd` does not exist (404), and `install.sh` supports macOS and Linux only.

### Option A: Antigravity-Only 1-Line Plugin Install (Recommended for Antigravity App / `agy`)
```bash
agy plugin install https://github.com/junyoung2015/aside-agy-plugin
```
- Uses a single cross-platform `mcp_config.json` entry (`"command": "node"`, `"args": ["${PLUGIN_ROOT}/scripts/run-aside-mcp.mjs"]`, `"timeoutSeconds": 600`) — requires `node` on `PATH` and avoids `/bin/bash` and the WindowsApps `python3`/`bash` alias traps. If Node.js is installed only via `nvm`, `fnm`, `asdf`, or `volta` and a GUI host does not inherit login-shell `PATH`, use **Option B**, which registers the `aside` binary directly without Node.js.
- `run-aside-mcp.mjs` resolves `aside` dynamically in order: `ASIDE_BIN` → `PATH`/`PATHEXT` → Windows (`%ASIDE_CLI_INSTALL_DIR%\current\aside.exe`, `%LOCALAPPDATA%\Aside\CLI\current\aside.exe`, `%USERPROFILE%\.local\bin\aside.exe`) or macOS/Linux (`$HOME/.local/bin/aside`, `/opt/homebrew/bin/aside`, `/usr/local/bin/aside`).
- Exposes the `aside_mcp` server and `/aside` skill across all workspaces automatically.

### Option B: All Harnesses (`Antigravity` + `Claude Code` + `Codex`)

**macOS / Linux:**
```bash
git clone https://github.com/junyoung2015/aside-agy-plugin.git "$HOME/.agents/aside-agy-plugin"
"$HOME/.agents/aside-agy-plugin/scripts/install-all-harnesses.sh"
```

**Windows (PowerShell):**
```powershell
git clone https://github.com/junyoung2015/aside-agy-plugin.git (Join-Path $env:USERPROFILE '.agents\aside-agy-plugin')
powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $env:USERPROFILE '.agents\aside-agy-plugin\scripts\install-all-harnesses.ps1')
```
> Git Bash note: `install-all-harnesses.sh` and `doctor.sh` delegate automatically to `doctor.ps1` when running on `MINGW*`/`MSYS*`/`CYGWIN*` with `powershell.exe` available (`--force-bash` runs the hardened bash body directly).

### Option C: Skills CLI (`npx skills`)

**macOS / Linux:**
```bash
npx skills add junyoung2015/aside-agy-plugin -g -y
"$HOME/.agents/skills/aside/scripts/doctor.sh" --install
```

**Windows (PowerShell):**
```powershell
npx skills add junyoung2015/aside-agy-plugin -g -y
powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $env:USERPROFILE '.agents\skills\aside\scripts\doctor.ps1') -Install
```

### Manual Harness Wiring (Alternative to `doctor --install` / `-Install`)

**macOS / Linux (never hardcode `/Users/<name>`):**
- **Antigravity (`App` & `agy`)**:
  ```bash
  ASIDE_BIN="$(command -v aside || echo "$HOME/.local/bin/aside")"
  agy mcp add aside "$ASIDE_BIN" mcp
  ```
  Ensure `"timeoutSeconds": 600` in `$HOME/.gemini/config/mcp_config.json` and `"exclude": ["aside-browser"]` in `$HOME/.gemini/config/skills.json` (defense-in-depth — see stub archiving note below).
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

**Windows (PowerShell — never hardcode `C:\Users\<name>`):**
- **Antigravity (`App` & `agy`)**:
  ```powershell
  $asideBin = Join-Path $env:LOCALAPPDATA 'Aside\CLI\current\aside.exe'
  $agyBin = (Get-Command agy -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
  if (-not $agyBin) { $agyBin = Join-Path $env:LOCALAPPDATA 'agy\bin\agy.exe' }
  & $agyBin mcp add aside $asideBin mcp
  ```
  Ensure `"timeoutSeconds": 600` and `"disabled": false` in `%USERPROFILE%\.gemini\config\mcp_config.json`.
- **Claude Code** (`-s user` makes it global across all projects):
  ```powershell
  $asideBin = Join-Path $env:LOCALAPPDATA 'Aside\CLI\current\aside.exe'
  claude mcp add -s user aside -- $asideBin mcp
  claude mcp get aside
  ```
- **Codex** (`%USERPROFILE%\.codex\config.toml`):
  ```powershell
  $asideBin = Join-Path $env:LOCALAPPDATA 'Aside\CLI\current\aside.exe'
  codex mcp add aside -- $asideBin mcp
  codex mcp get aside
  ```
  If editing `%USERPROFILE%\.codex\config.toml` directly, wrap Windows paths in **TOML single-quoted literal strings** (e.g., `command = 'C:\...\aside.exe'`) so backslashes are not parsed as escape sequences.

> **`skills.json` Exclusion Note:** Per Antigravity's `json_configs.md`, top-level `"exclude": ["aside-browser"]` filters only explicitly configured paths and does **not** filter inherited user-environment skills (`~/.agents/skills/`). Archiving the `aside-browser` stub folders (`doctor.sh --install` / `doctor.ps1 -Install`) is the **primary defense**; keep `skills.json` `"exclude"` as defense-in-depth only.

### Health Check & Auto-Repair (Also Run After `aside update -y`)

**macOS / Linux:**
```bash
"$HOME/.agents/skills/aside/scripts/doctor.sh"
"$HOME/.agents/skills/aside/scripts/doctor.sh" --install
```

**Windows (PowerShell):**
```powershell
$doctor = Join-Path $env:USERPROFILE '.agents\skills\aside\scripts\doctor.ps1'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $doctor
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $doctor -Install   # also accepts --install
```
> `aside update -y` recreates `aside-browser` stubs across `~/.agents/skills/aside-browser`, `~/.claude/skills/aside-browser`, `~/.gemini/config/skills/aside-browser`, and `~/.codex/skills/aside-browser` (`%USERPROFILE%\...` equivalents on Windows) — and `aside skills install --target antigravity` now creates `~/.gemini/config/skills/aside-browser/SKILL.md`, which still hardcodes `curl -fsSL https://releases.aside.com/install.sh | bash` even on Windows. Re-running `doctor.sh --install` / `doctor.ps1 -Install` archives all 4 locations to `~/.aside/cli/aside-browser-stub.bak` (`%USERPROFILE%\.aside\cli\aside-browser-stub.bak`) so `/aside` is never shadowed.

### Reloading After Setup
- **Antigravity CLI (`agy`)**: `/skills reload` and `/mcp`.
- **Antigravity App**: Skills apply on the next turn; restart/check `aside` (or `aside_mcp`) under **Plugins (left sidebar) > Installed > MCP Servers**.
- **Claude Code / Codex**: Start a new session to load updated global skills and MCP servers.

## 2. Unified Multi-Agent Layout

Use **symlinks** on macOS/Linux and **unprivileged absolute-path NTFS Directory Junctions** (`New-Item -ItemType Junction` / `mklink /J`) on Windows:

- **Canonical skill hub**: `$HOME/.agents/skills/aside/` (`%USERPROFILE%\.agents\skills\aside\`)
- **Zero-copy builtin link**: `references/builtin` → active Aside account's `skills/builtin` (typically `$HOME/.aside/u/0/skills/builtin` or `%USERPROFILE%\.aside\u\0\skills\builtin`)
- **Harness skill links**:
  - **Antigravity**: `$HOME/.gemini/config/skills/aside` (`%USERPROFILE%\.gemini\config\skills\aside`) → canonical skill hub
  - **Claude Code**: `$HOME/.claude/skills/aside` (`%USERPROFILE%\.claude\skills\aside`) → `../../.agents/skills/aside` on macOS/Linux, **absolute** `%USERPROFILE%\.agents\skills\aside` on Windows
  - **Codex**: `$HOME/.codex/skills/aside` (`%USERPROFILE%\.codex\skills\aside`) → canonical skill hub

> **Windows Link Traps:**
> - **Never use relative NTFS Junction targets** (e.g., `..\..\.agents\skills\aside`): Windows resolves junction targets relative to the current working directory, not the link parent, creating dangling links.
> - **Never rely on default Git Bash `ln -sfn`**: with `MSYS` unset it silently performs a deep directory copy instead of creating a link (breaking zero-copy updates), and `MSYS=winsymlinks:nativestrict` fails without Administrator / Developer Mode. Use `doctor.ps1` / `install-all-harnesses.ps1` (absolute NTFS Directory Junctions).

## 3. Aside MCP Tools (`aside mcp`)

| Tool | Role | Key Arguments |
| :--- | :--- | :--- |
| `exec` | Simple read-only lookups in the user's signed-in Aside Browser (`Stays off the chat list`). | `prompt` *(required)*, `agent` *(dynamic per harness — 9 verified values: `"claude-code"` \| `"chatgpt"` \| `"grok-bot"` \| `"muse"` \| `"antigravity"` \| `"fx"` \| `"opencode"` \| `"hermes"` \| `"other"`)*, `title`, `session_id`, `profile_id` *(omit when continuing with `session_id`)*, `session_title` |
| `repl` | Direct Playwright-style JS manipulation in the user's signed-in Aside Browser (persistent scope, 120s timeout; `pwd`/`fs` cannot read repo files directly — copy into `pwd` or inline contents). | `code` *(required)*, `agent` *(dynamic per harness — 9 verified values; never hardcoded)*, `title` *(recommended for Agent Activity UI)*, `profile_id` *(changing it resets REPL variables and attached tabs)*, `session_title` |
| `browser_profiles` | List `profileId`, labels, and connection status for this host/account. | *(none)* |
| `memory_search` | Semantic search over Aside's Markdown user memory (`MEMORY.md`, `USER.md`, `projects/*`, `episodic/*`). Read full notes via returned absolute paths with file tools (keep `~/.aside` read-only). | `queries` *(1–3 strings, required)*, `max_results` *(1–10, default 5)* |

- **Read-only memory/history MCP mode**: Run `aside mcp --memory` to expose only these 4 tools with no browser control:
  - `memory_search`: `queries` *(1–3 strings, required)*, `max_results` *(1–10, default 5)* — read full notes via returned absolute paths with file tools.
  - `memory_read`: `path` *(required)*, `offset`, `limit`.
  - `history_search`: `queries`, `from`, `to`, `app`, `domain`, `limit`, `offset`.
  - `history_read`: `ids` *(required)*, `match`, `context_lines`, `offset`.
- **Native-app Computer Use MCP mode**: Run `aside mcp --computer-use [--app <NAME_OR_BUNDLE_ID>]` (repeatable `--app` allowlist) to expose only a `repl` tool whose sole app API is `computer` (local host only; keeps a task on the chat list; requires `aside settings computer-use enable` first).
  - **Windows UX difference** (`builtin/computer-use/SKILL.md`): unlike macOS background cursors, **every action on Windows takes the foreground screen** (brings the app to front, glows screen edges, replaces the pointer, and locks the user's mouse/keyboard; reading never takes the screen). `setValue` never presses Return; rich paste, click/drag modifiers, hiding apps, and system shortcuts are unavailable; use `Control_L` instead of `Super_L` (refused Windows key); elevated apps, security prompts, and the Start menu/search/taskbar require the user; escape backslashes (`'C:\\dir\\file.txt'`) in JS paths.
  - **Aside Flash (`app.flash`)** (`builtin/computer-use/SKILL.md`): when Faster Computer Use is on, pass a self-contained single-app goal (up to 2,000 chars; no conversation context — include all values, limits, and stopping points; one goal per app) to `await app.flash('<goal>')` so a faster live-watching model acts and prints fresh state. It cannot use the menu bar or passwords (and in the background shares the same limits as manual actions); read-only tasks still read state directly, wait for it to return and fall back manually only if it can't complete a step or fails to connect, verify in the printed state (not only its message), and ask the user if it stops for an unrequested confirmation.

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

**macOS / Linux (Bash / Zsh):**
```bash
op read "op://Work/admin/password" | aside secret set pw   # reads stdin (or hidden prompt on a TTY)
aside secret list                                         # names & expiry only, never values
aside secret clear pw                                     # forget one secret (omit name to clear all)
```

Or pass a secret for a single `aside repl` invocation (`NAME=-` reads stdin, `NAME=env:VAR` reads an env var; repeatable; also finds `aside secret set` values):

```bash
op read "op://Work/admin/password" | aside repl --secret pw=- "await page.locator('e12').fill(secret('pw'))"
```

**Windows PowerShell 5.1 Secret-Piping Warning:**
Do **not** pipe secrets directly with `|` in Windows PowerShell 5.1:
- Default `$OutputEncoding` in a fresh PowerShell 5.1 session is `us-ascii` (silently corrupts non-ASCII characters to `??`).
- `[Text.Encoding]::UTF8` prepends a 3-byte UTF-8 BOM (`EF BB BF`).
- Even `New-Object Text.UTF8Encoding($false)` still appends trailing `\r\n` (CRLF).
- Observed `aside.exe secret set` behavior: empty (`0B`) and CRLF-only (`\r\n`) stdin exit `2` (`Error: No value for secret <name> on stdin.`); spaces-only (`"   "`) exits `0` and is stored; non-empty trailing `\r\n` and UTF-8 BOM both exit `0` — whether trailing `\r\n` is trimmed or the BOM is stripped cannot be verified because stored values cannot be read back. Write raw UTF-8 no-BOM bytes directly via `.NET ProcessStartInfo` (or pipe from Git Bash / `printf '%s'`):

```powershell
$asideBin = Join-Path $env:LOCALAPPDATA 'Aside\CLI\current\aside.exe'
$value = (op read 'op://Work/admin/password') -replace '\r?\n$', ''
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = $asideBin
$psi.Arguments = 'secret set pw'
$psi.UseShellExecute = $false
$psi.RedirectStandardInput = $true
$psi.CreateNoWindow = $true
$p = [Diagnostics.Process]::Start($psi)
$bytes = (New-Object Text.UTF8Encoding($false)).GetBytes($value)
$p.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
$p.StandardInput.BaseStream.Close()
$p.WaitForExit()
$value = $null; $bytes = $null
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
aside account use <u0:PROFILE_ID> --agent <AGENT_ID|default>   # pin unattended profile (or default fallback for agents without one; local host only)
aside account use <u0> --agent default                        # list unattended profiles for the account
aside account use <u0> --agent <AGENT_ID> --clear             # clear an agent's unattended profile
aside memory search "<query>" --json
aside memory list --json
aside memory show MEMORY.md
aside memory path
aside history search ["<query>"] [--account <ACCOUNT>] [--from YYYY-MM-DD] [--to <YYYY-MM-DD|cursor>] [--app <NAME>] [--domain <DOMAIN>] [-n|--limit <1..100>] [--offset <N>]   # captured browsing/app activity (requires Context Awareness on; omit query for timeline)
aside history read <id>... [--account <ACCOUNT>] [--match <TEXT>] [--context-lines <0..100>] [--offset <N>]   # inspect captures/summaries behind ids from history search
aside host list
aside host profiles --host <id-or-name>
aside host use <host>
aside usage [--json] [--account <ACCOUNT>]   # read-only weekly credits & reset time (offline after login or with ASIDE_API_TOKEN; else reads running Aside Browser)
aside settings get                           # omits computer-use and analytics
aside settings save-sessions enable|disable
aside settings computer-use enable|disable
aside settings analytics enable|disable
```
> On Windows, `aside memory path` outputs backslash paths with a trailing LF (`\n`, not `\r\n`), e.g. `%USERPROFILE%\.aside\u\0\memory`. `aside usage --json` returns `{ plan: { slug, name, status }, weekly: { remainingPercent, usedPercent, resetsAt }, addOnCredits }`.
