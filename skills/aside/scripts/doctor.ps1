[CmdletBinding(PositionalBinding = $false)]
param(
    [switch]$Install,
    [switch]$Help,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Rest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Show-Usage {
    Write-Output 'Usage: doctor.ps1 [-Install|--install] [-Help|-h|--help]'
    Write-Output ''
    Write-Output 'Verify Aside CLI, Aside login state, unified %USERPROFILE%\.agents\skills\aside hub,'
    Write-Output 'zero-copy references\builtin NTFS junction, Antigravity/Claude/Codex skill junctions'
    Write-Output 'and MCP registrations, and live aside mcp tool discovery.'
    Write-Output ''
    Write-Output 'Options:'
    Write-Output '  -Install, --install   Install/repair missing Aside CLI, skill junctions, stub archives,'
    Write-Output '                        and MCP registrations across Antigravity, Claude Code, and Codex.'
    Write-Output '  -Help, -h, --help     Show this help message and exit.'
}

foreach ($arg in @($Rest)) {
    if ($null -eq $arg) { continue }
    switch ($arg) {
        '--install' { $Install = $true }
        '--help'    { $Help = $true }
        '-h'        { $Help = $true }
        default {
            [Console]::Error.WriteLine("Unknown option: $arg")
            Show-Usage
            exit 2
        }
    }
}
if ($Help) {
    Show-Usage
    exit 0
}

$script:Failures = 0
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-Ok([string]$Msg) {
    Write-Output "[OK]   $Msg"
}

function Write-Fail([string]$Msg) {
    [Console]::Error.WriteLine("[FAIL] $Msg")
    $script:Failures++
}

function Get-EnvValue([string]$Name) {
    $v = [Environment]::GetEnvironmentVariable($Name)
    if ([string]::IsNullOrWhiteSpace($v)) { return $null }
    return $v
}

$UserHome = Get-EnvValue 'USERPROFILE'
if ($null -eq $UserHome) { $UserHome = $HOME }
$LocalAppData = Get-EnvValue 'LOCALAPPDATA'
if ($null -eq $LocalAppData -and $null -ne $UserHome) {
    $LocalAppData = Join-Path (Join-Path $UserHome 'AppData') 'Local'
}
$AppData = Get-EnvValue 'APPDATA'
if ($null -eq $AppData -and $null -ne $UserHome) {
    $AppData = Join-Path (Join-Path $UserHome 'AppData') 'Roaming'
}

function Resolve-AppBinary([string]$CmdName, [string[]]$Fallbacks) {
    $cmd = Get-Command -Name $CmdName -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $cmd -and -not [string]::IsNullOrWhiteSpace($cmd.Source)) {
        return $cmd.Source
    }
    foreach ($cand in $Fallbacks) {
        if (-not [string]::IsNullOrWhiteSpace($cand) -and (Test-Path -LiteralPath $cand -PathType Leaf)) {
            return $cand
        }
    }
    return $null
}

function Get-AsideFallbacks {
    $list = New-Object System.Collections.ArrayList
    $overrideDir = Get-EnvValue 'ASIDE_CLI_INSTALL_DIR'
    if ($null -ne $overrideDir) {
        [void]$list.Add((Join-Path (Join-Path $overrideDir 'current') 'aside.exe'))
    }
    if ($null -ne $LocalAppData) {
        [void]$list.Add((Join-Path (Join-Path (Join-Path (Join-Path $LocalAppData 'Aside') 'CLI') 'current') 'aside.exe'))
    }
    if ($null -ne $UserHome) {
        [void]$list.Add((Join-Path (Join-Path (Join-Path $UserHome '.local') 'bin') 'aside.exe'))
        [void]$list.Add((Join-Path (Join-Path (Join-Path $UserHome '.local') 'bin') 'aside'))
    }
    return [string[]]$list.ToArray([string])
}

function Quote-CmdArg([string]$Value) {
    if ($Value -match '[\s"]') {
        return '"' + ($Value -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
    }
    return $Value
}

function Invoke-ProcessUtf8 {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [string[]]$Arguments = @(),
        [string]$StdinText = $null,
        [int]$TimeoutMs = 8000
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $ext = [IO.Path]::GetExtension($FilePath).ToLowerInvariant()
    if ($ext -eq '.cmd' -or $ext -eq '.bat') {
        $comSpec = Get-EnvValue 'ComSpec'
        if ($null -eq $comSpec) { $comSpec = 'cmd.exe' }
        $psi.FileName = $comSpec
        $allParts = @($FilePath) + @($Arguments)
        $inner = ($allParts | ForEach-Object { Quote-CmdArg $_ }) -join ' '
        $psi.Arguments = '/d /s /c "' + $inner + '"'
    } else {
        $psi.FileName = $FilePath
        $psi.Arguments = (@($Arguments) | ForEach-Object { Quote-CmdArg $_ }) -join ' '
    }
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = ($null -ne $StdinText)
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [Text.Encoding]::UTF8

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    try {
        [void]$proc.Start()
        $outTask = $proc.StandardOutput.ReadToEndAsync()
        $errTask = $proc.StandardError.ReadToEndAsync()
        if ($null -ne $StdinText) {
            $bytes = $Utf8NoBom.GetBytes($StdinText)
            $proc.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
            $proc.StandardInput.BaseStream.Flush()
            $proc.StandardInput.BaseStream.Close()
        }
        $timedOut = $false
        if (-not $proc.WaitForExit($TimeoutMs)) {
            $timedOut = $true
            try { $proc.Kill() } catch {}
            try { [void]$proc.WaitForExit(2000) } catch {}
        } else {
            $proc.WaitForExit()
        }
        try {
            $tasks = [Threading.Tasks.Task[]]@($outTask, $errTask)
            [void][Threading.Tasks.Task]::WaitAll($tasks, 2000)
        } catch {}
        $stdOut = if ($outTask.Status -eq [Threading.Tasks.TaskStatus]::RanToCompletion) { $outTask.Result } else { '' }
        $stdErr = if ($errTask.Status -eq [Threading.Tasks.TaskStatus]::RanToCompletion) { $errTask.Result } else { '' }
        $exitCode = if ($timedOut) { -1 } else { $proc.ExitCode }
        return [PSCustomObject]@{
            TimedOut = $timedOut
            ExitCode = $exitCode
            StdOut   = $stdOut
            StdErr   = $stdErr
        }
    } finally {
        $proc.Dispose()
    }
}

function Remove-PathSafe([string]$LiteralPath) {
    $item = Get-Item -LiteralPath $LiteralPath -Force -ErrorAction SilentlyContinue
    if ($null -eq $item) { return }
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        if ($item.PSIsContainer) {
            [IO.Directory]::Delete($item.FullName)
        } else {
            [IO.File]::Delete($item.FullName)
        }
        return
    }
    if ($item.PSIsContainer) {
        Get-ChildItem -LiteralPath $LiteralPath -Recurse -Force -Attributes ReparsePoint -ErrorAction SilentlyContinue |
            Sort-Object { $_.FullName.Length } -Descending |
            ForEach-Object {
                if ($_.PSIsContainer) {
                    [IO.Directory]::Delete($_.FullName)
                } else {
                    [IO.File]::Delete($_.FullName)
                }
            }
        Remove-Item -LiteralPath $LiteralPath -Recurse -Force
    } else {
        Remove-Item -LiteralPath $LiteralPath -Force
    }
}

function Resolve-NormalizedPath([string]$PathToResolve) {
    $curr = [IO.Path]::GetFullPath($PathToResolve)
    for ($i = 0; $i -lt 16; $i++) {
        $probe = $curr
        $suffix = @()
        while ($probe -and ($null -eq (Get-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue))) {
            $suffix = @((Split-Path -Leaf $probe)) + $suffix
            $parent = Split-Path -Parent $probe
            if (-not $parent -or $parent -eq $probe) { break }
            $probe = $parent
        }
        if (-not $probe -or ($null -eq (Get-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue))) {
            break
        }
        $rewritten = $false
        $walk = $probe
        $tail = @() + $suffix
        while ($walk) {
            $wItem = Get-Item -LiteralPath $walk -Force -ErrorAction SilentlyContinue
            if ($null -ne $wItem -and (($wItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) -and $null -ne $wItem.Target) {
                $tgt = @($wItem.Target)[0]
                if (-not [string]::IsNullOrWhiteSpace($tgt)) {
                    if (-not [IO.Path]::IsPathRooted($tgt)) {
                        $tgt = Join-Path (Split-Path -Parent $wItem.FullName) $tgt
                    }
                    $curr = [IO.Path]::GetFullPath($tgt)
                    foreach ($s in $tail) {
                        $curr = Join-Path $curr $s
                    }
                    $rewritten = $true
                    break
                }
            }
            $parent = Split-Path -Parent $walk
            if (-not $parent -or $parent -eq $walk) { break }
            $tail = @((Split-Path -Leaf $walk)) + $tail
            $walk = $parent
        }
        if (-not $rewritten) { break }
    }
    return ([IO.Path]::GetFullPath($curr)).TrimEnd('\', '/')
}

function Set-Junction([string]$LinkPath, [string]$TargetPath) {
    $absTarget = [IO.Path]::GetFullPath($TargetPath)
    if (-not (Test-Path -LiteralPath $absTarget -PathType Container)) {
        throw "Junction target directory missing: $absTarget"
    }
    $existing = Get-Item -LiteralPath $LinkPath -Force -ErrorAction SilentlyContinue
    if ($null -ne $existing) {
        if (($existing.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            $curReal = Resolve-NormalizedPath $LinkPath
            $tgtReal = Resolve-NormalizedPath $absTarget
            if ([string]::Equals($curReal, $tgtReal, [StringComparison]::OrdinalIgnoreCase)) {
                return
            }
        }
        Remove-PathSafe -LiteralPath $LinkPath
    }
    $parent = Split-Path -Parent $LinkPath
    if (-not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    [void](New-Item -ItemType Junction -Path $LinkPath -Target $absTarget)
}

function Read-JsonObject([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return (New-Object PSCustomObject)
    }
    $raw = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)
    if ([string]::IsNullOrWhiteSpace($raw)) {
        return (New-Object PSCustomObject)
    }
    return ($raw | ConvertFrom-Json)
}

function Write-JsonUtf8NoBom([string]$Path, $Obj) {
    $parent = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $json = (($Obj | ConvertTo-Json -Depth 20) -replace "`r`n", "`n") + "`n"
    [IO.File]::WriteAllText($Path, $json, $Utf8NoBom)
}

function Get-JsonProp($Obj, [string]$Name) {
    if ($null -eq $Obj) { return $null }
    $p = $Obj.PSObject.Properties[$Name]
    if ($null -eq $p) { return $null }
    if ($p.Value -is [System.Array]) { return ,$p.Value }
    return $p.Value
}

function Set-JsonProp($Obj, [string]$Name, $Value) {
    $Obj | Add-Member -NotePropertyName $Name -NotePropertyValue $Value -Force
}

$canonDir = Join-Path (Join-Path (Join-Path $UserHome '.agents') 'skills') 'aside'
$backupDir = Join-Path (Join-Path (Join-Path $UserHome '.aside') 'cli') 'aside-browser-stub.bak'
$defaultAside = $null
if ($null -ne $LocalAppData) {
    $defaultAside = Join-Path (Join-Path (Join-Path (Join-Path $LocalAppData 'Aside') 'CLI') 'current') 'aside.exe'
} else {
    $defaultAside = Join-Path (Join-Path (Join-Path $UserHome '.local') 'bin') 'aside.exe'
}

# 1. Aside binary (with confirmed file-based install.ps1 auto-installer)
$asideFallbacks = Get-AsideFallbacks
$asideBin = Resolve-AppBinary -CmdName 'aside' -Fallbacks $asideFallbacks

if ($null -eq $asideBin -and $Install) {
    Write-Output 'Installing Aside CLI for Windows...'
    $tmpInstaller = Join-Path ([IO.Path]::GetTempPath()) ('aside-install-' + [Guid]::NewGuid().ToString('N') + '.ps1')
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $wc = New-Object System.Net.WebClient
        try {
            $wc.DownloadFile('https://releases.aside.com/install.ps1', $tmpInstaller)
        } finally {
            $wc.Dispose()
        }
        $psExe = Resolve-AppBinary -CmdName 'powershell.exe' -Fallbacks @(
            (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe')
        )
        if ($null -eq $psExe) { $psExe = 'powershell.exe' }
        & $psExe -NoProfile -ExecutionPolicy Bypass -File $tmpInstaller
        if ($LASTEXITCODE -ne 0) {
            Write-Fail "Aside CLI installer exited with code $LASTEXITCODE"
        }
    } catch {
        Write-Fail "Aside CLI install failed: $($_.Exception.Message)"
    } finally {
        if (Test-Path -LiteralPath $tmpInstaller) {
            Remove-Item -LiteralPath $tmpInstaller -Force -ErrorAction SilentlyContinue
        }
    }
    $asideBin = Resolve-AppBinary -CmdName 'aside' -Fallbacks (Get-AsideFallbacks)
}

if ($null -ne $asideBin) {
    $vr = Invoke-ProcessUtf8 -FilePath $asideBin -Arguments @('--version')
    $asideVer = (($vr.StdOut -split "`r?`n") | Select-Object -First 1).Trim()
    if ([string]::IsNullOrWhiteSpace($asideVer)) { $asideVer = 'unknown' }
    Write-Ok "aside binary: $asideBin ($asideVer)"
} else {
    Write-Fail 'aside binary not found (run with -Install, or download and execute https://releases.aside.com/install.ps1 as a file; do not use irm | iex)'
}

# 2. Aside account login + dynamic builtin path discovery
$builtinSrc = $null
if ($null -ne $asideBin) {
    $acc = Invoke-ProcessUtf8 -FilePath $asideBin -Arguments @('account', 'list')
    if (($acc.StdOut + "`n" + $acc.StdErr) -match 'signed in') {
        Write-Ok 'aside account: signed in'
    } else {
        Write-Fail "aside account not signed in (run: `"$asideBin`" login)"
    }

    $mem = Invoke-ProcessUtf8 -FilePath $asideBin -Arguments @('memory', 'path')
    $memPath = (($mem.StdOut -split "`r?`n") | Select-Object -First 1).Trim()
    if (-not [string]::IsNullOrWhiteSpace($memPath)) {
        $memParent = Split-Path -Parent $memPath
        if (-not [string]::IsNullOrWhiteSpace($memParent)) {
            $cand = Join-Path (Join-Path $memParent 'skills') 'builtin'
            if (Test-Path -LiteralPath $cand -PathType Container) {
                $builtinSrc = $cand
            }
        }
    }
}

$defaultBuiltin = Join-Path (Join-Path (Join-Path (Join-Path (Join-Path $UserHome '.aside') 'u') '0') 'skills') 'builtin'
if ($null -eq $builtinSrc -and (Test-Path -LiteralPath $defaultBuiltin -PathType Container)) {
    $builtinSrc = $defaultBuiltin
}

# 3. Canonical skill + builtin NTFS junction
$canonSkillMd = Join-Path $canonDir 'SKILL.md'
if ((Test-Path -LiteralPath $canonSkillMd -PathType Leaf) -and
    ([IO.File]::ReadAllText($canonSkillMd, [Text.Encoding]::UTF8) -match '(?m)^name:\s*aside\s*$')) {
    Write-Ok "canonical skill: $canonSkillMd"
} else {
    Write-Fail "canonical skill missing or invalid frontmatter at $canonSkillMd"
}

$catalogMd = Join-Path (Join-Path $canonDir 'references') 'builtin-catalog.md'
if (Test-Path -LiteralPath $catalogMd -PathType Leaf) {
    Write-Ok "builtin catalog: $catalogMd"
} else {
    Write-Fail "builtin catalog missing at $catalogMd"
}

$builtinLink = Join-Path (Join-Path $canonDir 'references') 'builtin'
if ($Install -and $null -ne $builtinSrc) {
    Set-Junction -LinkPath $builtinLink -TargetPath $builtinSrc
}

$chromeSkill = Join-Path (Join-Path $builtinLink 'chrome') 'SKILL.md'
$amazonSkill = Join-Path (Join-Path (Join-Path $builtinLink 'site-specific') 'amazon') 'SKILL.md'
if ((Test-Path -LiteralPath $chromeSkill -PathType Leaf) -and (Test-Path -LiteralPath $amazonSkill -PathType Leaf)) {
    $bi = Get-Item -LiteralPath $builtinLink -Force
    if (($bi.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        $biTarget = if ($null -ne $bi.Target) { @($bi.Target)[0] } else { $builtinSrc }
        Write-Ok "builtin junction: $builtinLink ($($bi.LinkType) -> $biTarget)"
    } else {
        Write-Fail "builtin path is a non-reparse copy, not a junction/symlink: $builtinLink (run with -Install)"
    }
} else {
    Write-Fail "builtin junction broken or missing ($builtinLink)"
}

# 4. Repair & verify harness skill junctions + stub archiving
$geminiCfgDir = Join-Path (Join-Path $UserHome '.gemini') 'config'
$agSkills = Join-Path (Join-Path $geminiCfgDir 'skills') 'aside'
$clSkills = Join-Path (Join-Path (Join-Path $UserHome '.claude') 'skills') 'aside'
$cxSkills = Join-Path (Join-Path (Join-Path $UserHome '.codex') 'skills') 'aside'
$agStub = Join-Path (Join-Path (Join-Path $UserHome '.agents') 'skills') 'aside-browser'
$clStub = Join-Path (Join-Path (Join-Path $UserHome '.claude') 'skills') 'aside-browser'
$gmStub = Join-Path (Join-Path $geminiCfgDir 'skills') 'aside-browser'
$cxStub = Join-Path (Join-Path (Join-Path $UserHome '.codex') 'skills') 'aside-browser'
$skillsJson = Join-Path $geminiCfgDir 'skills.json'

if ($Install) {
    New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
    foreach ($pair in @(
        @{ Src = $agStub; Dst = (Join-Path $backupDir 'agents-aside-browser') },
        @{ Src = $clStub; Dst = (Join-Path $backupDir 'claude-aside-browser') },
        @{ Src = $gmStub; Dst = (Join-Path $backupDir 'gemini-aside-browser') },
        @{ Src = $cxStub; Dst = (Join-Path $backupDir 'codex-aside-browser') }
    )) {
        if ($null -ne (Get-Item -LiteralPath $pair.Src -Force -ErrorAction SilentlyContinue)) {
            Remove-PathSafe -LiteralPath $pair.Dst
            Move-Item -LiteralPath $pair.Src -Destination $pair.Dst -Force
        }
    }
    if (Test-Path -LiteralPath $canonDir -PathType Container) {
        Set-Junction -LinkPath $agSkills -TargetPath $canonDir
        Set-Junction -LinkPath $clSkills -TargetPath $canonDir
        Set-Junction -LinkPath $cxSkills -TargetPath $canonDir
    }

    try {
        $skData = Read-JsonObject -Path $skillsJson
        $excList = New-Object System.Collections.ArrayList
        $existingExc = Get-JsonProp $skData 'exclude'
        if ($null -ne $existingExc) {
            foreach ($e in @($existingExc)) {
                $es = [string]$e
                if (-not [string]::IsNullOrWhiteSpace($es) -and -not $excList.Contains($es)) {
                    [void]$excList.Add($es)
                }
            }
        }
        if (-not $excList.Contains('aside-browser')) {
            [void]$excList.Add('aside-browser')
        }
        # Wrap as Object[] / ArrayList so PS 5.1 ConvertTo-Json always emits a JSON array even with 1 element.
        Set-JsonProp $skData 'exclude' @($excList.ToArray([string]))
        Write-JsonUtf8NoBom -Path $skillsJson -Obj $skData
    } catch {
        Write-Fail "failed updating skills.json: $($_.Exception.Message)"
    }
}

$canonReal = Resolve-NormalizedPath $canonSkillMd
$badLinks = @()
foreach ($entry in @(
    @{ Name = 'antigravity'; Dir = $agSkills },
    @{ Name = 'claude';      Dir = $clSkills },
    @{ Name = 'codex';       Dir = $cxSkills }
)) {
    $skillFile = Join-Path $entry.Dir 'SKILL.md'
    $li = Get-Item -LiteralPath $entry.Dir -Force -ErrorAction SilentlyContinue
    $isReparse = ($null -ne $li) -and (($li.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)
    $resolved = Resolve-NormalizedPath $skillFile
    if (-not $isReparse -or -not (Test-Path -LiteralPath $skillFile -PathType Leaf) -or
        -not [string]::Equals($resolved, $canonReal, [StringComparison]::OrdinalIgnoreCase)) {
        $badLinks += "$($entry.Name)=$resolved(reparse=$isReparse)"
    }
}
if ($badLinks.Count -eq 0) {
    Write-Ok "harness skill junctions: antigravity,claude,codex -> $canonReal"
} else {
    Write-Fail ('harness skill junctions mismatch: ' + ($badLinks -join ', '))
}

# 5. Shadowing aside-browser stub checks (stub archiving is primary; skills.json is defense-in-depth)
$stubsFound = 0
foreach ($stub in @($agStub, $clStub, $gmStub, $cxStub)) {
    if ($null -ne (Get-Item -LiteralPath $stub -Force -ErrorAction SilentlyContinue)) {
        Write-Fail "shadowing stub present: $stub (run with -Install to archive)"
        $stubsFound++
    }
}
if ($stubsFound -eq 0) {
    Write-Ok 'no shadowing aside-browser stub in ~/.agents/skills, ~/.claude/skills, ~/.gemini/config/skills, or ~/.codex/skills'
}

try {
    $skCheck = Read-JsonObject -Path $skillsJson
    $excCheck = Get-JsonProp $skCheck 'exclude'
    $isArr = ($excCheck -is [System.Array])
    if ($isArr -and (@($excCheck) -contains 'aside-browser')) {
        Write-Ok 'antigravity skills.json excludes aside-browser'
    } else {
        Write-Fail "antigravity skills.json missing aside-browser exclusion array at $skillsJson"
    }
} catch {
    Write-Fail "antigravity skills.json unreadable: $($_.Exception.Message)"
}

# 6. Antigravity MCP registration
$targetBin = if ($null -ne $asideBin) { $asideBin } else { $defaultAside }
$agyFallbacks = @()
if ($null -ne $LocalAppData) {
    $agyFallbacks += (Join-Path (Join-Path (Join-Path $LocalAppData 'agy') 'bin') 'agy.exe')
}
$agyBin = Resolve-AppBinary -CmdName 'agy' -Fallbacks $agyFallbacks
$mcpConfig = Join-Path $geminiCfgDir 'mcp_config.json'

if ($Install) {
    if ($null -ne $agyBin) {
        [void](Invoke-ProcessUtf8 -FilePath $agyBin -Arguments @('mcp', 'add', 'aside', $targetBin, 'mcp') -TimeoutMs 15000)
    }
    try {
        $cfg = Read-JsonObject -Path $mcpConfig
        $servers = Get-JsonProp $cfg 'mcpServers'
        if ($null -eq $servers) {
            $servers = New-Object PSCustomObject
            Set-JsonProp $cfg 'mcpServers' $servers
        }
        $asideEntry = Get-JsonProp $servers 'aside'
        if ($null -eq $asideEntry) {
            $asideEntry = New-Object PSCustomObject
        }
        Set-JsonProp $asideEntry 'command' $targetBin
        Set-JsonProp $asideEntry 'args' @('mcp')
        Set-JsonProp $asideEntry 'disabled' $false
        $curTimeoutRaw = Get-JsonProp $asideEntry 'timeoutSeconds'
        $curTimeout = 0
        if ($null -ne $curTimeoutRaw) {
            [void][int]::TryParse([string]$curTimeoutRaw, [ref]$curTimeout)
        }
        if ($curTimeout -lt 600) {
            Set-JsonProp $asideEntry 'timeoutSeconds' 600
        }
        Set-JsonProp $servers 'aside' $asideEntry
        Write-JsonUtf8NoBom -Path $mcpConfig -Obj $cfg
    } catch {
        Write-Fail "failed updating mcp_config.json: $($_.Exception.Message)"
    }
}

if (Test-Path -LiteralPath $mcpConfig -PathType Leaf) {
    try {
        $cfg = Read-JsonObject -Path $mcpConfig
        $asideEntry = Get-JsonProp (Get-JsonProp $cfg 'mcpServers') 'aside'
        if ($null -eq $asideEntry) {
            Write-Fail 'antigravity mcp_config.json aside entry: MISSING (run with -Install)'
        } elseif ([bool](Get-JsonProp $asideEntry 'disabled')) {
            Write-Fail 'antigravity mcp_config.json aside entry: DISABLED (run with -Install)'
        } else {
            Write-Ok "antigravity mcp_config.json: command=$(Get-JsonProp $asideEntry 'command') timeoutSeconds=$(Get-JsonProp $asideEntry 'timeoutSeconds')"
        }
    } catch {
        Write-Fail "antigravity mcp_config.json unreadable: $($_.Exception.Message)"
    }
} else {
    Write-Fail "antigravity mcp_config.json not found at $mcpConfig"
}

if ($null -ne $agyBin) {
    $agList = Invoke-ProcessUtf8 -FilePath $agyBin -Arguments @('mcp', 'list') -TimeoutMs 15000
    if ($agList.StdOut -match '(?m)^aside\s+stdio\s+enabled\b') {
        Write-Ok 'agy mcp list: aside stdio enabled'
    } else {
        Write-Fail 'agy mcp list does not show aside enabled'
    }
}

# 7. Claude Code MCP registration
$claudeFallbacks = New-Object System.Collections.ArrayList
if ($null -ne $UserHome) {
    [void]$claudeFallbacks.Add((Join-Path (Join-Path (Join-Path $UserHome '.local') 'bin') 'claude.exe'))
}
if ($null -ne $AppData) {
    [void]$claudeFallbacks.Add((Join-Path (Join-Path $AppData 'npm') 'claude.cmd'))
}
if ($null -ne $UserHome) {
    [void]$claudeFallbacks.Add((Join-Path (Join-Path (Join-Path $UserHome '.local') 'bin') 'claude'))
}
$claudeBin = Resolve-AppBinary -CmdName 'claude' -Fallbacks ([string[]]$claudeFallbacks.ToArray([string]))
$claudeJson = Join-Path $UserHome '.claude.json'

if ($Install -and $null -ne $claudeBin) {
    $cg = Invoke-ProcessUtf8 -FilePath $claudeBin -Arguments @('mcp', 'get', 'aside') -TimeoutMs 15000
    if ($cg.ExitCode -ne 0) {
        [void](Invoke-ProcessUtf8 -FilePath $claudeBin -Arguments @('mcp', 'add', '-s', 'user', 'aside', '--', $targetBin, 'mcp') -TimeoutMs 15000)
    }
}

if ($null -ne $claudeBin) {
    if (Test-Path -LiteralPath $claudeJson -PathType Leaf) {
        try {
            $cj = Read-JsonObject -Path $claudeJson
            $ca = Get-JsonProp (Get-JsonProp $cj 'mcpServers') 'aside'
            if ($null -ne $ca) {
                $rawCaArgs = Get-JsonProp $ca 'args'
                $caArgs = @($rawCaArgs) -join ','
                Write-Ok "claude ~/.claude.json: command=$(Get-JsonProp $ca 'command') args=[$caArgs]"
            } else {
                Write-Fail 'claude ~/.claude.json aside entry: MISSING (run with -Install)'
            }
        } catch {
            Write-Fail "claude ~/.claude.json unreadable: $($_.Exception.Message)"
        }
    } else {
        Write-Fail "claude config not found at $claudeJson"
    }

    $cg = Invoke-ProcessUtf8 -FilePath $claudeBin -Arguments @('mcp', 'get', 'aside') -TimeoutMs 15000
    if ($cg.StdOut -match 'User config') {
        Write-Ok 'claude mcp get aside: User config registered'
    } else {
        Write-Fail 'claude mcp get aside missing or not user-scoped'
    }
} else {
    Write-Ok 'claude CLI not installed (skipped Claude Code checks)'
}

# 8. Codex MCP registration
$codexFallbacks = New-Object System.Collections.ArrayList
if ($null -ne $LocalAppData) {
    [void]$codexFallbacks.Add((Join-Path (Join-Path (Join-Path (Join-Path $LocalAppData 'Programs') 'OpenAI') 'Codex') 'bin\codex.exe'))
}
if ($null -ne $AppData) {
    [void]$codexFallbacks.Add((Join-Path (Join-Path $AppData 'npm') 'codex.cmd'))
}
$codexBin = Resolve-AppBinary -CmdName 'codex' -Fallbacks ([string[]]$codexFallbacks.ToArray([string]))
$codexToml = Join-Path (Join-Path $UserHome '.codex') 'config.toml'

if ($Install -and $null -ne $codexBin) {
    $xg = Invoke-ProcessUtf8 -FilePath $codexBin -Arguments @('mcp', 'get', 'aside') -TimeoutMs 15000
    if ($xg.ExitCode -ne 0) {
        [void](Invoke-ProcessUtf8 -FilePath $codexBin -Arguments @('mcp', 'add', 'aside', '--', $targetBin, 'mcp') -TimeoutMs 15000)
    }
}

if ($null -ne $codexBin) {
    if (Test-Path -LiteralPath $codexToml -PathType Leaf) {
        $tomlText = [IO.File]::ReadAllText($codexToml, [Text.Encoding]::UTF8)
        if ($tomlText -match '(?m)^\[mcp_servers\.aside\]\s*$') {
            Write-Ok 'codex ~/.codex/config.toml: [mcp_servers.aside] present'
        } else {
            Write-Fail 'codex ~/.codex/config.toml missing [mcp_servers.aside] (run with -Install)'
        }
    } else {
        Write-Fail "codex config not found at $codexToml"
    }

    $xg = Invoke-ProcessUtf8 -FilePath $codexBin -Arguments @('mcp', 'get', 'aside') -TimeoutMs 15000
    if ($xg.StdOut -match '(?m)^\s*enabled:\s*true\b') {
        Write-Ok 'codex mcp get aside: enabled: true'
    } else {
        Write-Fail 'codex mcp get aside missing or disabled'
    }
} else {
    Write-Ok 'codex CLI not installed (skipped Codex checks)'
}

# 9. Live aside mcp JSON-RPC probe
if ($null -ne $asideBin) {
    $reqs = @(
        '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"aside-doctor","version":"1.0"}}}',
        '{"jsonrpc":"2.0","method":"notifications/initialized"}',
        '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'
    )
    $payload = ($reqs -join "`n") + "`n"
    $pr = Invoke-ProcessUtf8 -FilePath $asideBin -Arguments @('mcp') -StdinText $payload -TimeoutMs 8000
    if ($pr.TimedOut) {
        Write-Fail 'aside mcp live probe failed: timeout'
    } else {
        $tools = New-Object System.Collections.ArrayList
        foreach ($line in ($pr.StdOut -split "`r?`n")) {
            $trimmed = $line.Trim()
            if (-not $trimmed) { continue }
            try { $msg = $trimmed | ConvertFrom-Json } catch { continue }
            if ((Get-JsonProp $msg 'id') -eq 2) {
                $res = Get-JsonProp $msg 'result'
                $resTools = Get-JsonProp $res 'tools'
                if ($null -ne $resTools) {
                    foreach ($t in @($resTools)) {
                        $tn = Get-JsonProp $t 'name'
                        if ($null -ne $tn -and -not $tools.Contains([string]$tn)) {
                            [void]$tools.Add([string]$tn)
                        }
                    }
                }
            }
        }
        $required = @('exec', 'repl', 'browser_profiles', 'memory_search')
        $missing = @($required | Where-Object { -not $tools.Contains($_) })
        if ($missing.Count -gt 0) {
            Write-Fail ('aside mcp live probe failed: missing=[' + ($missing -join ',') + '] got=[' + ($tools -join ',') + ']')
        } else {
            Write-Ok ('aside mcp live probe: tools=' + ($tools -join ','))
        }
    }
}

if ($script:Failures -gt 0) {
    exit 1
}
exit 0
