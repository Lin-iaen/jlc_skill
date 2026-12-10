#requires -Version 5.1
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Import-Module (Join-Path $PSScriptRoot 'lib/EdaCli.psm1') -Force -DisableNameChecking
$output = Join-Path $root ('artifacts/cli/' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $output -Force
$results = New-Object 'System.Collections.Generic.List[object]'
$sessionId = $null
$openAttempted = $false
$failure = $null

function Save-Result([string]$Name, [string]$Description) {
    $results.Add([pscustomobject]@{ name = $Name; passed = $true; detail = $Description })
    Write-Output "PASS $Name - $Description"
}
function Run-Cli([string]$Name, [string[]]$CliArguments, [switch]$AllowInvalid) {
    Invoke-EdaCommand -Executable $script:cli -Arguments $CliArguments `
        -OutputFile (Join-Path $script:output ($Name + '.json')) -AllowValidationFailure:$AllowInvalid
}

try {
    $installation = Get-EdaInstallation -RepositoryRoot $root
    $cli = $installation.executable
    $doctor = Run-Cli 'doctor' @('doctor')
    $mode = Run-Cli 'mode' @('mode', 'query')
    Assert-EdaBridge -Doctor $doctor -Mode $mode
    Save-Result 'bridge' ("connected; CLI/bridge versions match; mode=" + $mode.value.mode)

    # Re-read installed signatures before relying on version-bound API / format fields.
    $null = Run-Cli 'api-search' @('doc', 'api', '--search', 'getEditorCurrentVersion')
    foreach ($method in @('getEditorCurrentVersion', 'isClient', 'isHalfOfflineMode')) {
        $null = Run-Cli ('api-' + $method) @('doc', 'api', '--class-name', 'SYS_Environment', '--method-name', $method)
    }
    foreach ($type in @('TDocHead', 'TMSheet', 'TSchCanvas')) {
        $null = Run-Cli ('format-' + $type) @('doc', 'format', '--class-name', $type)
    }

    $valid = Run-Cli 'valid-format' @('format', 'validate', '--file', (Join-Path $root 'tests/fixtures/minimal-valid.esch2'))
    if ($valid.value.ok -ne $true -or $valid.value.summary.error -ne 0) { throw 'Valid fixture failed.' }
    Save-Result 'valid-format' 'nested value.ok=true; zero errors (not a full project or an electrical validation)'

    $invalid = Run-Cli 'invalid-format' @('format', 'validate', '--file', (Join-Path $root 'tests/fixtures/missing-origin-y.esch2')) -AllowInvalid
    $missingOrigin = @($invalid.value.problems | Where-Object { $_.code -eq 'SCHEMA_REQUIRED' -and $_.field -eq 'originY' })
    if ($invalid.value.ok -ne $false -or $invalid.value.summary.error -lt 1 -or $missingOrigin.Count -eq 0) {
        throw 'Invalid fixture was not rejected with the expected missing originY error.'
    }
    Save-Result 'invalid-format' 'missing originY rejected even though process exit=0 and top-level ok=true'

    $before = Run-Cli 'sessions-before' @('session', 'list')
    $openAttempted = $true
    $opened = Run-Cli 'open' @('open', '--headless', 'true')
    if (-not $opened.value.sessionId) { throw 'Open returned no session id; inspect open.json before retrying.' }
    $sessionId = [string]$opened.value.sessionId
    if ($opened.value.headless -ne $true) { throw 'Expected an isolated hidden session.' }
    $runtime = Run-Cli 'runtime' @('invoke', '--session', $sessionId, '--code-file', (Join-Path $root 'tests/runtime-probe.js'))
    if ($runtime.value.isClient -ne $true -or -not $runtime.value.version) { throw 'Runtime probe failed.' }
    if (-not $installation.version.StartsWith([string]$runtime.value.version + '.')) {
        throw 'CLI and editor runtime semantic versions differ.'
    }
    Save-Result 'runtime' ('desktop invocation succeeded; version=' + $runtime.value.version)
} catch {
    $failure = $_.Exception.Message
    Write-Warning $failure
} finally {
    if ($openAttempted -and -not $sessionId) {
        # An unknown open result is not proof that no window was created.
        # Diff only: without an attributed sessionId, never destroy another caller's session.
        try {
            $unknown = Run-Cli 'sessions-open-unknown' @('session', 'list')
            $previousIds = @($before.value | ForEach-Object { $_.sessionId })
            $candidates = @($unknown.value | Where-Object {
                $_.sessionId -notin $previousIds -and $_.origin -eq 'cli' -and
                $_.headless -eq $true -and $_.status -ne 'closed'
            } | Select-Object sessionId, origin, headless, status, path)
            $recovery = [ordered]@{
                cleanupVerified = $false
                candidates = $candidates
                instruction = 'Open result unknown. Check open.json and session list; identify ownership before manually closing a session. No unattributed session was closed. A late open may appear after this snapshot.'
            }
            $recoveryPath = Join-Path $output 'cleanup-recovery.json'
            [IO.File]::WriteAllText($recoveryPath, (ConvertTo-Json -InputObject $recovery -Depth 10), (New-Object Text.UTF8Encoding($false)))
            $failure = ((@($failure, ('Open result unknown; cleanup UNVERIFIED. Review ' + $recoveryPath)) | Where-Object { $_ }) -join '; ')
        } catch {
            $failure = ((@($failure, ('Open result unknown; cleanup UNVERIFIED; session audit failed: ' + $_.Exception.Message)) | Where-Object { $_ }) -join '; ')
        }
    }
    if ($sessionId) {
        try {
            $null = Run-Cli 'close' @('session', 'close', '--session', $sessionId, '--destroy')
            $after = Run-Cli 'sessions-after' @('session', 'list')
            $remaining = @($after.value | Where-Object { $_.sessionId -eq $sessionId -and $_.status -ne 'closed' })
            if ($remaining.Count -gt 0) { throw 'Created session still appears active after close.' }
            foreach ($userSession in @($before.value | Where-Object { $_.origin -eq 'user' })) {
                $unchanged = @($after.value | Where-Object { $_.sessionId -eq $userSession.sessionId -and $_.status -ne 'closed' })
                if ($unchanged.Count -eq 0) { throw 'A pre-existing user session is no longer active.' }
            }
            Save-Result 'cleanup' 'created session closed with --destroy; pre-existing user sessions retained'
        } catch {
            $failure = ((@($failure, $_.Exception.Message) | Where-Object { $_ }) -join '; ')
        }
    }
    $report = [ordered]@{
        checkedAt = [DateTimeOffset]::Now.ToString('o')
        passed = ($null -eq $failure)
        error = $failure
        results = @($results.ToArray())
        outputDirectory = $output
    }
    [IO.File]::WriteAllText((Join-Path $output 'summary.json'), (ConvertTo-Json -InputObject $report -Depth 20), (New-Object Text.UTF8Encoding($false)))
    Write-Output "CLI test report: $output"
}
if ($failure) { throw $failure }
