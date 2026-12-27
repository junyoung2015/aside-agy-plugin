# aside-agy-plugin

English | [한국어](./README.ko.md)

Cross-platform skill and plugin for driving your signed-in **Aside Browser** (`aside mcp` + `aside` CLI) from **Antigravity** (App & `agy`), **Claude Code**, and **Codex** on **macOS**, **Linux**, and **Windows**.

## Why this instead of Aside's built-in skill?

Aside's **Settings > Developers > Skill & MCP (`Aside Skills`)** installs a minimal `aside-browser` stub. Here is what this repo adds:

| Area | Default Aside (`aside-browser` + `aside guide`) | `aside-agy-plugin` (`/aside`) |
| :--- | :--- | :--- |
| **Antigravity** | `aside skills install --target antigravity` installs only the minimal `aside-browser` stub (`~/.gemini/config/skills/aside-browser`), which still hardcodes `install.sh \| bash` on Windows | Native plugin (`agy plugin install`) + global `~/.gemini/config/mcp_config.json` (`timeoutSeconds: 600`), Windows `install.ps1` handling, zero-copy builtin catalog, external MCP guardrails, and multi-harness `doctor` sync |
| **Windows** | `aside-browser/SKILL.md` hardcodes `install.sh \| bash`; no MCP setup | Node MCP launcher (avoids WindowsApps `python3`/`bash` aliases & stale GUI `PATH`), `install.ps1` file-download steps, PowerShell scripts, NTFS Junctions |
| **`exec` vs `repl`** | Defaults to `aside exec` even for mutations; no quota fallback | Strict split: read-only `exec` (+ read-only `repl` quota fallback) vs persistent signed-in MCP `repl` |
| **Built-in skills** | `aside skills list` exposes **9** skills | Zero-copy `references/builtin` link + catalog routes **42** (**19** Tier 1 globals — 17 cross-platform, 2 macOS-only — **16** site playbooks, **6** autofill guides, `communication`) |
| **MCP guardrails** | No external-MCP allowlist/blocklist | Documents supported subsets (`passwordManager`, `chrome.*`) and blocks **13** internal/unsafe `SKILL.md` entries (+ `externalPasswordManagers`) |
| **Sync & repair** | Per-agent stubs; `aside update -y` overwrites them | Single `~/.agents/skills/aside` hub across 3 harnesses + `doctor` script (archives stubs, verifies links/MCP, runs live JSON-RPC probe) |

## How it runs

- Your agent plans and edits locally; Aside executes inside your signed-in browser.
- **`exec`**: simple read-only lookups (falls back to read-only `repl` on quota/provider errors).
- **MCP `repl`**: persistent UI actions, forms, tabs, 2FA/passkey handoff, secrets (`secret()`), vault autofill (**Touch ID / Windows Hello**), and site APIs.

## Prerequisites

Install and sign in to Aside CLI first (**macOS / Linux:** `curl -fsSL https://releases.aside.com/install.sh | bash && aside update -y && aside login && aside account status`).

**Windows (PowerShell 5.1+):** download `install.ps1` to a file and run it — **do not use `irm | iex`** (`install.ps1` requires `$PSCommandPath`).
<details>
<summary>Windows PowerShell install commands</summary>

```powershell
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$tmp = Join-Path ([IO.Path]::GetTempPath()) "aside-install-$([guid]::NewGuid().ToString('N')).ps1"
try {
  Invoke-WebRequest -UseBasicParsing -Uri 'https://releases.aside.com/install.ps1' -OutFile $tmp
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tmp
} finally {
  Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
}
$asideBin = Join-Path $env:LOCALAPPDATA 'Aside\CLI\current\aside.exe'
& $asideBin update -y; & $asideBin login; & $asideBin account status
```
Restart already-running GUI apps if `aside` is missing from `PATH`. (`install.cmd` is 404; `install.sh` is macOS/Linux only.)
</details>

## Install

### Option A: Antigravity Plugin (recommended for Antigravity)
```bash
agy plugin install https://github.com/junyoung2015/aside-agy-plugin
```
Local clone: run `agy plugin validate --strict .`, then `agy plugin install .`. Registers `aside_mcp` via `scripts/run-aside-mcp.mjs` (`timeoutSeconds: 600`). Requires **Node.js (v18+)** on `PATH`; if Node comes only from a version manager (`nvm`, `fnm`, `asdf`, `volta`) that your GUI host does not inherit, use **Option B** (registers `aside` directly without Node.js).

### Option B: All 3 Harnesses (Antigravity + Claude Code + Codex)
```bash
# macOS / Linux
git clone https://github.com/junyoung2015/aside-agy-plugin.git "$HOME/.agents/aside-agy-plugin"
"$HOME/.agents/aside-agy-plugin/scripts/install-all-harnesses.sh"
```
```powershell
# Windows (PowerShell)
git clone https://github.com/junyoung2015/aside-agy-plugin.git (Join-Path $env:USERPROFILE '.agents\aside-agy-plugin')
powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $env:USERPROFILE '.agents\aside-agy-plugin\scripts\install-all-harnesses.ps1')
```
Copies `skills/aside` to `~/.agents/skills/aside`, links `references/builtin` and all 3 harnesses (symlinks on macOS/Linux; unprivileged NTFS Junctions on Windows), archives `aside-browser` stubs (plus `skills.json` defense-in-depth), and registers `aside mcp` directly in all 3 harnesses.

### Option C: Skills CLI (`npx skills`)
```bash
npx skills add junyoung2015/aside-agy-plugin -g -y
"$HOME/.agents/skills/aside/scripts/doctor.sh" --install   # macOS / Linux
# Windows: powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $env:USERPROFILE '.agents\skills\aside\scripts\doctor.ps1') -Install
```

## Verify & Update

- **Verify:** `"$HOME/.agents/skills/aside/scripts/doctor.sh"` (macOS/Linux) · `powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $env:USERPROFILE '.agents\skills\aside\scripts\doctor.ps1')` (Windows)
- **After `aside update -y`:** re-run `doctor.sh --install` or `doctor.ps1 -Install` (also accepts `--install`) to archive recreated `aside-browser` stubs across `~/.agents/skills`, `~/.claude/skills`, `~/.gemini/config/skills`, and `~/.codex/skills`.

## Docs

[SKILL.md](./skills/aside/SKILL.md) (workflow & routing) · [cli-and-mcp.md](./skills/aside/references/cli-and-mcp.md) (setup, MCP schemas, secrets) · [builtin-catalog.md](./skills/aside/references/builtin-catalog.md) (Tier 1/2/3 map & OS notes) · [repl-playbook.md](./skills/aside/references/repl-playbook.md) (`repl` patterns)
