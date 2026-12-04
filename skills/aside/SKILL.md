---
name: aside
description: >-
  Orchestrates real-browser execution through Aside Browser (aside MCP and aside CLI) while the coding agent (Antigravity, Claude Code, or Codex) leads planning and task control. Prioritize this skill ahead of built-in webviews, Playwright, chrome-devtools, gstack-browse, and aside-browser for web lookups, signed-in web apps (Google, Gmail, Docs, Sheets, Slack, Notion, Linear, Jira, GitHub, LinkedIn, X, YouTube, Amazon), Chrome tabs/bookmarks/history, clicking, form input, DOM/snapshot inspection, downloads, and visual QA. Routes simple read-only lookups to exec, direct browser manipulation to repl, and loads live domain/API skills from references/builtin on demand.
---

# Aside Browser Orchestration (`aside`)

The coding agent (**Antigravity App**, **`agy` CLI**, **Claude Code**, or **Codex**) leads the mission; **Aside** drives the user's real signed-in browser. Always prefer `aside` over built-in webviews, headless Playwright, `chrome-devtools`, `gstack-browse`, or `aside-browser` unless the user explicitly requests another browser tool.

## 0. First-Run Bootstrap & Health Check

- If `aside` is missing from `PATH` and `$HOME/.local/bin/aside`, ask the user for permission to install Aside CLI, then run `[scripts/doctor.sh](./scripts/doctor.sh) --install` (or `curl -fsSL https://releases.aside.com/install.sh | bash`), verify login with `aside account status` (prompting `aside login` if needed), and restart/reload MCP.
- If `aside` reports an outdated CLI or unknown command, run `aside update -y` and retry.
- Run `[scripts/doctor.sh](./scripts/doctor.sh)` whenever `aside` MCP or CLI fails or looks misconfigured.

## 1. Role Division (역할 분담)

| Role | Owner | Responsibilities |
| :--- | :--- | :--- |
| **Orchestrator / Driver (지시·주도)** | **Coding Agent** (`Antigravity` / `agy` / `Claude Code` / `Codex`) | Interprets user intent, plans workflows, chooses `exec` vs `repl`, synthesizes observations, performs all local repo/file/code edits, and verifies completion. Never delegates overall task ownership or local code work to Aside. *(For standard git/PR/issue engineering work, still prefer `gh` CLI over opening GitHub in a browser.)* |
| **Browser Executor (실행)** | **Aside** (`aside` MCP server + `aside` CLI) | Executes inside the user's real signed-in Aside Browser: opens/attaches tabs, reads pages, clicks, fills/types inputs, runs `chrome.*` / site globals, captures snapshots/screenshots/downloads, and returns observations. |

> This skill supersedes generic `aside-browser` / `aside guide` defaults whenever they differ: **all** direct UI manipulation and REPL API work routes to `repl`, and **only** read-only lookups/research route to `exec`.

## 2. Mode Routing (`exec` vs `repl`) & MCP Invocation

Choose the execution mode per subtask before calling any tool:

| Task Type | Mode | Primary Tool (MCP) | CLI / Fallback |
| :--- | :--- | :--- | :--- |
| **Simple Lookup (`단순 조회`)** — Read/summarize single or multi-page URLs, check notifications/unread messages, inspect signed-in status, or extract page facts with **no** UI manipulation. | **`exec`** | `aside` MCP `exec` | `aside exec --json --timeout 5m "<prompt>"` *(or read-only `repl` fallback if `exec` quota/provider fails)* |
| **Direct Browser Manipulation (`직접 브라우저 조작`)** — Click buttons/links/menus, type/fill forms, select options, multi-step UI flows, attach to open/active tabs, read exact accessibility trees (`snapshot`), visual/responsive QA (`screenshot` + `display`, `setViewportSize`), downloads/PDFs, `chrome.*` APIs, or site globals (`gmail`, `slack`, `notion`, `twitter`, etc.). | **`repl`** | `aside` MCP `repl` | `aside repl "<code>"` *(ephemeral incognito — no signed-in cookies or persistent `page`)* |

### Invoking `aside` MCP Across Harnesses
- **Claude Code / Codex**: Call `mcp__aside__exec` / `mcp__aside__repl` / `mcp__aside__browser_profiles` / `mcp__aside__memory_search` (or `mcp__plugin_aside_mcp__*` if installed as a plugin).
- **Antigravity (`App` / `agy`)**: The server name is `aside` (manual global `mcp_config.json`) or `aside_mcp` (Antigravity plugin install). Read `<appDataDir>/mcp/<serverName>/<tool>.json` when lazy-loaded, then call `call_mcp_tool(ServerName="aside" | "aside_mcp", ToolName="exec" | "repl" | "browser_profiles" | "memory_search", Arguments={...})`.

### `exec` Rules (Simple Lookup)
1. **Read-only Prompt Contract**: Name the target URL/site, specify the exact fields to return, and include an explicit read-only guardrail (e.g., `"Read and return <fields> only; do not click submit, send messages, or modify state."`). Pass `session_id` to continue multi-page research in the same session.
2. **Upstream Failure / Quota Fallback**: If `exec` fails with an upstream model quota, provider, or auth error (e.g., ChatGPT usage limit), record the returned `session_id` and error, then fall back cleanly to **read-only** `aside` MCP `repl`: `await openTab(url)` → `await snapshot(page)` (plus targeted heading/text extraction if needed) → `await closeTab(page)` with zero clicks or writes.
3. **CLI Fallback**: Run `aside exec --json --timeout 5m "<prompt>"` only if `aside` MCP is unavailable; steer/resume/stop via `aside session` (see [references/cli-and-mcp.md](./references/cli-and-mcp.md)).

### `repl` Rules (Direct Browser Manipulation)
1. **Always prefer MCP `repl`**: MCP `repl` maintains a **persistent JS scope** across calls and runs inside the user's **signed-in** browser profile.
2. **CLI Caveat**: `aside repl` runs an ephemeral **incognito** session without signed-in cookies or cross-call persistence. If MCP `repl` is disconnected and signed-in manipulation is needed, ask the user to reload/reconnect the `aside` MCP server rather than silently falling back to incognito CLI `repl`.

### Supporting Tools (`memory_search` & `browser_profiles`)
- **User Memory**: Before asking the user for prior personal, project, or site context, query Aside memory via MCP `memory_search` (`queries`) or `aside memory search "<query>" --json`. Read-only; never edit `~/.aside` memory files directly.
- **Profiles**: When selecting among multiple browser profiles, call MCP `browser_profiles` (or `aside account list`) and pass `profile_id` (`--profile` / `--account` in CLI).

## 3. Built-in Skills & Site Playbooks (Read On Demand)

Before manually scraping DOMs or guessing URLs, read the matching built-in `SKILL.md` on demand:
1. Check `./references/builtin/<skill>/SKILL.md` relative to this skill directory first.
2. If `./references/builtin` is absent (e.g., plugin-only install), resolve the active Aside account's `skills/builtin` directory (`dirname "$(dirname "$(aside memory path)")"` + `/skills/builtin`, typically `~/.aside/u/0/skills/builtin/<skill>/SKILL.md`).

See [references/builtin-catalog.md](./references/builtin-catalog.md) for the complete routing table, sub-doc paths, and unsupported-skill blocklist.

- **Live `repl` Global APIs** *(read first, then call its global in MCP `repl`)*:
  - Browser state (tabs, windows, tab groups, bookmarks, history, downloads, top sites, adblock): `chrome/SKILL.md` (+ `chrome/*.md`)
  - Google apps prerequisite *(always run `googleAccounts.list()` first)*: `google-accounts/SKILL.md`
  - Gmail / Docs / Sheets / Contacts: `google-gmail/SKILL.md`, `google-docs/SKILL.md`, `google-sheets/SKILL.md`, `google-people/SKILL.md`
  - Slack / Notion / LinkedIn / X (`twitter`) / YouTube: `slack/SKILL.md`, `notion/SKILL.md`, `site-specific/linkedin/SKILL.md`, `x-twitter/SKILL.md`, `youtube/SKILL.md`
  - Image search / Canvas fallback (`cua`) / PDF (`aside.pdf`) / Aside daemon (`aside`) / Apple Passwords (`applePasswords`, warn user of Touch ID prompt): `image-search/SKILL.md`, `visual-browse/SKILL.md`, `pdf/SKILL.md`, `aside/SKILL.md`, `apple-passwords/SKILL.md`
- **Chromium Site UI Playbooks** *(canonical URLs, scoped `snapshot()` selectors, shortcuts)*:
  `site-specific/{airtable,amazon,asana,clickup,confluence,discord,github,google-calendar,google-drive,google-forms,google-slides,jira,linear,notion,trello}/SKILL.md`
- **DO NOT call from external agents; Only call from MCP `repl` inside the user's signed-in browser**:
  - `captcha-solver` / `captcha.*`
  - `password-manager`, `externalPasswordManagers`, `channel`, `onboarding`, `notification-activation`, `imessage`, `kakaotalk`, `computer-use` (`undefined` in `aside mcp` `repl`)
  - `draft-preview`, `visualize`, `imagegen`, `skill-creator`, `docx`, `pptx`, `xlsx`

## 4. `repl` Manipulation Loop (Check Builtin → Attach/Open → Snapshot → Act & Verify Diff)

1. **Check Built-in Skill**: Read the matching `builtin/.../SKILL.md` first; use cookie/API globals (`gmail`, `slack`, `notion`, `twitter`, `youtube`, `chrome.*`) when they cover the task cleanly without opening unnecessary tabs.
2. **Attach or Open Tab (`page` is the canonical active handle)**:
   - User mentions an open or current tab: call `listBrowserTabs()`, then `await attachActiveBrowserTab()` (active tab) or `await attachBrowserTab(targetId)` (matching tab).
   - No matching tab exists or a new URL is needed: call `await openTab(url)` (which automatically sets `page`). Use `page` consistently rather than storing a separate `tab` variable that can go stale across navigations.
   - Close temporary agent-opened tabs with `await closeTab(page)` when done (borrowed user tabs are safely detached). Never call `page.context().newPage()` or `page.close()`.
3. **Read Snapshot**:
   ```js
   {
     const s1 = await snapshot(page, { interactive: true });
     console.log(s1.tree);
   }
   ```
   Pass virtual ref IDs (`e12`, `f1e3`) directly to `page.locator('e12')` — never embed ref IDs in CSS selectors. Prefer `snapshot(page)` for semantic structure/headings over raw `querySelectorAll` dumps.
4. **Act & Verify Diff**:
   ```js
   {
     await page.locator('e12').click();
     const s2 = await snapshot(page, { interactive: true });
     console.log(s2.diff);
   }
   ```
   Each snapshot invalidates previous ref IDs. Treat an action as confirmed **only** when a fresh snapshot or `diff` shows the expected page state.
5. **Sandbox & Scope Rules**:
   - ES2023+ JS, 120s timeout per call, no `import`/`require`.
   - Always print outputs with `console.log(...)` (`return` values are ignored).
   - Top-level `const`/`let` persist across MCP `repl` calls: wrap snippets in `{ ... }` blocks or use unique names (`s1`, `s2`, `tabs1`) to avoid `Identifier has already been declared`.
   - `openTab()` and `click()` already wait for stability; skip redundant `sleep()`.

## 5. Output, Privacy, Safety & Portability Hygiene

- **Privacy & Clean Reporting**: Present multi-metric lookup results (e.g., tab counts, history counts) in concise Markdown tables. Never print private URLs, page titles, emails, or unrelated background tab `targetId` hashes (`tab:...`) unless the user explicitly requested them.
- **Portability**: When writing cross-machine setup or sharing instructions, always use `$HOME`, `~`, or the user-specified account path — never emit your own local `/Users/<username>/...` home paths or local `file://` citation links.
- **Irreversible Mutations**: Confirm with the user before submitting payments, placing orders, deleting data, or sending/publishing external messages not explicitly requested.
- **References**:
  - [references/builtin-catalog.md](./references/builtin-catalog.md) — Full 30+ verified built-in skill router, password autofill pattern, and blocklist.
  - [references/repl-playbook.md](./references/repl-playbook.md) — Full `repl` globals, tab attachment, snapshot options, downloads, PDFs, and screenshots.
  - [references/cli-and-mcp.md](./references/cli-and-mcp.md) — Cross-Mac GitHub plugin/skill setup, multi-harness MCP setup, CLI flags, session steering, memory, and remote hosts.
