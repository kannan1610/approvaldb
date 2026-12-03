[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$repoRoot = (git rev-parse --show-toplevel 2>$null)
if (-not $repoRoot) {
    $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
}
Set-Location $repoRoot

$configPath = Join-Path $repoRoot '.automation\automation.json'
$config = Get-Content -Path $configPath -Raw | ConvertFrom-Json

$stagedRaw = @(git diff --cached --name-status --diff-filter=AM)
$newSourceFiles = New-Object System.Collections.Generic.List[string]
$modifiedSourceFiles = New-Object System.Collections.Generic.List[string]

foreach ($entry in $stagedRaw) {
    if ([string]::IsNullOrWhiteSpace($entry)) { continue }
    $parts = $entry -split "`t"
    $statusCode = $parts[0].Trim()
    $file = if ($parts.Count -ge 3) { $parts[2] } else { $parts[1] }
    if ([string]::IsNullOrWhiteSpace($file)) { continue }
    $normPath = ($file.Trim() -replace '\\', '/')

    $isIgnored = $false
    foreach ($folder in $config.ignoredFolders) {
        $prefix = ($folder -replace '\\', '/').TrimEnd('/') + '/'
        if ($normPath.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
            $isIgnored = $true
            break
        }
    }
    if ($isIgnored) { continue }

    $ext = [System.IO.Path]::GetExtension($normPath).ToLowerInvariant()
    if ($config.relevantExtensions -contains $ext) {
        if ($statusCode.StartsWith('A')) {
            $newSourceFiles.Add($normPath)
        } elseif ($statusCode.StartsWith('M')) {
            $modifiedSourceFiles.Add($normPath)
        }
    }
}

if ($newSourceFiles.Count -eq 0 -and $modifiedSourceFiles.Count -eq 0) {
    exit 0
}

$agyCmd = Get-Command 'agy' -ErrorAction SilentlyContinue
if (-not $agyCmd) {
    Write-Warning '[pre-commit-sync] agy CLI not found on PATH; skipping automatic routes/skills sync.'
    exit 0
}

$basePromptPath = Join-Path $repoRoot '.automation\prompts\sync-new-files.md'
if (-not (Test-Path $basePromptPath)) {
    exit 0
}

$syncDir = Join-Path $repoRoot '.automation\runs\.pre-commit-sync'
if (-not (Test-Path $syncDir)) {
    New-Item -ItemType Directory -Path $syncDir -Force | Out-Null
}

$promptPath = Join-Path $syncDir 'prompt.md'
$basePrompt = Get-Content -Path $basePromptPath -Raw
$addedListMd = if ($newSourceFiles.Count -gt 0) {
    ($newSourceFiles | ForEach-Object { "- ``$_``" }) -join "`n"
} else {
    '- *(none)*'
}
$modifiedListMd = if ($modifiedSourceFiles.Count -gt 0) {
    ($modifiedSourceFiles | ForEach-Object { "- ``$_``" }) -join "`n"
} else {
    '- *(none)*'
}

$stagedDiffPath = Join-Path $syncDir 'staged.diff'
$stagedDiffNote = ''
if ($modifiedSourceFiles.Count -gt 0) {
    $diffArgs = @('diff', '--cached', '--') + $modifiedSourceFiles.ToArray()
    $diffText = (git @diffArgs) -join "`n"
    $maxBytes = if ($config.maxDiffKB) { [int]$config.maxDiffKB * 1024 } else { 122880 }
    if ($diffText.Length -gt $maxBytes) {
        $diffText = $diffText.Substring(0, $maxBytes) + "`n`n[TRUNCATED]"
    }
    $diffText | Set-Content -Path $stagedDiffPath -Encoding UTF8
    $stagedDiffNote = "`nStaged diff for modified files: ``.automation/runs/.pre-commit-sync/staged.diff``"
} elseif (Test-Path $stagedDiffPath) {
    Remove-Item -Path $stagedDiffPath -Force -ErrorAction SilentlyContinue
}

$fullPrompt = @"
$($basePrompt.TrimEnd())

---

## Staged Files Context

### Newly Added Files
$addedListMd

### Modified Files
$modifiedListMd$stagedDiffNote
"@

$fullPrompt | Set-Content -Path $promptPath -Encoding UTF8

$relPromptPath = '.automation/runs/.pre-commit-sync/prompt.md'
$instruction = "Read and follow all instructions in $relPromptPath"

Write-Host "[pre-commit-sync] Detected $($newSourceFiles.Count) new and $($modifiedSourceFiles.Count) modified file(s). Checking & syncing skills..."

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $agyCmd.Source
$psi.WorkingDirectory = $repoRoot
$psi.UseShellExecute = $false
$psi.CreateNoWindow = $true
$psi.RedirectStandardInput = $true
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.Arguments = "-p `"$instruction`" --effort low --disable-slash-commands --output-format text --dangerously-skip-permissions"

$proc = New-Object System.Diagnostics.Process
$proc.StartInfo = $psi

try {
    [void]$proc.Start()
    $proc.StandardInput.Close()
    $stdoutTask = $proc.StandardOutput.ReadToEndAsync()
    $stderrTask = $proc.StandardError.ReadToEndAsync()

    $timeoutMs = 180000
    if (-not $proc.WaitForExit($timeoutMs)) {
        try { $proc.Kill() } catch {}
        Write-Warning '[pre-commit-sync] Timed out syncing routes/skills; continuing commit.'
        exit 0
    }
    $proc.WaitForExit()
    $out = ($stdoutTask.GetAwaiter().GetResult() + "`r`n" + $stderrTask.GetAwaiter().GetResult()).Trim()
    $out | Set-Content -Path (Join-Path $syncDir 'output.txt') -Encoding UTF8
} finally {
    $proc.Dispose()
}

# Stage any updated skill, route, or layout files into this commit.
$syncTargets = @(
    '.agents/skills/project-routes/SKILL.md',
    '.agents/skills/project-repo/SKILL.md',
    '.agents/skills/ui-breakpoint-testing/SKILL.md',
    'config/routes.cfm',
    'frontend/src/App.jsx',
    'frontend/src/components/Layout.jsx'
)

foreach ($target in $syncTargets) {
    if (Test-Path (Join-Path $repoRoot $target)) {
        $changed = git status --porcelain -- $target
        if ($changed) {
            git add -- $target
            Write-Host "[pre-commit-sync] Staged updated $target"
        }
    }
}

exit 0
