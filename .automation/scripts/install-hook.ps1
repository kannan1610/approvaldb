[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$repoRoot = (git rev-parse --show-toplevel 2>$null)
if (-not $repoRoot) {
    $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
}

$hooksDir = Join-Path $repoRoot '.git\hooks'
if (-not (Test-Path $hooksDir)) {
    throw "Git hooks directory not found at $hooksDir. Is this a git repository?"
}

$postHookPath = Join-Path $hooksDir 'post-commit'
$postHookContent = @(
    '#!/bin/sh'
    'powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".automation/scripts/post-commit.ps1"'
    'exit 0'
) -join "`n"

$preHookPath = Join-Path $hooksDir 'pre-commit'
$preHookContent = @(
    '#!/bin/sh'
    'powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".automation/scripts/pre-commit-sync.ps1"'
    'exit 0'
) -join "`n"

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($postHookPath, $postHookContent + "`n", $utf8NoBom)
[System.IO.File]::WriteAllText($preHookPath, $preHookContent + "`n", $utf8NoBom)

Write-Host "Installed post-commit hook at: $postHookPath"
Write-Host "Installed pre-commit hook at: $preHookPath"
