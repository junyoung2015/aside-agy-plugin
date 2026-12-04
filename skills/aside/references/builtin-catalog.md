# Aside Built-in Skills Catalog (Zero-Copy Router)

Resolve paths relative to this skill (`./references/builtin/<skill>/SKILL.md`), or fall back to the active Aside account's `skills/builtin` directory (`$(dirname "$(dirname "$(aside memory path)")")/skills/builtin`, typically `~/.aside/u/0/skills/builtin/`).

Read **only** the matching skill file when a task enters that domain. Never copy these files; Aside's `.bootstrap-manifest.json` updates them automatically.

---

## Tier 1: Live `repl` Global APIs (16 Verified Skills)

All globals below are live inside `aside` MCP `repl`. Read the linked `SKILL.md` **before** calling its global.

| Domain / Trigger | File to Read (under `builtin/`) | Live REPL Global | Key Notes |
| :--- | :--- | :--- | :--- |
| **Chrome Browser State (MV3 APIs)** | `chrome/SKILL.md` + sub-docs (`tabs.md`, `windows.md`, `tab-groups.md`, `bookmarks.md`, `history.md`, `downloads.md`, `top-sites.md`, `adblock.md`) | `chrome.*` | Query/manage real browser tabs, windows, tab groups, bookmarks, history, downloads, top sites, and Aside Adblock site exceptions. |
| **Google Accounts (Prerequisite)** | `google-accounts/SKILL.md` | `googleAccounts` | **Always** call `await googleAccounts.list()` or `.print()` first to resolve `/u/{uid}/` across multiple Google accounts. |
| **Gmail** | `google-gmail/SKILL.md` | `gmail` | Cookie-authenticated inbox, search, threads, drafts, and send (takes `uid` first). |
| **Google Docs** | `google-docs/SKILL.md` | `googleDocs` | Cookie-only `getDocumentText` / `getDocumentHTML` without opening a tab; edits open a Docs tab automatically. |
| **Google Sheets** | `google-sheets/SKILL.md` | `googleSheets` | Cookie-only `getSpreadsheetInfo` / `readSheet`; verify large sheets in UI/export if chunked. |
| **Google Contacts / People** | `google-people/SKILL.md` | `googlePeople` | `googlePeople.lookup(uid, email)` and `.lookupAll(uid, emails)` without opening a tab. |
| **Slack** | `slack/SKILL.md` | `slack` | `slack.listWorkspaces()` + `slack.getClient(teamId)` returning an authenticated `@slack/web-api` WebClient. |
| **Notion (API)** | `notion/SKILL.md` | `notion` | `notion.listAccounts()` + `notion.getClient(...)` via `token_v2` without opening a tab. |
| **LinkedIn** | `site-specific/linkedin/SKILL.md` | `linkedin` | Voyager-backed `getMe()`, `getProfile()`, `searchPeople()` without opening a tab. |
| **X / Twitter** | `x-twitter/SKILL.md` | `twitter` | Cookie-authenticated `twitter.getMe()`, `getTimeline()`, `search()` *(folder is `x-twitter`, REPL global is `twitter`)*. |
| **YouTube** | `youtube/SKILL.md` | `youtube` | `youtube.search()`, `getMetadata()`, `getTranscript()`, `getComments()` without DOM scraping. |
| **Visual / Coordinate Browsing** | `visual-browse/SKILL.md` | `cua` | Pixel-coordinate fallback **only** for canvas apps (maps, slide/image editors, sliders) where `snapshot()` refs fail. |
| **Google Images Search** | `image-search/SKILL.md` | `imageSearch` | `imageSearch.search(query, { limit })` returning structured image and source metadata JSON. |
| **PDF Processing in REPL** | `pdf/SKILL.md` | `aside.pdf` | `extractText`, `renderPages`, `merge`, `split`, `rotate`, `getFormFields`, `fillFormFields`. |
| **Aside Daemon / Sessions / Routines** | `aside/SKILL.md` | `aside` | Inspect/manage Aside settings, projects, sessions, routines, transcripts, and channels (read-first). |
| **Apple Passwords (macOS)** | `apple-passwords/SKILL.md` | `applePasswords` | Warn the user first: calls trigger macOS Touch ID / Passwords UI and block until the user approves or cancels. |

---

## Tier 2: Chromium Site-Specific UI Playbooks (15 Verified Guides + Autofill Pattern)

Pure Chromium/Playwright canonical URLs, scoped `snapshot()` CSS selectors, and keyboard shortcuts (zero proprietary Aside globals):

| Site / Domain | File to Read (under `builtin/`) | Practical Highlights |
| :--- | :--- | :--- |
| **Airtable** (`airtable.com`) | `site-specific/airtable/SKILL.md` | `app...`/`tbl...`/`viw...` IDs, form `prefill_`/`hide_` params, re-snapshot after pane swap. |
| **Amazon** (`amazon.com`) | `site-specific/amazon/SKILL.md` | Scoped snapshot selectors (`[data-component-type="s-search-results"]`, `#activeCartViewForm`) to avoid huge trees. |
| **Asana** (`app.asana.com`) | `site-specific/asana/SKILL.md` | `My tasks` default surface, re-snapshot after opening right-hand task details pane. |
| **ClickUp** (`app.clickup.com`) | `site-specific/clickup/SKILL.md` | Command-bar navigation, reuse current task URL rather than guessing IDs. |
| **Confluence** (`*.atlassian.net/wiki/**`) | `site-specific/confluence/SKILL.md` | Page ID anchors, edit-in-place shortcuts. |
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

---

## Tier 3: Blocklist — Do Not Load or Call from External Agents

| Category | Skills / Globals | Why Excluded |
| :--- | :--- | :--- |
| **`undefined` in `aside mcp` `repl`** | `password-manager` (`passwordManager`), `channel` (`channel`), `onboarding` (`onboarding`), `notification-activation` (`trpcClient`), `imessage` (`imessage`), `kakaotalk` (`kakaotalk`), `computer-use` (`computer`, requires `--computer-use`), `externalPasswordManagers` | Internal to Aside's own app agent runtime; calling them over `aside mcp` throws `ReferenceError` / `TypeError`. |
| **Aside Chat-UI / Harness Conflicts** | `draft-preview`, `visualize`, `imagegen`, `skill-creator`, `docx`, `pptx`, `xlsx` | Emit Aside-only chat code fences (`gmail-draft`, `visual`), route skill creation to Aside's internal skill dir, or duplicate local Python/document tools. |
