# aside-agy-plugin

[English](./README.md) | 한국어

**macOS**, **Linux**, **Windows**에서 **Antigravity**(앱·`agy`), **Claude Code**, **Codex**로 로그인된 **Aside 브라우저**(`aside mcp` + `aside` CLI)를 다루는 크로스플랫폼 스킬·플러그인입니다.

## Aside 기본 스킬 대신 이 스킬을 써야 하는 이유

Aside의 **Settings > Developers > Skill & MCP**(`Aside Skills`)는 기본 `aside-browser` 스텁만 설치합니다. `/aside`를 쓰면 다음이 달라집니다.

| 항목 | Aside 기본(`aside-browser` + `aside guide`) | `aside-agy-plugin` (`/aside`) |
| :--- | :--- | :--- |
| **Antigravity** | `aside skills install --target antigravity`는 최소 `aside-browser` 스텁만 `~/.gemini/config/skills/aside-browser`에 설치(Windows에서도 `install.sh \| bash` 고정) | 전용 플러그인(`agy plugin install`) + 전역 `~/.gemini/config/mcp_config.json`(`timeoutSeconds: 600`), Windows `install.ps1` 처리, 무복사 내장 카탈로그, 외부 MCP 가드레일, 멀티 하네스 `doctor` 동기화 |
| **Windows** | `aside-browser/SKILL.md`에 `install.sh \| bash` 고정, MCP 설정 없음 | Node MCP 런처(WindowsApps `python3`/`bash` 별칭 및 구 `PATH` 회피), `install.ps1` 파일 다운로드 절차, PowerShell 스크립트, NTFS Junction |
| **`exec` vs `repl`** | 상태 변경 작업도 `aside exec`가 기본, 할당량 초과 시 폴백 없음 | 엄격 분리: 읽기 전용 `exec`(실패 시 읽기 전용 `repl` 폴백) vs 로그인 세션이 유지되는 MCP `repl` |
| **내장 스킬** | `aside skills list`가 **9개**만 노출 | 무복사 `references/builtin` 링크 + 카탈로그로 **42개** 라우팅(Tier 1 전역 API **19개** — 크로스플랫폼 17, macOS 전용 2 — 사이트 플레이북 **16개**, 자동입력 가이드 **6개**, `communication`) |
| **MCP 가드레일** | 외부 MCP용 허용/차단 목록 없음 | 지원 서브셋(`passwordManager`, `chrome.*`) 명시 및 내부·비권장 `SKILL.md` **13개**(+ `externalPasswordManagers`) 차단 |
| **동기화·복구** | 하네스별 스텁 개별 배치, `aside update -y` 시 덮어씀 | `~/.agents/skills/aside` 단일 허브로 3개 하네스 공유 + `doctor` 스크립트(스텁 격리, 링크·MCP 점검, 라이브 JSON-RPC 프로브) |

## 동작 방식

- 계획과 로컬 코드 수정은 에이전트가, 실제 로그인 브라우저 실행은 Aside가 맡습니다.
- **`exec`**: 단순 읽기 전용 조회(할당량·프로바이더 오류 시 읽기 전용 `repl`로 폴백).
- **MCP `repl`**: 세션이 유지되는 UI 조작, 폼 입력, 탭 관리, 2FA/패스키 넘기기, 평문 미노출 비밀값(`secret()`), Vault 자동입력(**Touch ID / Windows Hello**), 사이트 API 호출.

## 사전 준비

먼저 Aside CLI를 설치하고 로그인합니다(**macOS / Linux:** `curl -fsSL https://releases.aside.com/install.sh | bash && aside update -y && aside login && aside account status`).

**Windows (PowerShell 5.1+):** `install.ps1`은 파일로 먼저 내려받아 실행하세요 — **`irm | iex`는 사용하지 마세요**(`install.ps1`에 `$PSCommandPath`가 필요합니다).
<details>
<summary>Windows PowerShell 설치 명령</summary>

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
설치 후 `PATH`에 `aside`가 보이지 않으면 이미 열려 있던 GUI 앱을 다시 시작하세요. (`install.cmd`는 404이며 `install.sh`는 macOS·Linux 전용입니다.)
</details>

## 설치

### Option A: Antigravity 플러그인 (Antigravity 권장)
```bash
agy plugin install https://github.com/junyoung2015/aside-agy-plugin
```
로컬 클론 설치 시 `agy plugin validate --strict .` 실행 후 `agy plugin install .`을 실행합니다. `scripts/run-aside-mcp.mjs`로 `aside_mcp`를 등록하며(`timeoutSeconds: 600`), `PATH`에 **Node.js (v18+)** 실행 환경이 필요합니다. 버전 관리자(`nvm`, `fnm`, `asdf`, `volta`) 환경에서 GUI 앱이 `node`를 찾지 못하면, Node.js 없이 `aside`를 직접 등록하는 **Option B**를 사용하세요.

### Option B: 세 하네스 통합 (Antigravity + Claude Code + Codex)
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
`skills/aside`를 `~/.agents/skills/aside`에 복사하고 `references/builtin`과 3개 하네스를 연결(macOS/Linux: 심볼릭 링크, Windows: 비관리자 NTFS Junction)하며, `aside-browser` 스텁 격리(`skills.json` 제외 목록 추가 포함)와 3개 하네스의 `aside mcp` 직접 등록까지 처리합니다.

### Option C: Skills CLI (`npx skills`)
```bash
npx skills add junyoung2015/aside-agy-plugin -g -y
"$HOME/.agents/skills/aside/scripts/doctor.sh" --install   # macOS / Linux
# Windows: powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $env:USERPROFILE '.agents\skills\aside\scripts\doctor.ps1') -Install
```

## 확인 및 업데이트

- **상태 점검:** `"$HOME/.agents/skills/aside/scripts/doctor.sh"` (macOS/Linux) · `powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $env:USERPROFILE '.agents\skills\aside\scripts\doctor.ps1')` (Windows)
- **`aside update -y` 이후:** `~/.agents/skills`, `~/.claude/skills`, `~/.gemini/config/skills`, `~/.codex/skills`에 다시 생성된 `aside-browser` 스텁을 격리하도록 `doctor.sh --install` 또는 `doctor.ps1 -Install`(`--install`도 지원)을 한 번 더 실행하세요.

## 문서

[SKILL.md](./skills/aside/SKILL.md) (워크플로우·라우팅) · [cli-and-mcp.md](./skills/aside/references/cli-and-mcp.md) (설치·MCP 스키마·비밀값) · [builtin-catalog.md](./skills/aside/references/builtin-catalog.md) (Tier 1/2/3·OS 메모) · [repl-playbook.md](./skills/aside/references/repl-playbook.md) (`repl` 패턴)
