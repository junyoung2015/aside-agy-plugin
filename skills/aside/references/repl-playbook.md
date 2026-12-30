# Aside `repl` Playbook

Use this reference when executing direct browser manipulation via `aside` MCP `repl` (primary) or `aside repl` CLI (fallback).

## 1. Environment & Persistence Rules

- **Runtime**: ES2023+ JavaScript (`async`/`await`, optional chaining, nullish coalescing) inside a sandboxed Playwright-compatible REPL.
- **Timeout**: 120 seconds per call.
- **No module imports**: `import` and `require` are blocked.
- **Return values**: Always call `console.log(...)`; bare `return` statements and trailing expressions are not returned.
- **Persistent scope (MCP `repl`)**: Top-level `const` and `let` bindings persist across calls in the same MCP session. Wrap one-off blocks in `{ ... }` or use numbered names (`s1`, `s2`, `p1`, `p2`) so re-runs never throw `SyntaxError: Identifier '...' has already been declared`. In long sessions, call `resetRepl()` to clear variables and free memory from earlier calls when the current call ends (`page`, `tabs`, and helpers stay).
- **Working directory & `fs` sandbox**: `pwd` is the isolated REPL session folder under Aside's data dir (`~/.aside/u/<n>/sessions/<id>` or `%USERPROFILE%\.aside\u\<n>\sessions\<id>`), not your local repository cwd. `fs` is async `node:fs/promises` only (no `*Sync` methods) and can access only `pwd` and completed session `download.path()` files — `pwd`/`fs` cannot read repo files directly (copy into `pwd` or inline contents in code). Escape backslashes (`\\`) if constructing Windows paths in JS strings.
- **CLI caveat**: `aside repl "..."` runs in an isolated **incognito** session with no persistence between invocations and no signed-in cookies, `passwordManager`, `aside.settings`, `imessage` *(macOS-only)*, or `kakaotalk` *(macOS-only)*, while still supporting `--secret NAME=SOURCE` and `aside secret set`.

## 2. Available Globals

| Global / API | Purpose |
| :--- | :--- |
| `page` | Canonical Playwright-compatible `Page` in this REPL session (starts unset/neutral unless system notes otherwise). |
| `tabs` | `Page[]` currently attached/opened in this REPL session. |
| `listBrowserTabs()` | List open Aside Browser tabs (`{ targetId, active, title, url }`) without attaching or changing focus. |
| `attachActiveBrowserTab()` | Attach the active tab in the session's browser window and set `page` (no window focus steal). |
| `attachBrowserTab(targetId)` | Attach a specific open tab by `targetId` and set `page`. |
| `getTabByTargetId(targetId)` | Resolve an already-attached `Page` in this REPL session. |
| `openTab(url, options?)` | Open a new background tab, wait until interactive, and update `page` and `tabs`. Pass `{ subProfile?, waitUntil? }` (for example `{ subProfile: name }` for a Sub-profile cookie jar, or `{ waitUntil: 'domcontentloaded' }` on known pages). |
| `openOrAttachTab(url)` | Reuse an open tab matching the canonicalized HTTP(S)/file URL (`URL.parse().href`, e.g., matching with or without trailing slash, including query and fragment) outside Sub-profiles without reloading; otherwise open it in the background. Returns and sets `page`. |
| `focusTab(tab)` | Activate a tab and focus its browser window **only** when the user asks to show it; throws if unconfirmed (`page.bringToFront()` only selects the REPL page). |
| `handOff(tab, { reason })` | Show a tab without reloading for human-only steps (unsaved 2FA/SMS codes, passkeys, **Touch ID / Windows Hello**); follow the printed handoff line. Do not use for clickable buttons or OAuth consent screens. |
| `closeTab(tab)` | Close an agent-opened tab (or safely detach a borrowed user tab) and update `page` and `tabs`. |
| `keepTab(tab)` | Keep an agent-opened tab open for the user after the current turn ends (others close except `page` and kept tabs; lasts one turn). |
| `resetRepl()` | Clear variables and free memory from earlier REPL calls when this call ends (`page`, `tabs`, and helpers stay). |
| `subProfiles` | Multi-account Sub-profile cookie/storage jar manager (`create`, `list`, `note`, `remove`, `current` — `platform: [mac, windows]`; read `sub-profiles/SKILL.md` first). |
| `passwordManager` | Aside Vault in non-incognito sessions — **only 5 methods exposed over `aside mcp`**: `listAccounts()`, `listItemsForPage(page)`, `autofillItem(page, undefined, itemId)`, `fillOneTimeCode(page, undefined, itemId)`, `generatePassword(page, ref, { username, title? })` (**Touch ID / Windows Hello** or device password approval up to 90s; secrets never exposed). Updated `builtin/password-manager/SKILL.md` (12/27) lists 10 internal methods (drops `generatePassword`, omits `listItemsForPage`), and `builtin/password-change/SKILL.md` (12/27) uses `updateItem`, `fillItemField`, and `listItems` — all 8 (`listVaults`, `listItems`, `fillItemField`, `createItem`, `updateItem`, `deleteItem`, `enrollTotpFromPage`, `secretFetch`) are `undefined` over external `aside mcp`. |
| `secret(name)` | Opaque secret handle accepted only by `fill()`, `type()`, and `pressSequentially()`, redacted on readback. Populate via `<cmd> \| aside secret set <name>` (30m RAM only, local host only) or `aside repl --secret NAME=SOURCE`. *(Windows PowerShell 5.1 caveat: avoid bare `\|`; empty & CRLF-only exit `2`, spaces-only / non-empty trailing `\r\n` / UTF-8 BOM exit `0` with trimming/BOM stripping unverified — see [cli-and-mcp.md](./cli-and-mcp.md) §4 for raw UTF-8 no-BOM bytes.)* |
| `snapshot(page, options?)` | Primary page-reading API. Returns `{ tree, refs, diff }`. Do not truncate with `.slice()` (the REPL emits `[system][warning] DO NOT cut a snapshot with slice()`). |
| `checkLayout(page)` | Layout QA check returning horizontal overflow (px), overflowing containers, and empty SVG candidates. Inspect `truncated` (caps at 5,000 elements / 10 results). |
| `page.screenshot(options?)` | Last resort for visual state `snapshot()` cannot show. Always captures **JPEG** (`path`, `fullPage`, `clip`, `timeout`; `type` and `quality` are not supported). Pass to `display()`, which renders at CSS pixels (`page.mouse` / `cua` coordinates, max `2000 px` per side). |
| `locator.screenshot(options?)` | Capture a specific element as **JPEG** (`path`, `timeout`, `margin` default `8`; `type` and `quality` are not supported). |
| `annotatedScreenshot(page)` | Capture a JPEG (`{ base64Image }`) overlaid with bounding boxes and ref IDs. |
| `display(input)` | Render image bytes (`Buffer` / `Uint8Array` / base64 / data URL) to the agent/user. |
| `page.setViewportSize({ width, height })` | Resize viewport for desktop/mobile responsive QA. |
| `page.emulate(device)` | Emulate device viewport/UA/media for responsive QA (`null` restores). |
| `page.emulateMedia(opts)` | Emulate CSS media features such as color scheme or reduced motion (`null` restores). |
| `page.newCDPSession()` | CDP session (`send`, `on`, `detach`) for debug, profiling, or throttling only; always call `detach()`. |
| `await page.console.logs()` | Return console log entries as `{ level, message }[]`. Filter after awaiting (e.g., `(await page.console.logs()).filter(e => e.level === 'error')`). |
| `page.pdf(options?)` | Print page to PDF (`path`, `format`, `margin`, `pageRanges`, `printBackground`). |
| `fetch(url)` | Cookie-bearing HTTP for same-origin or trusted direct-download `GET`/`HEAD` requests. |
| `fs`, `path`, `Buffer`, `pwd`, `sleep(ms)` | Async `node:fs/promises` only (no `*Sync` methods), scoped strictly to `pwd` (`~/.aside/u/<n>/sessions/<id>` or `%USERPROFILE%\.aside\u\<n>\sessions\<id>`) and completed session `download.path()` files, plus `path`, `Buffer`, and sleep helper. |
| `chrome.*` | Whitelisted Chrome MV3 APIs in external `aside mcp` `repl`: `tabs`, `windows`, `tabGroups`, `downloads`, `asideAdblock` (`bookmarks`, `history`, and `topSites` are `undefined` in external `repl` — use read-only `aside` MCP `exec` or `aside history search`). |
| `aside` | `aside.pdf.*` (7 methods), `aside.sessions.*` (11 methods), and (in non-incognito sessions) `aside.settings.*` (3 methods: `getAll`, `get`, `set`) in external `aside mcp` `repl` (`projects`/`routines`/`channels`/`device` are `undefined`). |
| Site-skill globals | `googleAccounts`, `gmail`, `googleDocs`, `googleSheets`, `googlePeople`, `slack`, `notion`, `linkedin`, `twitter`, `youtube`, `imageSearch`, `cua`, plus `imessage` (6 keys) and `kakaotalk` (3 keys) (**macOS-only** in practice — wrapper objects exist on Windows `aside mcp` `repl`, though `builtin/imessage/SKILL.md` is absent on Windows disk/manifest; do not call on Windows). |

## 3. Core Patterns

### A. Inspect & Attach to an Open User Tab
```js
{
  const openTabs = await listBrowserTabs();
  console.log(openTabs.map((t) => ({ targetId: t.targetId, active: t.active, title: t.title, url: t.url })));
}
```
Attach to the active tab or a matching `targetId`, then read its interactive tree:
```js
{
  await attachActiveBrowserTab(); // or await attachBrowserTab('<targetId>')
  const snap = await snapshot(page, { interactive: true });
  console.log(snap.tree);
}
```

### B. Open Tab, Act by Ref ID, and Verify `diff` (Always Use `page`)
```js
{
  await openTab('https://example.com');
  const s1 = await snapshot(page, { interactive: true });
  console.log(s1.tree);
}
```
After inspecting `s1.tree` for the target ref (for example `e12` or `e15`):
```js
{
  await page.locator('e12').fill('search query');
  await page.locator('e15').click();
  const s2 = await snapshot(page, { interactive: true });
  console.log(s2.diff);
}
```
- **Snapshot scoping options**: `snapshot(page, { interactive: true, showHidden: false, ref: 'e31' })` or `{ selector: '[role="dialog"]' }` (CSS selector, not ARIA role bare word). Never truncate snapshots with `.slice()` (triggers `[system][warning] DO NOT cut a snapshot with slice()`).
- **Fast-click pattern**: When no hover is needed and the result is predictable, use `await locator.click({ moveBeforeClick: false, delay: 0, waitAfter: false })` followed by `await page.waitForSelector(newResultSelector)`.
- **Never** mix virtual ref IDs into CSS selectors (use `page.locator('e31')`, not `page.locator('#e31')`).
- **Never** call `page.context().newPage()` or `page.close()`; always use `openTab()` and `closeTab(page)`.

### C. Visual, Layout & Responsive QA
```js
{
  await page.setViewportSize({ width: 390, height: 844 });
  console.log(await checkLayout(page)); // check overflow px, containers, empty SVGs, and `truncated`
  const shot = await page.screenshot({ fullPage: false });
  display(shot);
}
```
CLI `aside repl` prints a marker only for `display()` images; to extract an image, add `--json` and decode the base64 payload from `run.content[].data` to a file.
For ref-box debugging:
```js
{
  const ann = await annotatedScreenshot(page);
  display(ann.base64Image);
}
```

### D. Downloads & PDFs
- **Button / POST / Blob downloads**:
  ```js
  {
    const downloadPromise = page.waitForEvent('download');
    await page.locator('e24').click();
    const download = await downloadPromise;
    const downloadPath = await download.path();
    console.log({
      filename: download.suggestedFilename(),
      downloadPath,
      size: (await fs.stat(downloadPath)).size,
    });
  }
  ```
  `fs` cannot browse `~/Downloads` (`%USERPROFILE%\Downloads`) or paths outside `pwd`, so verify `downloadPath` (or call `download.saveAs('./artifacts/name.ext')`) inside the REPL session.
- **Same-origin direct download via `fetch()`**:
  ```js
  {
    const href = new URL('/export.csv', page.url()).href;
    const res = await fetch(href);
    if (!res.ok) throw new Error(`download failed: ${res.status}`);
    await fs.mkdir('./artifacts', { recursive: true });
    await fs.writeFile('./artifacts/export.csv', Buffer.from(await res.arrayBuffer()));
    console.log({ status: res.status, type: res.headers.get('content-type') });
  }
  ```
- **Print to PDF**: Save PDFs under `pwd` (for example `await fs.mkdir('./artifacts', { recursive: true }); await page.pdf({ path: './artifacts/page.pdf', format: 'A4', printBackground: true })`). Writes outside `pwd` fail inside the REPL sandbox.
- **`./artifacts/` session lifetime**: `./artifacts/` lives inside the REPL session folder (`pwd`), which Aside deletes when the REPL session closes. A one-shot `aside repl "..."` closes immediately on return (so extract and verify what you need in the same call); in MCP `repl` or interactive `aside repl`, copy needed artifacts out with local tools before closing the session.

### E. Forms, Aside Vault, Unseen Secrets, Handoff & Cleanup
- On login, checkout, signup, or TOTP 2FA pages in non-incognito MCP `repl`, check Aside Vault first using the **5-method external MCP subset** (user approves each fill on their device — **Touch ID / Windows Hello** or device password — up to 90s):
  ```js
  {
    const items = await passwordManager.listItemsForPage(page);
    console.log(items); // metadata only (itemId, title, username, category, hasTotp) — never secrets
  }
  ```
  After confirming the matching `itemId` (or generating and saving a signup password into Aside Vault):
  ```js
  {
    await passwordManager.autofillItem(page, undefined, '<itemId>');
    // If a TOTP code prompt appears and item.hasTotp is true:
    // await passwordManager.fillOneTimeCode(page, undefined, '<itemId>');
    // On a signup form, generate & save a new password into Aside Vault:
    // await passwordManager.generatePassword(page, 'e14', { username: 'me@example.com', title: 'Example' });
    const sAfter = await snapshot(page, { interactive: true });
    console.log(sAfter.diff);
  }
  ```
  Stick strictly to those 5 methods over `aside mcp` (`builtin/password-manager/SKILL.md` 12/27 drops `generatePassword` and omits `listItemsForPage`, and `builtin/password-change/SKILL.md` 12/27 uses `updateItem`, `fillItemField`, and `listItems`; all 8 non-exposed methods — `listVaults`, `listItems`, `fillItemField`, `createItem`, `updateItem`, `deleteItem`, `enrollTotpFromPage`, `secretFetch` — are `undefined` over external `aside mcp`). For external password manager extensions (1Password, Bitwarden, etc.), focus the input field and check the browser autofill UI (`externalPasswordManagers` is `undefined`).
- **Unseen secrets**: When the user pipes a credential via `<cmd> | aside secret set pw` (30m RAM, local host only) or `aside repl --secret pw=-`, type it without exposing the value in code or output *(on Windows PowerShell 5.1, avoid bare `|` because default `$OutputEncoding` is `us-ascii`, `[Text.Encoding]::UTF8` adds a BOM, and pipelines append `\r\n`; empty & CRLF-only exit `2`, while spaces-only / non-empty trailing `\r\n` / UTF-8 BOM exit `0` with trimming/BOM stripping unverified — use the `.NET ProcessStartInfo` raw UTF-8 no-BOM snippet in [cli-and-mcp.md](./cli-and-mcp.md) §4)*:
  ```js
  {
    await page.locator('e12').fill(secret('pw'));
  }
  ```
- **Human-only steps (`handOff`)**: For unsaved 2FA/SMS codes, passkeys, or **Touch ID / Windows Hello** steps that only the user can complete, show the tab without reloading and pause for their reply (do not use for clickable buttons or OAuth consent):
  ```js
  {
    await handOff(page, { reason: 'Complete passkey or 2FA step' });
  }
  ```
  Follow the printed handoff line, then re-run `snapshot(page, { interactive: true })` once the user replies.
- Close temporary tabs created by the agent (in multi-tab flows, bind `const ownedTab = await openTab(url)` and pass `ownedTab` to `await closeTab(ownedTab)` so a concurrent `openTab()` never redirects `page`; never report unrelated background `targetId` hashes), or call `keepTab(ownedTab)` when leaving an opened result, filled form, or cart tab for the user to inspect after the turn ends:
  ```js
  {
    if (page) await closeTab(page); // or closeTab(ownedTab) / keepTab(ownedTab) in multi-tab flows
  }
  ```

## 4. Built-in Aside Site Skills (Zero-Copy Router)

See [builtin-catalog.md](./builtin-catalog.md) for the single-source built-in skill router (Tier 1 live globals including `chrome.*`, `passwordManager`, `subProfiles`, Google/Slack/Notion/X/YouTube/LinkedIn APIs, `aside.pdf`, `aside.sessions`, `aside.settings`, `imessage` *(macOS-only)*, `kakaotalk` *(macOS-only)*, `cua`; Tier 2 Chromium site playbooks; and the Tier 3 blocklist).

Quick CLI lookup remains available if needed:
```bash
aside skills list
aside skills show <name>
```
However, reading `./references/builtin/<skill>/SKILL.md` (or the active Aside account's `skills/builtin/<skill>/SKILL.md`) directly covers **all** Tier 1 and Tier 2 built-in skills, including the ones `aside skills list` omits.
