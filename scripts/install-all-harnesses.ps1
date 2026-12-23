Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Remove-PathSafe {
    param([Parameter(Mandatory = $true)][string]$LiteralPath)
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

$userHome = [Environment]::GetEnvironmentVariable('USERPROFILE')
if ([string]::IsNullOrWhiteSpace($userHome)) {
    $userHome = $HOME
}
if ([string]::IsNullOrWhiteSpace($userHome)) {
    [Console]::Error.WriteLine('Error: USERPROFILE/HOME is not set.')
    exit 1
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$pluginRoot = Split-Path -Parent $scriptDir
$srcSkill = Join-Path (Join-Path $pluginRoot 'skills') 'aside'
$skillsRoot = Join-Path (Join-Path $userHome '.agents') 'skills'
$destSkill = Join-Path $skillsRoot 'aside'

if (-not (Test-Path -LiteralPath (Join-Path $srcSkill 'SKILL.md') -PathType Leaf)) {
    [Console]::Error.WriteLine("Error: skill source not found at $srcSkill")
    exit 1
}

New-Item -ItemType Directory -Path $skillsRoot -Force | Out-Null
$destItem = Get-Item -LiteralPath $destSkill -Force -ErrorAction SilentlyContinue
if ($null -ne $destItem -and (($destItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)) {
    [IO.Directory]::Delete($destItem.FullName)
}
New-Item -ItemType Directory -Path $destSkill -Force | Out-Null

foreach ($name in @('SKILL.md', 'references', 'scripts')) {
    Remove-PathSafe -LiteralPath (Join-Path $destSkill $name)
}

Copy-Item -LiteralPath (Join-Path $srcSkill 'SKILL.md') -Destination (Join-Path $destSkill 'SKILL.md') -Force

$destRefs = Join-Path $destSkill 'references'
New-Item -ItemType Directory -Path $destRefs -Force | Out-Null
Get-ChildItem -LiteralPath (Join-Path $srcSkill 'references') -Force |
    Where-Object { $_.Name -ine 'builtin' } |
    ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $destRefs $_.Name) -Recurse -Force
    }
Remove-PathSafe -LiteralPath (Join-Path $destRefs 'builtin')

Copy-Item -LiteralPath (Join-Path $srcSkill 'scripts') -Destination (Join-Path $destSkill 'scripts') -Recurse -Force

$doctorPs1 = Join-Path (Join-Path $destSkill 'scripts') 'doctor.ps1'
& $doctorPs1 -Install
exit $LASTEXITCODE
