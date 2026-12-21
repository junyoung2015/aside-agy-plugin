# Aside 브라우저 스킬 및 Antigravity 플러그인

[English](./README.md) | 한국어

**Antigravity**(데스크톱 앱과 `agy` CLI)를 비롯해 **Claude Code**, **Codex**에서 **Aside 브라우저**(`aside mcp`, `aside` CLI)를 다루기 위한 스킬과 플러그인입니다. Aside의 **Settings > Developers > Skill & MCP (`Aside Skills`)** 설치 목록에서 Codex, Claude Code, Cursor, OpenCode 등은 이미 지원하지만 아직 **Antigravity**가 없어 직접 만들었으며, 기본 스킬의 조회 및 흐름도 조금 더 다듬었습니다.

역할은 두 가지로 나뉩니다. 코딩 에이전트가 요청을 해석하고 계획을 세우며 로컬 코드를 수정합니다. Aside는 로그인된 실제 브라우저에서 페이지를 열고 내용을 읽으며, 버튼을 누르거나 폼을 채웁니다.

브라우저 작업은 성격에 따라 두 방식으로 실행합니다.

- **`exec` (읽기 전용 조회)**: 웹페이지 내용을 요약하거나 로그인된 서비스의 알림·상태만 빠르게 확인할 때 사용합니다. 상위 모델 사용량 한도 등으로 `exec` 호출이 막히면, 상태를 바꾸지 않는 읽기 전용 `repl`로 전환해 필요한 정보만 가져옵니다.
- **`repl` (직접 브라우저 조작)**: 버튼 클릭, 폼 입력, 탭 재사용(`openOrAttachTab`), `snapshot()` diff 비교, 레이아웃 깨짐 점검(`checkLayout`), 2FA나 패스키 단계에서 탭 넘기기(`handOff`)를 처리합니다. 비밀번호나 토큰 평문을 에이전트에 넘기지 않고 입력하는 `secret()`(`aside secret`), Aside Vault의 로그인·카드·2FA 자동입력과 회원가입 비밀번호 생성, 다중 계정 분리(Sub-profiles), 파일 다운로드와 PDF 저장도 지원합니다. `chrome.*` MV3 API, `aside.settings`, macOS의 `imessage`와 `kakaotalk`, 그리고 Gmail, Slack, Notion, Google Docs/Sheets, X, YouTube, Amazon, Coupang, Jira, Linear 등 검증된 30개 이상의 내장 사이트 스킬을 필요할 때만 불러옵니다.

## 사전 준비

먼저 macOS에서 Aside 브라우저와 CLI를 설치하고 계정에 로그인합니다.

```bash
curl -fsSL https://releases.aside.com/install.sh | bash
aside update -y
aside login
aside account status
```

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

`/aside` 스킬(`skills/aside/`)과 `aside_mcp` 서버가 함께 등록됩니다. 내장 스크립트(`${PLUGIN_ROOT}/scripts/run-aside-mcp.sh`)가 `$HOME/.local/bin/aside`, `/opt/homebrew/bin/aside`, `/usr/local/bin/aside` 순으로 실행 파일을 자동 탐색합니다.

### 2. Antigravity · Claude Code · Codex 통합

세 하네스/IDE에서 같은 스킬과 MCP 서버를 공유하려면 저장소를 클론한 뒤 설치 스크립트를 실행합니다.

```bash
git clone https://github.com/junyoung2015/aside-agy-plugin.git "$HOME/.agents/aside-agy-plugin"
"$HOME/.agents/aside-agy-plugin/scripts/install-all-harnesses.sh"
```

이 스크립트는 `skills/aside`를 `$HOME/.agents/skills/aside`에 복사하고 `doctor.sh --install`을 실행해 다음 항목을 처리합니다.

1. 로그인된 Aside 계정의 내장 스킬 폴더(`skills/builtin`)를 `references/builtin`에 연결합니다. 원본 폴더를 바로 가리키므로 Aside 앱이 업데이트되면 최신 내용이 그대로 반영됩니다.
2. `$HOME/.gemini/config/skills/aside`, `$HOME/.claude/skills/aside`, `$HOME/.codex/skills/aside`가 모두 같은 스킬 폴더를 가리키도록 연결합니다.
3. 기본 `aside-browser` 스킬 폴더가 `/aside`와 충돌하지 않도록 백업 경로로 격리하고, Antigravity 설정(`$HOME/.gemini/config/skills.json`)의 제외 목록에 `"aside-browser"`를 추가합니다.
4. Antigravity(`~/.gemini/config/mcp_config.json`), Claude Code(`claude mcp add -s user`), Codex(`codex mcp add`)에 `aside mcp` 서버를 전역으로 등록합니다.

### 3. Skills CLI (`npx skills`)

```bash
npx skills add junyoung2015/aside-agy-plugin -g -y
"$HOME/.agents/skills/aside/scripts/doctor.sh" --install
```

## 설치 확인

CLI, 로그인 상태, 스킬 연결, MCP 서버 응답을 한 번에 확인합니다.

```bash
"$HOME/.agents/skills/aside/scripts/doctor.sh"
```

`aside update -y` 실행 후에는 `"$HOME/.agents/skills/aside/scripts/doctor.sh" --install`을 한 번 더 실행해 주세요. 업데이트 시 다시 생성되는 기본 `aside-browser` 스킬 폴더를 백업 경로로 격리합니다.
