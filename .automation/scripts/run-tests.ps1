[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('generated', 'regression')]
    [string]$Label,

    [string[]]$TestFiles = @(),

    [Parameter(Mandatory = $true)]
    [string]$RunDir,

    [Parameter(Mandatory = $true)]
    [string]$FrontendDir,

    [Parameter(Mandatory = $true)]
    [string]$BaseUrl,

    [string]$RegressionSubdir = 'tests/regression'
)

$ErrorActionPreference = 'Continue'

$statusPath = Join-Path $RunDir "$Label-status.json"
$outputPath = Join-Path $RunDir "$Label-output.txt"
$jsonResultsDest = Join-Path $RunDir "$Label-results.json"

function Write-RunStatus {
    param(
        [string]$Status,
        [int]$Passed = 0,
        [int]$Failed = 0,
        [int]$Skipped = 0,
        [int]$Flaky = 0,
        [int]$ExitCode = 0,
        [string]$Message = ''
    )
    $payload = [ordered]@{
        label     = $Label
        status    = $Status
        passed    = $Passed
        failed    = $Failed
        skipped   = $Skipped
        flaky     = $Flaky
        exitCode  = $ExitCode
        message   = $Message
        timestamp = (Get-Date).ToString('o')
    }
    $payload | ConvertTo-Json -Depth 4 | Set-Content -Path $statusPath -Encoding UTF8
}

try {
    $null = Invoke-WebRequest -Uri $BaseUrl -UseBasicParsing -TimeoutSec 5 -ErrorAction Stop
} catch {
    $msg = "Environment unavailable: $BaseUrl did not respond ($($_.Exception.Message))"
    $msg | Set-Content -Path $outputPath -Encoding UTF8
    Write-RunStatus -Status 'environment-unavailable' -ExitCode 0 -Message $msg
    return
}

$pwArgs = @('playwright', 'test')
if ($Label -eq 'generated') {
    if ($TestFiles.Count -eq 0) {
        Write-RunStatus -Status 'passed' -Message 'No generated test files to run'
        return
    }
    $pwArgs += $TestFiles
} else {
    $pwArgs += $RegressionSubdir
}
$pwArgs += @('--headed')

Push-Location $FrontendDir
try {
    $env:CF_BASE_URL = $BaseUrl
    $env:PLAYWRIGHT_JSON_OUTPUT_NAME = $jsonResultsDest
    $rawOut = & npx.cmd @pwArgs 2>&1
    $exitCode = $LASTEXITCODE
    ($rawOut | Out-String) | Set-Content -Path $outputPath -Encoding UTF8

    $defaultJson = Join-Path $FrontendDir 'test-results\results.json'
    if (-not (Test-Path $jsonResultsDest) -and (Test-Path $defaultJson)) {
        Copy-Item -Path $defaultJson -Destination $jsonResultsDest -Force
    }

    $htmlReportSrc = Join-Path $FrontendDir 'playwright-report'
    $htmlReportDest = Join-Path $RunDir "playwright-report-$Label"
    if (Test-Path $htmlReportSrc) {
        if (Test-Path $htmlReportDest) { Remove-Item -Path $htmlReportDest -Recurse -Force -ErrorAction SilentlyContinue }
        Copy-Item -Path $htmlReportSrc -Destination $htmlReportDest -Recurse -Force
    }
} finally {
    Pop-Location
}

$passed = 0
$failed = 0
$skipped = 0
$flaky = 0

if (Test-Path $jsonResultsDest) {
    try {
        $report = Get-Content -Path $jsonResultsDest -Raw | ConvertFrom-Json
        if ($report.stats) {
            $passed = [int]($report.stats.expected | ForEach-Object { $_ })
            $failed = [int]($report.stats.unexpected | ForEach-Object { $_ })
            $skipped = [int]($report.stats.skipped | ForEach-Object { $_ })
            $flaky = [int]($report.stats.flaky | ForEach-Object { $_ })
        }
    } catch {
        Write-RunStatus -Status 'runner-error' -ExitCode $exitCode -Message "Failed to parse Playwright JSON: $($_.Exception.Message)"
        return
    }

    if ($failed -gt 0 -or $exitCode -ne 0) {
        $finalStatus = if ($failed -gt 0) { 'tests-failed' } else { 'runner-error' }
        Write-RunStatus -Status $finalStatus -Passed $passed -Failed $failed -Skipped $skipped -Flaky $flaky -ExitCode $exitCode -Message "Playwright finished with status $finalStatus"
    } else {
        Write-RunStatus -Status 'passed' -Passed $passed -Failed $failed -Skipped $skipped -Flaky $flaky -ExitCode 0 -Message 'All tests passed'
    }
} else {
    if ($exitCode -eq 0) {
        Write-RunStatus -Status 'passed' -ExitCode 0 -Message 'Playwright exited 0 (no JSON report generated)'
    } else {
        Write-RunStatus -Status 'runner-error' -ExitCode $exitCode -Message "Playwright exited with code $exitCode and produced no JSON results"
    }
}
