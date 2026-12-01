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

$hookPath = Join-Path $hooksDir 'post-commit'
$hookContent = @(
    '#!/bin/sh'
    'powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".automation/scripts/post-commit.ps1"'
    'exit 0'
) -join "`n"

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($hookPath, $hookContent + "`n", $utf8NoBom)

Write-Host "Installed post-commit hook at: $hookPath"
