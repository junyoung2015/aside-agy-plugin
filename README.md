# Aside Browser Skill & Antigravity Plugin

English | [한국어](./README.ko.md)

Skill and plugin for driving **Aside Browser** (`aside mcp` + `aside` CLI) from **Antigravity** (App and `agy` CLI), **Claude Code**, and **Codex** across **macOS**, **Linux**, and **Windows**. Aside already offers built-in skill installation for Codex, Claude Code, Cursor, OpenCode, and other agents under **Settings > Developers > Skill & MCP (`Aside Skills`)**, so this repo adds **Antigravity** support and refines the default skill's lookup and workflow.

- **Role division**: Your coding agent leads planning, synthesis, and local edits; Aside executes inside your real signed-in Aside Browser.
- **Mode routing**:
  - `exec` for simple read-only lookups & page summaries (with automatic read-only `repl` fallback if upstream quota/provider fails).
  - `repl` for direct UI clicks, form inputs, tab reuse (`openOrAttachTab`), `snapshot()` diffs, layout checks (`checkLayout`), user handoff for 2FA and passkeys (`handOff`), secret input without exposing plaintext (`secret()`, `aside secret`), Aside Vault autofill and signup password generation (**Touch ID / Windows Hello**), multi-account sub-profiles, downloads and PDFs, `chrome.*` MV3 APIs, `aside.settings`, macOS-only `imessage`/`kakaotalk`, and 30+ built-in site skills (`gmail`, `slack`, `notion`, `googleDocs`, `googleSheets`, `twitter`, `youtube`, `amazon`, `coupang`, `jira`, `linear`, etc.).

## Prerequisites

Install and sign in to Aside CLI first:

**macOS / Linux:**
```bash
curl -fsSL https://releases.aside.com/install.sh | bash
aside update -y
aside login
aside account status
```

**Windows (PowerShell 5.1+):**
```powershell
# Download the signed installer to a file first — do NOT use `irm | iex`
# (install.ps1 requires $PSCommandPath and rejects piped execution).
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
> Restart already-running GUI apps if `aside` is not yet visible on `PATH` after installing. Note that `https://releases.aside.com/install.cmd` is 404, and `install.sh` supports macOS and Linux only.

## Installation

### Option A: Antigravity-Only 1-Line Plugin Install (Recommended for Antigravity)

```bash
agy plugin install https://github.com/junyoung2015/aside-agy-plugin
```

Or validate/install a cloned local copy:

```bash
agy plugin validate --strict .
agy plugin install .
```

The plugin bundles `/aside` (`skills/aside/`) and registers the `aside_mcp` stdio server via a single cross-platform Node launcher (`"command": "node"`, `"args": ["${PLUGIN_ROOT}/scripts/run-aside-mcp.mjs"]`, `"timeoutSeconds": 600`), automatically resolving `aside` across `ASIDE_BIN`, `PATH`/`PATHEXT`, Windows (`%ASIDE_CLI_INSTALL_DIR%\current\aside.exe`, `%LOCALAPPDATA%\Aside\CLI\current\aside.exe`, `%USERPROFILE%\.local\bin\aside.exe`), and macOS/Linux (`$HOME/.local/bin/aside`, `/opt/homebrew/bin/aside`, `/usr/local/bin/aside`).

> **Prerequisite:** Option A requires **Node.js (v18+)** on `PATH`. If Node.js is installed only via a shell version manager (`nvm`, `fnm`, `asdf`, `volta`) and your GUI host does not inherit login-shell `PATH`, use **Option B** (`install-all-harnesses.sh` / `install-all-harnesses.ps1`), which registers the `aside` binary directly without Node.js.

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

This copies `skills/aside` into `$HOME/.agents/skills/aside` (`%USERPROFILE%\.agents\skills\aside`) and runs `doctor.sh --install` (macOS/Linux) or `doctor.ps1 -Install` (Windows), which:
1. Creates the zero-copy `references/builtin` **symlink** (macOS/Linux) or **absolute-path NTFS Directory Junction** (Windows, no Admin/Developer Mode required) to your active Aside account's `skills/builtin`.
2. Links `$HOME/.gemini/config/skills/aside`, `$HOME/.claude/skills/aside`, and `$HOME/.codex/skills/aside` (`%USERPROFILE%\...` on Windows) to the canonical skill using symlinks on macOS/Linux or NTFS Directory Junctions on Windows.
3. Archives conflicting `aside-browser` stubs to `~/.aside/cli/aside-browser-stub.bak` (`%USERPROFILE%\.aside\cli\aside-browser-stub.bak`) as the primary defense and adds `"aside-browser"` to `skills.json` exclusions as defense-in-depth.
4. Registers `aside mcp` globally in Antigravity (`~/.gemini/config/mcp_config.json`), Claude Code (`claude mcp add -s user`), and Codex (`codex mcp add`).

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

## Verify Setup

**macOS / Linux:**
```bash
"$HOME/.agents/skills/aside/scripts/doctor.sh"
```

**Windows (PowerShell):**
```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $env:USERPROFILE '.agents\skills\aside\scripts\doctor.ps1')
```

After running `aside update -y`, re-run `"$HOME/.agents/skills/aside/scripts/doctor.sh" --install` (macOS/Linux) or `doctor.ps1 -Install` (Windows; also accepts `--install`) to archive recreated `aside-browser` skill folders automatically.
