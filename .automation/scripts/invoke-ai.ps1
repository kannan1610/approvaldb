[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$PromptPath,

    [Parameter(Mandatory = $true)]
    [string]$RunDir,

    [Parameter(Mandatory = $true)]
    [string]$RepoRoot,

    [int]$TimeoutSeconds = 300
)

$ErrorActionPreference = 'Continue'

$statusPath = Join-Path $RunDir 'ai-status.json'
$outputPath = Join-Path $RunDir 'agent-output.txt'

function Write-AiStatus {
    param([string]$Status, [string]$Message, [int]$ExitCode = -1)
    $payload = [ordered]@{
        status    = $Status
        message   = $Message
        exitCode  = $ExitCode
        timestamp = (Get-Date).ToString('o')
    }
    $payload | ConvertTo-Json -Depth 4 | Set-Content -Path $statusPath -Encoding UTF8
}

$agyCmd = Get-Command 'agy' -ErrorAction SilentlyContinue
if (-not $agyCmd) {
    "agy CLI was not found on PATH." | Set-Content -Path $outputPath -Encoding UTF8
    Write-AiStatus -Status 'ai-cli-missing' -Message 'agy CLI not found on PATH' -ExitCode 127
    return
}

$agyExe = $agyCmd.Source
$relPromptPath = $PromptPath
if ($PromptPath.StartsWith($RepoRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
    $relPromptPath = $PromptPath.Substring($RepoRoot.Length + 1) -replace '\\', '/'
}
$promptInstruction = "Read and follow all instructions in $relPromptPath"

$maxAttempts = 2
for ($attempt = 1; $attempt -le $maxAttempts; $attempt++) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $agyExe
    $psi.WorkingDirectory = $RepoRoot
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.Arguments = "-p `"$promptInstruction`" --effort medium --disable-slash-commands --output-format text --dangerously-skip-permissions"

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi

    try {
        [void]$proc.Start()
        # Close stdin immediately so agy never blocks waiting for interactive input.
        $proc.StandardInput.Close()

        $stdoutTask = $proc.StandardOutput.ReadToEndAsync()
        $stderrTask = $proc.StandardError.ReadToEndAsync()

        $finished = $proc.WaitForExit($TimeoutSeconds * 1000)
        if (-not $finished) {
            try { $proc.Kill() } catch {}
            $partialOut = ($stdoutTask.GetAwaiter().GetResult() + "`r`n" + $stderrTask.GetAwaiter().GetResult()).Trim()
            $partialOut | Set-Content -Path $outputPath -Encoding UTF8
            if ($attempt -lt $maxAttempts) {
                Start-Sleep -Seconds 2
                continue
            }
            Write-AiStatus -Status 'ai-timeout' -Message "agy timed out after $TimeoutSeconds seconds (attempts=$attempt)" -ExitCode 124
            return
        }

        # Ensure async stream readers flush after process exit.
        $proc.WaitForExit()
        $stdout = $stdoutTask.GetAwaiter().GetResult()
        $stderr = $stderrTask.GetAwaiter().GetResult()
        $outputText = @($stdout, $stderr) -join "`r`n"
        $outputText.Trim() | Set-Content -Path $outputPath -Encoding UTF8

        $exitCode = $proc.ExitCode
        if ($exitCode -ne 0) {
            if ($outputText -match '(?i)(auth|login|unauthorized|not authenticated|401)') {
                Write-AiStatus -Status 'ai-auth-required' -Message 'agy authentication required' -ExitCode $exitCode
                return
            }
            if ($attempt -lt $maxAttempts) {
                Start-Sleep -Seconds 2
                continue
            }
            Write-AiStatus -Status 'ai-failed' -Message "agy exited with code $exitCode (attempts=$attempt)" -ExitCode $exitCode
            return
        }

        Write-AiStatus -Status 'ai-completed' -Message "agy completed successfully (attempt=$attempt)" -ExitCode 0
        return
    } finally {
        $proc.Dispose()
    }
}
