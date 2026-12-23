# Aside 브라우저 스킬 및 Antigravity 플러그인

[English](./README.md) | 한국어

**macOS**, **Linux**, **Windows**에서 **Antigravity**(데스크톱 앱과 `agy` CLI), **Claude Code**, **Codex**로 **Aside 브라우저**(`aside mcp`, `aside` CLI)를 다루기 위한 스킬과 플러그인입니다. Aside의 **Settings > Developers > Skill & MCP (`Aside Skills`)** 설치 목록에서 Codex, Claude Code, Cursor, OpenCode 등은 이미 지원하지만 아직 **Antigravity**가 없어 직접 만들었으며, 기본 스킬의 조회 및 흐름도 조금 더 다듬었습니다.

역할은 두 가지로 나뉩니다. 코딩 에이전트가 요청을 해석하고 계획을 세우며 로컬 코드를 수정합니다. Aside는 로그인된 실제 브라우저에서 페이지를 열고 내용을 읽으며, 버튼을 누르거나 폼을 채웁니다.

브라우저 작업은 성격에 따라 두 방식으로 실행합니다.

- **`exec` (읽기 전용 조회)**: 웹페이지 내용을 요약하거나 로그인된 서비스의 알림·상태만 빠르게 확인할 때 사용합니다. 상위 모델 사용량 한도 등으로 `exec` 호출이 막히면, 상태를 바꾸지 않는 읽기 전용 `repl`로 전환해 필요한 정보만 가져옵니다.
- **`repl` (직접 브라우저 조작)**: 버튼 클릭, 폼 입력, 탭 재사용(`openOrAttachTab`), `snapshot()` diff 비교, 레이아웃 깨짐 점검(`checkLayout`), 2FA나 패스키 단계에서 탭 넘기기(`handOff`)를 처리합니다. 비밀번호나 토큰 평문을 에이전트에 넘기지 않고 입력하는 `secret()`(`aside secret`), Aside Vault의 로그인·카드·2FA 자동입력과 회원가입 비밀번호 생성(**Touch ID / Windows Hello**), 다중 계정 분리(Sub-profiles), 파일 다운로드와 PDF 저장도 지원합니다. `chrome.*` MV3 API, `aside.settings`, macOS 전용 `imessage`·`kakaotalk`, 그리고 Gmail, Slack, Notion, Google Docs/Sheets, X, YouTube, Amazon, Coupang, Jira, Linear 등 검증된 30개 이상의 내장 사이트 스킬을 필요할 때만 불러옵니다.

## 사전 준비

먼저 Aside 브라우저와 CLI를 설치하고 계정에 로그인합니다.

**macOS / Linux:**
```bash
curl -fsSL https://releases.aside.com/install.sh | bash
aside update -y
aside login
aside account status
```

**Windows (PowerShell 5.1+):**
```powershell
# 서명된 설치 스크립트를 파일로 먼저 내려받아 실행합니다 (`irm | iex` 사용 불가:
# install.ps1은 $PSCommandPath가 없으면 파이프 실행을 거부합니다).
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
> 설치 전에 이미 열려 있던 GUI 앱(Antigravity 등)은 이전 `PATH`를 유지하므로, `aside`가 보이지 않으면 앱을 다시 시작하세요. `https://releases.aside.com/install.cmd`는 404이며 `install.sh`는 macOS·Linux 전용입니다.

## 설치

### 1. Antigravity 전용

Antigravity만 사용한다면 아래 명령 한 줄로 설치합니다.

```bash
agy plugin install https://github.com/junyoung2015/aside-agy-plugin
```

저장소를 클론해 검증한 뒤 설치하려면 프로젝트 폴더 안에서 실행합니다.

```bash
agy plugin validate --strict .
agy plugin install .
```

`/aside` 스킬(`skills/aside/`)과 `aside_mcp` 서버가 함께 등록됩니다. 단일 크로스플랫폼 Node 런처(`"command": "node"`, `"args": ["${PLUGIN_ROOT}/scripts/run-aside-mcp.mjs"]`, `"timeoutSeconds": 600`)가 `ASIDE_BIN`, `PATH`/`PATHEXT`, Windows(`%ASIDE_CLI_INSTALL_DIR%\current\aside.exe`, `%LOCALAPPDATA%\Aside\CLI\current\aside.exe`, `%USERPROFILE%\.local\bin\aside.exe`), macOS/Linux(`$HOME/.local/bin/aside`, `/opt/homebrew/bin/aside`, `/usr/local/bin/aside`) 순으로 실행 파일을 자동 탐색합니다.

> **사전 요구사항:** Option A는 `PATH`에 **Node.js (v18+)**가 필요합니다. `nvm`, `fnm`, `asdf`, `volta` 등 셸 버전 관리자로만 설치해 GUI 호스트의 `PATH`에서 `node`를 찾지 못하는 환경이라면, Node.js 없이 `aside` 실행 파일을 직접 등록하는 **Option B**(`install-all-harnesses.sh` / `install-all-harnesses.ps1`)를 사용하세요.

### 2. Antigravity · Claude Code · Codex 통합

세 하네스/IDE에서 같은 스킬과 MCP 서버를 공유하려면 저장소를 클론한 뒤 설치 스크립트를 실행합니다.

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

이 스크립트는 `skills/aside`를 `$HOME/.agents/skills/aside`(`%USERPROFILE%\.agents\skills\aside`)에 복사하고 `doctor.sh --install`(macOS/Linux) 또는 `doctor.ps1 -Install`(Windows)을 실행해 다음 항목을 처리합니다.

1. 로그인된 Aside 계정의 내장 스킬 폴더(`skills/builtin`)를 `references/builtin`에 연결합니다(macOS/Linux: **심볼릭 링크**, Windows: 관리자 권한 불필요한 **절대 경로 NTFS Directory Junction**). 원본 폴더를 바로 가리키므로 Aside 앱이 업데이트되면 최신 내용이 그대로 반영됩니다.
2. `$HOME/.gemini/config/skills/aside`, `$HOME/.claude/skills/aside`, `$HOME/.codex/skills/aside`(Windows는 `%USERPROFILE%\...`)가 모두 같은 스킬 폴더를 가리키도록 심볼릭 링크(macOS/Linux) 또는 NTFS Directory Junction(Windows)으로 연결합니다.
3. 기본 `aside-browser` 스킬 폴더가 `/aside`와 충돌하지 않도록 `~/.aside/cli/aside-browser-stub.bak`(`%USERPROFILE%\.aside\cli\aside-browser-stub.bak`)으로 격리(1차 방어)하고, Antigravity 설정(`skills.json`)의 제외 목록에 `"aside-browser"`를 추가(보조 방어)합니다.
4. Antigravity(`~/.gemini/config/mcp_config.json`), Claude Code(`claude mcp add -s user`), Codex(`codex mcp add`)에 `aside mcp` 서버를 전역으로 등록합니다.

### 3. Skills CLI (`npx skills`)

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

## 설치 확인

CLI, 로그인 상태, 스킬 연결, MCP 서버 응답을 한 번에 확인합니다.

**macOS / Linux:**
```bash
"$HOME/.agents/skills/aside/scripts/doctor.sh"
```

**Windows (PowerShell):**
```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $env:USERPROFILE '.agents\skills\aside\scripts\doctor.ps1')
```

`aside update -y` 실행 후에는 `"$HOME/.agents/skills/aside/scripts/doctor.sh" --install`(macOS/Linux) 또는 `doctor.ps1 -Install`(Windows, `--install`도 지원)을 한 번 더 실행해 주세요. 업데이트 시 다시 생성되는 기본 `aside-browser` 스킬 폴더를 백업 경로로 격리합니다.
