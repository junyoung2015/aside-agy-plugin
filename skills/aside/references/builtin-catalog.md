# Aside Built-in Skills Catalog (Zero-Copy Router)

Resolve paths relative to this skill (`./references/builtin/<skill>/SKILL.md`), or fall back to the active Aside account's `skills/builtin` directory:
- **macOS / Linux**: `$(dirname "$(aside memory path)")/skills/builtin` (typically `~/.aside/u/0/skills/builtin/`)
- **Windows (PowerShell)**: `Join-Path (Split-Path -Parent (aside memory path)) 'skills\builtin'` (typically `%USERPROFILE%\.aside\u\0\skills\builtin\`)

Read **only** the matching skill file when a task enters that domain. Never copy these files; Aside's `<account>/skills/.bootstrap-manifest.json` (e.g., `~/.aside/u/0/skills/.bootstrap-manifest.json` or `%USERPROFILE%\.aside\u\0\skills\.bootstrap-manifest.json`, 66 tracked files on Windows using backslash keys) updates them automatically.

---

## Tier 1: Live `repl` Global APIs (19 Verified Skills; 2 macOS-Only)

All globals below are live inside `aside` MCP `repl`. Read the linked `SKILL.md` **before** calling its global.

| Domain / Trigger | File to Read (under `builtin/`) | Live REPL Global | Key Notes |
| :--- | :--- | :--- | :--- |
| **Chrome Browser State (MV3 APIs)** | `chrome/SKILL.md` + sub-docs (`tabs.md`, `windows.md`, `tab-groups.md`, `downloads.md`, `adblock.md`; `bookmarks.md`, `history.md`, `top-sites.md` via `exec`) | `chrome.*` | External `aside mcp` `repl` exposes `chrome.tabs`, `chrome.windows`, `chrome.tabGroups`, `chrome.downloads`, and `chrome.asideAdblock`. `chrome.bookmarks`, `chrome.history`, and `chrome.topSites` are `undefined` in external `repl` — route read-only bookmark/history/top-site queries to `aside` MCP `exec` (or `aside history search`) without scraping local SQLite files. *(Note: `aside mcp` `repl`'s tool description omits `chrome.*`, `cua`, and `imageSearch`.)* |
| **Google Accounts (Prerequisite)** | `google-accounts/SKILL.md` | `googleAccounts` | **Always** call `await googleAccounts.list()` or `.print()` first to resolve `/u/{uid}/` across multiple Google accounts. |
| **Gmail** | `google-gmail/SKILL.md` | `gmail` | Cookie-authenticated inbox, search, threads, drafts, and send (takes `uid` first). |
| **Google Docs** | `google-docs/SKILL.md` | `googleDocs` | Cookie-only `getDocumentText` / `getDocumentHTML` without opening a tab; edits open a Docs tab automatically. Verify pasted HTML `<table>` via `getDocumentHTML(url)`. |
| **Google Sheets** | `google-sheets/SKILL.md` | `googleSheets` | Cookie-only `readCell(url, 'A1')`, `getSpreadsheetInfo`, `readSheet`; `readSheet`/`readSheetRich` read initial HTML chunks (`size` = chunk bounds), so verify large sheets in UI/export. |
| **Google Contacts / People** | `google-people/SKILL.md` | `googlePeople` | `googlePeople.lookup(uid, email)` and `.lookupAll(uid, emails)` without opening a tab. |
| **Slack** | `slack/SKILL.md` | `slack` | `slack.listWorkspaces()` + `slack.getClient(teamId)` returning an authenticated `@slack/web-api` WebClient. |
| **Notion (API)** | `notion/SKILL.md` | `notion` | `notion.listAccounts()` + `notion.getClient(...)` via `token_v2` without opening a tab. |
| **LinkedIn** | `site-specific/linkedin/SKILL.md` | `linkedin` | Voyager-backed `getMe()`, `getProfile()`, `searchPeople()` without opening a tab. |
| **X / Twitter** | `x-twitter/SKILL.md` | `twitter` | Cookie-authenticated `twitter.getMe()`, `getTimeline()`, `search()` *(folder is `x-twitter`, REPL global is `twitter`)*. |
| **YouTube** | `youtube/SKILL.md` | `youtube` | `youtube.search()`, `getMetadata()`, `getTranscript()`, `getComments()` without DOM scraping. |
| **Visual / Coordinate Browsing** | `visual-browse/SKILL.md` | `cua` | Pixel-coordinate fallback **only** for canvas apps (maps, slide/image editors, sliders) where `snapshot()` refs fail; `cua.getVisibleScreenshot()` returns JPEG shown at CSS pixels by `display()`. Cross-platform (`ControlOrMeta` = `Meta` on macOS, `Control` on Windows/Linux). |
| **Google Images Search** | `image-search/SKILL.md` | `imageSearch` | `imageSearch.search(query, { limit })` returning structured image and source metadata JSON. |
| **PDF Processing in REPL** | `pdf/SKILL.md` | `aside.pdf` | `extractText`, `renderPages`, `merge`, `split`, `rotate`, `getFormFields`, `fillFormFields`. Uses relative `./` paths inside REPL `pwd` (escape `\\` if constructing Windows paths in JS). |
| **Aside Sessions & Settings (`aside.sessions`, `aside.settings`)** | `aside/SKILL.md` | `aside.sessions`, `aside.settings` | In external `aside mcp` `repl`, `aside` exposes `aside.pdf.*` (7 methods), `aside.sessions.*` (11 methods), and (non-incognito) `aside.settings.*` (3 methods: `getAll`, `get`, `set`). `aside.device` (`listPendingConnections`, `approveConnection`, added 12/24), `projects`, `routines`, and `channels` remain `undefined` in external MCP `repl`. |
| **Sub-profiles (Multi-Account Isolation)** | `sub-profiles/SKILL.md` | `subProfiles` | `platform: [mac, windows]`. Keep the user's primary signed-in account in normal tabs (`openTab(url)`) and isolate each additional account with `subProfiles.create(name)` + `openTab(url, { subProfile: name })` (home page first, click login link; not for Google/Slack/Notion). External MCP `repl` supports `passwordManager.listItemsForPage(page)` / `autofillItem`, while `passwordManager.listItems` and `secrets` are `undefined`. |
| **Aside Vault (Login, Card, 2FA & Signup)** | `password-manager/SKILL.md` | `passwordManager` | **External MCP 5-method subset only** (non-incognito): `listAccounts()`, `listItemsForPage(page)`, `autofillItem(page, undefined, itemId)`, `fillOneTimeCode(page, undefined, itemId)`, and `generatePassword(page, ref, { username, title? })` (saves to Aside Vault). **12/27 doc divergence:** updated `builtin/password-manager/SKILL.md` documents 10 internal methods, drops `generatePassword`, and omits `listItemsForPage`; external `aside mcp` `repl` still exposes the 5-method subset above, while `listVaults`, `listItems`, `fillItemField`, `createItem`, `updateItem`, `deleteItem`, `enrollTotpFromPage`, and `secretFetch` are all `undefined`. *(Note: `repl`'s tool description omits `listAccounts()` in its 4-method summary bullet.)* Every fill awaits user approval on their device — **Touch ID / Mac password** on macOS, **Windows Hello / Windows password** on Windows (up to 90s); secrets never reach the agent. |
| **iMessage (macOS-only)** | `imessage/SKILL.md` | `imessage` | **macOS-only in practice** — non-incognito macOS `aside mcp` `repl` only (requires Aside Computer Use / Full Disk Access + Automation permission for `send`). On Windows, `builtin/imessage/SKILL.md` is absent from disk and `.bootstrap-manifest.json`, while the `imessage` wrapper object (6 keys) still exists in `aside mcp` `repl` (`typeof === 'object'`) — do not call on Windows (and unavailable in incognito CLI `aside repl`). Read/search/wait for SMS 2FA (`waitForCode()`), send 1 per call. Confirm recipient & message directly with user instead of emitting Aside-UI `imessage-draft` / `imessage-permission` fences. |
| **KakaoTalk (macOS-only, Read-Only)** | `kakaotalk/SKILL.md` | `kakaotalk` | **macOS-only in practice** (`platform: ["mac"]`, `settingsGate: experimental.kakaotalk`; file and 3-key wrapper object exist on Windows disk / `aside mcp` `repl` with `typeof === 'object'`, but unusable outside macOS — do not call on Windows). Non-incognito macOS `aside mcp` `repl` only (unavailable in incognito CLI `aside repl`); requires Aside Computer Use / Full Disk Access. Read-only (`listChats`, `getHistory`, `search`); pass string IDs verbatim. Report permission errors directly instead of emitting Aside-UI `imessage-permission` fences. |

---

## Tier 2: Chromium Site-Specific UI Playbooks (16 Verified Guides + Autofill & Messaging Patterns)

Pure Chromium/Playwright canonical URLs, scoped `snapshot()` CSS selectors, and cross-platform keyboard shortcuts (`Cmd/Ctrl+...`, zero proprietary Aside globals):

| Site / Domain | File to Read (under `builtin/`) | Practical Highlights |
| :--- | :--- | :--- |
| **Airtable** (`airtable.com`) | `site-specific/airtable/SKILL.md` | `app...`/`tbl...`/`viw...` IDs, form `prefill_`/`hide_` params, re-snapshot after pane swap. |
| **Amazon** (`amazon.com`) | `site-specific/amazon/SKILL.md` | Scoped snapshot selectors (`[data-component-type="s-search-results"]`, `#activeCartViewForm`) to avoid huge trees. |
| **Asana** (`app.asana.com`) | `site-specific/asana/SKILL.md` | `My tasks` default surface, re-snapshot after opening right-hand task details pane. |
| **ClickUp** (`app.clickup.com`) | `site-specific/clickup/SKILL.md` | Command-bar navigation, reuse current task URL rather than guessing IDs. |
| **Confluence** (`*.atlassian.net/wiki/**`) | `site-specific/confluence/SKILL.md` | Page ID anchors, edit-in-place shortcuts. |
| **Coupang** (`coupang.com`) | `site-specific/coupang/SKILL.md` | Never `openTab` deep product (`/vp/products/...`), category, or search URLs directly (`Access Denied`); open `https://www.coupang.com/`, search via header input, and click through. |
| **Discord** (`discord.com`) | `site-specific/discord/SKILL.md` | `/channels/@me`, Quick Switcher (`Cmd/Ctrl+K`), `/channels/${guildId}/${channelId}`. |
| **GitHub** (`github.com`) | `site-specific/github/SKILL.md` | **Browser UI tasks only** — still prefer local `git` / `gh` CLI for normal repo, PR, and issue engineering work. |
| **Google Calendar** (`calendar.google.com`) | `site-specific/google-calendar/SKILL.md` | `/calendar/u/${uid}/r/agenda` and `/eventedit?...` URL params. |
| **Google Drive** (`drive.google.com`) | `site-specific/google-drive/SKILL.md` | Double-click `gridcell` to open search results; re-snapshot after closing preview dialogs. |
| **Google Forms** (`docs.google.com/forms/**`) | `site-specific/google-forms/SKILL.md` | `Questions` / `Responses` / `Settings` tabs; re-snapshot after inserting blocks. |
| **Google Slides** (`docs.google.com/presentation/**`) | `site-specific/google-slides/SKILL.md` | `/htmlpresent` for lightweight reading; `div.slide` screenshot or `cua` for canvas editing. |
| **Jira** (`*.atlassian.net/jira/**`, `/browse/**`) | `site-specific/jira/SKILL.md` | Direct `/browse/${issueKey}` and JQL URLs (`/issues/?jql=...`). |
| **Linear** (`linear.app`, `linear.new`) | `site-specific/linear/SKILL.md` | Keyboard-first (`/` search, `O` then `I` recent issues), direct create URLs. |
| **Notion (UI)** (`app.notion.com`, `notion.so`) | `site-specific/notion/SKILL.md` | UI navigation companion when the `notion` API global does not cover a visual UI action. |
| **Trello** (`trello.com`) | `site-specific/trello/SKILL.md` | Board/card canonical links, Inbox (`g` then `i`). |

### Chromium Password Manager Extension Autofill Pattern
For `1Password`, `Bitwarden`, `Dashlane`, `LastPass`, `NordPass`, or `Proton Pass`:
1. Focus/click the login form field, sleep 500–1000ms, and take `snapshot(page)`.
2. Inspect for an autofill menu or `iframe [origin="<Provider>"]` and select the matching credential item.
3. **Do NOT use the extension-unlock sections** of `builtin/{1password,bitwarden,dashlane,lastpass,nordpass,proton-pass}/SKILL.md`: `externalPasswordManagers` is `undefined` in external `aside mcp` `repl`. If an extension is locked, ask the user to unlock it directly in Aside Browser.

### User-Voice Messaging Pattern (`builtin/communication/SKILL.md`)
Before drafting or sending messages as the user across Gmail, Slack, iMessage *(macOS-only)*, KakaoTalk *(macOS-only)*, LinkedIn, or X:
1. Check `user/writing-style.md` (if present in the account memory folder) and 3–5 recent sent messages to the same recipient to match language, tone, length, greeting, and formatting habits.
2. Confirm ambiguous recipients, unrequested groups/channels, or wording that commits the user before sending; send only what is approved.
3. Verify delivery via thread/Sent folder/API result before reporting success. Skip Aside-only `draft-preview` code fences when operating outside Aside's chat UI.

---

## Tier 3: Blocklist — Do Not Load or Call from External Agents

| Category | Skills / Globals | Why Excluded |
| :--- | :--- | :--- |
| **`undefined` in `aside mcp` `repl`** | `externalPasswordManagers`, `apple-passwords` (`applePasswords`, macOS-only / gated in Aside 2.0, absent on Windows disk), `secure-form` (`secrets.request(...)` + `passwordManager.secretFetch(...)`), `channel` (`channel`), `onboarding` (`onboarding`: `snapshot`, `detectTools`, `detectPasswordManagers`, `detectBrowsers`, `detectAISubscriptions`, `settingsGate: experimental.onboarding`), `computer-use` (`computer`, `platform: [mac, windows]`, requires `--computer-use`) | Internal to Aside's own app agent runtime; calling them over `aside mcp` throws `ReferenceError` / `TypeError`. *(Note: `passwordManager` is live in Tier 1 with its 5-method subset only; `imessage` and `kakaotalk` are macOS-only in practice even though their wrapper objects exist on Windows `aside mcp` `repl`. When `computer-use` IS used via `aside mcp --computer-use`, Windows runs every action in the foreground — locking user input with glowing edges, `Control_L` instead of `Super_L`, `setValue` never pressing Return, and double backslashes in JS paths; with Faster Computer Use enabled, `await app.flash('<goal>')` delegates a single-app goal — see [cli-and-mcp.md](./cli-and-mcp.md) §3.)* |
| **Internal-Only Vault Rotation** | `password-change` (`builtin/password-change/SKILL.md`) | Updated 12/27 skill uses `updateItem` (`{ generate }` / `{ restore: 'previous' }`), `fillItemField` (`previous-password`), and `listItems`, all still `undefined` over external `aside mcp` — delegate bulk or compromised password rotation to Aside App or `aside exec`. |
| **Aside Chat-UI / Harness Conflicts** | `draft-preview`, `visualize`, `imagegen`, `skill-creator`, `docx`, `pptx`, `xlsx` | Emit Aside-only chat code fences (`gmail-draft`, `visual`), route skill creation to Aside's internal skill dir, or duplicate local Python/document tools. |
