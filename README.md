# Aside Browser Skill & Antigravity Plugin

English | [한국어](./README.ko.md)

Skill and plugin for driving **Aside Browser** (`aside mcp` + `aside` CLI) from **Antigravity** (App and `agy` CLI), **Claude Code**, and **Codex**. Aside already offers built-in skill installation for Codex, Claude Code, Cursor, OpenCode, and other agents under **Settings > Developers > Skill & MCP (`Aside Skills`)**, so this repo adds **Antigravity** support and refines the default skill's lookup and workflow.

- **Role division**: Your coding agent leads planning, synthesis, and local edits; Aside executes inside your real signed-in Aside Browser.
- **Mode routing**:
  - `exec` for simple read-only lookups & page summaries (with automatic read-only `repl` fallback if upstream quota/provider fails).
  - `repl` for direct UI clicks, form inputs, tab reuse (`openOrAttachTab`), `snapshot()` diffs, layout checks (`checkLayout`), user handoff for 2FA and passkeys (`handOff`), secret input without exposing plaintext (`secret()`, `aside secret`), Aside Vault autofill and signup password generation, multi-account sub-profiles, downloads and PDFs, `chrome.*` MV3 APIs, `aside.settings`, macOS `imessage`/`kakaotalk`, and 30+ built-in site skills (`gmail`, `slack`, `notion`, `googleDocs`, `googleSheets`, `twitter`, `youtube`, `amazon`, `coupang`, `jira`, `linear`, etc.).

## Prerequisites (Target macOS)

Install and sign in to Aside CLI first:

```bash
curl -fsSL https://releases.aside.com/install.sh | bash
aside update -y
aside login
aside account status
```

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

The plugin bundles `/aside` (`skills/aside/`) and registers the `aside_mcp` stdio server via `${PLUGIN_ROOT}/scripts/run-aside-mcp.sh` (automatically resolving `aside` across `$HOME/.local/bin/aside`, `/opt/homebrew/bin/aside`, and `/usr/local/bin/aside`).

### Option B: All Harnesses on This Mac (`Antigravity` + `Claude Code` + `Codex`)

```bash
git clone https://github.com/junyoung2015/aside-agy-plugin.git "$HOME/.agents/aside-agy-plugin"
"$HOME/.agents/aside-agy-plugin/scripts/install-all-harnesses.sh"
```

This copies `skills/aside` into `$HOME/.agents/skills/aside` and runs `doctor.sh --install`, which:
1. Creates the zero-copy `references/builtin` symlink to your active Aside account's `skills/builtin`.
2. Symlinks `$HOME/.gemini/config/skills/aside`, `$HOME/.claude/skills/aside`, and `$HOME/.codex/skills/aside` to the canonical skill.
3. Archives conflicting `aside-browser` stubs and adds `"aside-browser"` to `$HOME/.gemini/config/skills.json` exclusions.
4. Registers `aside mcp` globally in Antigravity (`~/.gemini/config/mcp_config.json`), Claude Code (`claude mcp add -s user`), and Codex (`codex mcp add`).

### Option C: Skills CLI (`npx skills`)

```bash
npx skills add junyoung2015/aside-agy-plugin -g -y
"$HOME/.agents/skills/aside/scripts/doctor.sh" --install
```

## Verify Setup

```bash
"$HOME/.agents/skills/aside/scripts/doctor.sh"
```

After running `aside update -y`, re-run `"$HOME/.agents/skills/aside/scripts/doctor.sh" --install` to archive recreated `aside-browser` skill folders automatically.
