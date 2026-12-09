# Aside `repl` Playbook

Use this reference when executing direct browser manipulation via `aside` MCP `repl` (primary) or `aside repl` CLI (fallback).

## 1. Environment & Persistence Rules

- **Runtime**: ES2023+ JavaScript (`async`/`await`, optional chaining, nullish coalescing) inside a sandboxed Playwright-compatible REPL.
- **Timeout**: 120 seconds per call.
- **No module imports**: `import` and `require` are blocked.
- **Return values**: Always call `console.log(...)`; bare `return` statements and trailing expressions are not returned.
- **Persistent scope (MCP `repl`)**: Top-level `const` and `let` bindings persist across calls in the same MCP session. Wrap one-off blocks in `{ ... }` or use numbered names (`s1`, `s2`, `p1`, `p2`) so re-runs never throw `SyntaxError: Identifier '...' has already been declared`. In long sessions, call `resetRepl()` to clear variables and free memory from earlier calls when the current call ends (`page`, `tabs`, and helpers stay).
- **CLI caveat**: `aside repl "..."` runs in an isolated **incognito** session with no persistence between invocations.

## 2. Available Globals

| Global / API | Purpose |
| :--- | :--- |
| `page` | Canonical Playwright-compatible `Page` in this REPL session (starts unset/neutral unless system notes otherwise). |
| `tabs` | `Page[]` currently attached/opened in this REPL session. |
| `listBrowserTabs()` | List open Aside Browser tabs (`{ targetId, active, title, url }`) without attaching or changing focus. |
| `attachActiveBrowserTab()` | Attach the active tab in the session's browser window and set `page` (no window focus steal). |
| `attachBrowserTab(targetId)` | Attach a specific open tab by `targetId` and set `page`. |
| `getTabByTargetId(targetId)` | Resolve an already-attached `Page` in this REPL session. |
| `openTab(url, options?)` | Open a new background tab, wait until interactive, and update `page` and `tabs`. Pass `{ subProfile: name }` to open inside a named Sub-profile cookie jar. |
| `closeTab(tab)` | Close an agent-opened tab (or safely detach a borrowed user tab) and update `page` and `tabs`. |
| `keepTab(tab)` | Keep an agent-opened tab open for the user after the current turn ends (others close except `page` and kept tabs; lasts one turn). |
| `resetRepl()` | Clear variables and free memory from earlier REPL calls when this call ends (`page`, `tabs`, and helpers stay). |
| `subProfiles` | Multi-account Sub-profile cookie/storage jar manager (`create`, `list`, `note`, `remove`, `current` — read `sub-profiles/SKILL.md` first). |
| `passwordManager` | Aside Vault in non-incognito sessions — **only 4 methods exposed over `aside mcp`**: `listAccounts()`, `listItemsForPage(page)`, `autofillItem(page, undefined, itemId)`, `fillOneTimeCode(page, undefined, itemId)` (device-approved up to 90s; secrets never exposed; all other methods in `builtin/password-manager/SKILL.md` are internal-only). |
| `snapshot(page, options?)` | Primary page-reading API. Returns `{ tree, diff }`. |
| `page.screenshot(options?)` | Last resort for visual state `snapshot()` cannot show. Always captures **JPEG** (`path`, `fullPage`, `clip`, `timeout`; `type` and `quality` are not supported). Pass to `display()`, which renders at CSS pixels (`page.mouse` / `cua` coordinates, max `2000 px` per side). |
| `locator.screenshot(options?)` | Capture a specific element as **JPEG** (`path`, `timeout`, `margin` default `8`; `type` and `quality` are not supported). |
| `annotatedScreenshot(page)` | Capture a JPEG (`{ base64Image }`) overlaid with bounding boxes and ref IDs. |
| `display(input)` | Render image bytes (`Buffer` / `Uint8Array` / base64 / data URL) to the agent/user. |
| `page.setViewportSize({ width, height })` | Resize viewport for desktop/mobile responsive QA. |
| `page.pdf(options?)` | Print page to PDF (`path`, `format`, `margin`, `pageRanges`, `printBackground`). |
| `fetch(url)` | Cookie-bearing HTTP for same-origin or trusted direct-download `GET`/`HEAD` requests. |
| `fs`, `path`, `Buffer`, `pwd`, `sleep(ms)` | Node `fs/promises`, `path`, `Buffer`, working directory, and sleep helper. |
| `chrome.*` | Whitelisted Chrome MV3 APIs in external `aside mcp` `repl`: `tabs`, `windows`, `tabGroups`, `downloads`, `asideAdblock` (`bookmarks`, `history`, and `topSites` are `undefined` in external `repl` — use read-only `aside` MCP `exec` or `aside history search`). |
| `aside` | `aside.pdf.*` and `aside.sessions.*` in external `aside mcp` `repl`. |
| Site-skill globals | `googleAccounts`, `gmail`, `googleDocs`, `googleSheets`, `googlePeople`, `slack`, `notion`, `linkedin`, `twitter`, `youtube`, `imageSearch`, `cua`. |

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
- **Snapshot scoping options**: `snapshot(page, { interactive: true, showHidden: false, ref: 'e31' })` or `{ selector: '[role="dialog"]' }` (CSS selector, not ARIA role bare word).
- **Never** mix virtual ref IDs into CSS selectors (use `page.locator('e31')`, not `page.locator('#e31')`).
- **Never** call `page.context().newPage()` or `page.close()`; always use `openTab()` and `closeTab(page)`.

### C. Visual & Responsive QA
```js
{
  await page.setViewportSize({ width: 390, height: 844 });
  const shot = await page.screenshot({ fullPage: false });
  display(shot);
}
```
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
  `fs` cannot browse `~/Downloads`, so verify `downloadPath` (or call `download.saveAs('<artifactDir>/name.ext')`) inside the REPL session.
- **Same-origin direct download via `fetch()`**:
  ```js
  {
    const href = new URL('/export.csv', page.url()).href;
    const res = await fetch(href);
    if (!res.ok) throw new Error(`download failed: ${res.status}`);
    await fs.writeFile('/tmp/export.csv', Buffer.from(await res.arrayBuffer()));
    console.log({ status: res.status, type: res.headers.get('content-type') });
  }
  ```
- **Print to PDF**: Save user-facing PDFs to an absolute artifact path (`await page.pdf({ path: '/absolute/path/page.pdf', format: 'A4', printBackground: true })`).

### E. Forms, Aside Vault Autofill & Cleanup
- On login, checkout, or TOTP 2FA pages in non-incognito MCP `repl`, check Aside Vault first using the **4-method external MCP subset** (user approves each fill on their device, up to 90s):
  ```js
  {
    const items = await passwordManager.listItemsForPage(page);
    console.log(items); // metadata only (itemId, title, username, category, hasTotp) — never secrets
  }
  ```
  After confirming the matching `itemId`:
  ```js
  {
    await passwordManager.autofillItem(page, undefined, '<itemId>');
    // If a TOTP code prompt appears and item.hasTotp is true:
    // await passwordManager.fillOneTimeCode(page, undefined, '<itemId>');
    const sAfter = await snapshot(page, { interactive: true });
    console.log(sAfter.diff);
  }
  ```
  Stick strictly to those 4 methods over `aside mcp` (all vault-mutation, TOTP-enrollment, and cross-site search methods in `builtin/password-manager/SKILL.md` are internal-only). For external password manager extensions (1Password, Bitwarden, etc.), focus the input field and check the browser autofill UI (`externalPasswordManagers` is `undefined`).
- Close temporary tabs created by the agent (in multi-tab flows, bind `const ownedTab = await openTab(url)` and pass `ownedTab` to `await closeTab(ownedTab)` so a concurrent `openTab()` never redirects `page`; never report unrelated background `targetId` hashes), or call `keepTab(ownedTab)` when leaving an opened result, filled form, or cart tab for the user to inspect after the turn ends:
  ```js
  {
    if (page) await closeTab(page); // or closeTab(ownedTab) / keepTab(ownedTab) in multi-tab flows
  }
  ```

## 4. Built-in Aside Site Skills (Zero-Copy Router)

See [builtin-catalog.md](./builtin-catalog.md) for the single-source built-in skill router (Tier 1 live globals including `chrome.*`, `passwordManager`, `subProfiles`, Google/Slack/Notion/X/YouTube/LinkedIn APIs, `aside.pdf`, `aside.sessions`, `cua`; Tier 2 Chromium site playbooks; and the Tier 3 blocklist).

Quick CLI lookup remains available if needed:
```bash
aside skills list
aside skills show <name>
```
However, reading `./references/builtin/<skill>/SKILL.md` (or the active Aside account's `skills/builtin/<skill>/SKILL.md`) directly covers **all** Tier 1 and Tier 2 built-in skills, including the ones `aside skills list` omits.
