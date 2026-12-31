<#
.SYNOPSIS
    Synchronizes or verifies shared plugin assets from src/ to Antigravity, Claude code, and Codex targets.

.DESCRIPTION
    Single Source of Truth (SSOT) sync script for BR-ST-Plugin.
    - Default mode: mirrors src/skills, src/rules/AGENTS.md, and src/assets/logo.png to all target bundles.
    - -Check mode: verifies all target bundles match src/ without modifying files (exits non-zero on drift),
      and checks that version numbers match across all three plugin.json manifests.

.EXAMPLE
    .\scripts\sync.ps1
    .\scripts\sync.ps1 -Check
#>
[CmdletBinding()]
param(
    [switch]$Check
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$SrcRoot = Join-Path $RepoRoot 'src'
$SrcSkills = Join-Path $SrcRoot 'skills'
$SrcRules = Join-Path $SrcRoot 'rules\AGENTS.md'
$SrcLogo = Join-Path $SrcRoot 'assets\logo.png'

$Targets = @(
    @{
        Name     = 'Antigravity'
        Skills   = Join-Path $RepoRoot 'Antigravity\br-automation-st\skills'
        Rules    = Join-Path $RepoRoot 'Antigravity\br-automation-st\rules\AGENTS.md'
        Logo     = Join-Path $RepoRoot 'Antigravity\br-automation-st\assets\logo.png'
        Manifest = Join-Path $RepoRoot 'Antigravity\br-automation-st\plugin.json'
    },
    @{
        Name     = 'Claude code'
        Skills   = Join-Path $RepoRoot 'Claude code\br-automation-st\skills'
        Rules    = Join-Path $RepoRoot 'Claude code\br-automation-st\CLAUDE.md'
        Logo     = $null
        Manifest = Join-Path $RepoRoot 'Claude code\br-automation-st\.claude-plugin\plugin.json'
    },
    @{
        Name     = 'Codex'
        Skills   = Join-Path $RepoRoot 'Codex\br-automation-st\skills'
        Rules    = Join-Path $RepoRoot 'Codex\br-automation-st\AGENTS.md'
        Logo     = Join-Path $RepoRoot 'Codex\br-automation-st\assets\logo.png'
        Manifest = Join-Path $RepoRoot 'Codex\br-automation-st\.codex-plugin\plugin.json'
    }
)

function Get-RelativeFileMap {
    param([string]$RootDir)

    $map = @{}
    if (-not (Test-Path $RootDir)) {
        return $map
    }

    $prefix = (Resolve-Path $RootDir).Path.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    Get-ChildItem -Path $RootDir -Recurse -File | ForEach-Object {
        $rel = $_.FullName.Substring($prefix.Length).Replace('\', '/')
        $map[$rel] = $_.FullName
    }
    return $map
}

function Compare-FilePair {
    param(
        [string]$SourcePath,
        [string]$TargetPath,
        [string]$Label,
        [System.Collections.Generic.List[string]]$Errors
    )

    if (-not (Test-Path $TargetPath)) {
        $Errors.Add("MISSING: $Label")
        return
    }

    $srcHash = (Get-FileHash -Path $SourcePath -Algorithm SHA256).Hash
    $dstHash = (Get-FileHash -Path $TargetPath -Algorithm SHA256).Hash
    if ($srcHash -ne $dstHash) {
        $Errors.Add("DIFF:    $Label")
    }
}

if (-not (Test-Path $SrcRoot)) {
    throw "Source directory not found: $SrcRoot"
}

if ($Check) {
    $errors = [System.Collections.Generic.List[string]]::new()
    $srcSkillMap = Get-RelativeFileMap -RootDir $SrcSkills

    foreach ($t in $Targets) {
        # Verify rules file
        Compare-FilePair -SourcePath $SrcRules -TargetPath $t.Rules -Label "$($t.Name) rules ($(Split-Path $t.Rules -Leaf))" -Errors $errors

        # Verify logo file when applicable
        if ($t.Logo) {
            Compare-FilePair -SourcePath $SrcLogo -TargetPath $t.Logo -Label "$($t.Name) logo (assets/logo.png)" -Errors $errors
        }

        # Verify skills directory (missing, modified, and extra files)
        $dstSkillMap = Get-RelativeFileMap -RootDir $t.Skills
        foreach ($rel in $srcSkillMap.Keys | Sort-Object) {
            $dstPath = Join-Path $t.Skills ($rel.Replace('/', [IO.Path]::DirectorySeparatorChar))
            Compare-FilePair -SourcePath $srcSkillMap[$rel] -TargetPath $dstPath -Label "$($t.Name) skills/$rel" -Errors $errors
        }

        foreach ($rel in $dstSkillMap.Keys | Sort-Object) {
            if (-not $srcSkillMap.ContainsKey($rel)) {
                $errors.Add("EXTRA:   $($t.Name) skills/$rel (not in src/skills)")
            }
        }
    }

    # Verify manifest versions match across all three targets
    $versions = @{}
    foreach ($t in $Targets) {
        if (-not (Test-Path $t.Manifest)) {
            $errors.Add("MISSING: $($t.Name) manifest ($($t.Manifest))")
        } else {
            $json = Get-Content -Raw -Path $t.Manifest | ConvertFrom-Json
            $versions[$t.Name] = [string]$json.version
        }
    }

    $uniqueVersions = @($versions.Values | Select-Object -Unique)
    if ($uniqueVersions.Count -gt 1) {
        $detail = ($versions.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ', '
        $errors.Add("VERSION MISMATCH across plugin.json manifests: $detail")
    }

    if ($errors.Count -gt 0) {
        Write-Host "Sync verification FAILED ($($errors.Count) issue(s)):" -ForegroundColor Red
        foreach ($err in $errors) {
            Write-Host "  - $err" -ForegroundColor Red
        }
        Write-Host "Run '.\scripts\sync.ps1' to synchronize targets from src/." -ForegroundColor Yellow
        exit 1
    }

    Write-Host "Sync verification PASSED: All 3 targets match src/ (version $($uniqueVersions[0]))." -ForegroundColor Green
    exit 0
}

# Sync mode
foreach ($t in $Targets) {
    # Sync rules
    $rulesDir = Split-Path -Parent $t.Rules
    New-Item -ItemType Directory -Force -Path $rulesDir | Out-Null
    Copy-Item -Path $SrcRules -Destination $t.Rules -Force

    # Sync logo
    if ($t.Logo) {
        $logoDir = Split-Path -Parent $t.Logo
        New-Item -ItemType Directory -Force -Path $logoDir | Out-Null
        Copy-Item -Path $SrcLogo -Destination $t.Logo -Force
    }

    # Mirror skills directory cleanly
    if (Test-Path $t.Skills) {
        Remove-Item -Path $t.Skills -Recurse -Force
    }
    New-Item -ItemType Directory -Force -Path $t.Skills | Out-Null
    Copy-Item -Path (Join-Path $SrcSkills '*') -Destination $t.Skills -Recurse -Force

    Write-Host "Synced: $($t.Name)" -ForegroundColor Cyan
}

Write-Host "Sync complete. Run '.\scripts\sync.ps1 -Check' to verify." -ForegroundColor Green
