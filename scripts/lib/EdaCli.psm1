Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function ConvertTo-WindowsArgument {
    param([AllowEmptyString()][string]$Value)
    if ($Value -ne '' -and $Value -notmatch '[\s"]') { return $Value }
    $escaped = [regex]::Replace($Value, '(\\*)"', '$1$1\"')
    $escaped = [regex]::Replace($escaped, '(\\+)$', '$1$1')
    return '"' + $escaped + '"'
}

function Invoke-CapturedProcess {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Executable,
        [string[]]$Arguments = @(),
        [ValidateRange(1, 300)][int]$TimeoutSeconds = 120
    )
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $Executable
    $info.Arguments = ($Arguments | ForEach-Object { ConvertTo-WindowsArgument $_ }) -join ' '
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = New-Object Text.UTF8Encoding($false)
    $info.StandardErrorEncoding = New-Object Text.UTF8Encoding($false)
    $process = New-Object Diagnostics.Process
    $process.StartInfo = $info
    try {
        if (-not $process.Start()) { throw "Cannot start $Executable" }
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
            $process.Kill()
            $process.WaitForExit()
            throw 'CLI process timed out. Editor-side work may still be running; inspect sessions before retrying side effects.'
        }
        [pscustomobject]@{
            ExitCode = $process.ExitCode
            StdOut = $stdout.GetAwaiter().GetResult()
            StdErr = $stderr.GetAwaiter().GetResult()
        }
    } finally { $process.Dispose() }
}

function Read-CliEnvelope {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Result, [switch]$AllowValidationFailure)
    try { $data = ConvertFrom-Json -InputObject $Result.StdOut -ErrorAction Stop }
    catch { throw "CLI returned no valid JSON (exit $($Result.ExitCode)): $($Result.StdErr)" }
    if ($null -eq $data -or $data -isnot [pscustomobject]) {
        throw 'CLI response must contain a boolean top-level ok.'
    }
    $topOk = $data.PSObject.Properties['ok']
    if ($null -eq $topOk -or $topOk.Value -isnot [bool]) {
        throw 'CLI response must contain a boolean top-level ok.'
    }
    if (-not $data.ok) {
        $detail = ConvertTo-Json -InputObject $data -Depth 20 -Compress
        throw "CLI failed (exit $($Result.ExitCode)): $detail"
    }
    if ($Result.ExitCode -ne 0) { throw "CLI process exited $($Result.ExitCode): $($Result.StdErr)" }
    $valueProperty = $data.PSObject.Properties['value']
    if ($null -ne $valueProperty -and $null -ne $valueProperty.Value) {
        $innerOk = $valueProperty.Value.PSObject.Properties['ok']
        if ($null -ne $innerOk -and $innerOk.Value -is [bool] -and
            $innerOk.Value -eq $false -and -not $AllowValidationFailure) {
            throw ('CLI business/validation result failed: ' + (ConvertTo-Json -InputObject $valueProperty.Value -Depth 20 -Compress))
        }
    }
    return $data
}

function Get-EdaInstallation {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$RepositoryRoot)
    $detector = Join-Path $RepositoryRoot '.agents/skills/easyeda-cli/scripts/detect-easyeda-cli.ps1'
    if (-not (Test-Path -LiteralPath $detector -PathType Leaf)) {
        throw 'Official Skill submodule missing. Run: git submodule update --init --recursive'
    }
    $result = Invoke-CapturedProcess -Executable 'powershell.exe' -Arguments @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $detector
    ) -TimeoutSeconds 180
    if ($result.ExitCode -ne 0) { throw "Official detector failed: $($result.StdErr) $($result.StdOut)" }
    $detected = ConvertFrom-Json -InputObject $result.StdOut
    if (-not $detected.ok) { throw 'Install the official desktop client manually (CLI requires v4.1.70+).' }
    if ($detected.ambiguous) { throw 'Both editions are installed. Select one explicitly before using this wrapper.' }
    foreach ($warning in $detected.warnings) { Write-Warning $warning }
    if ($detected.selected.cliCapable -ne $true) { throw 'Official detector could not verify CLI support.' }
    if ($detected.version -notmatch '^(\d+)\.(\d+)\.(\d+)') { throw 'Cannot parse CLI version.' }
    $version = [version]::new([int]$Matches[1], [int]$Matches[2], [int]$Matches[3])
    if ($version -lt [version]'4.1.70') { throw 'Desktop client is too old for the CLI.' }
    return $detected
}

function Invoke-EdaCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Executable,
        [Parameter(Mandatory)][string[]]$Arguments,
        [string]$OutputFile,
        [switch]$AllowValidationFailure
    )
    $result = Invoke-CapturedProcess -Executable $Executable -Arguments $Arguments
    if ($OutputFile) {
        [IO.File]::WriteAllText($OutputFile, $result.StdOut, (New-Object Text.UTF8Encoding($false)))
        if ($result.StdErr) { [IO.File]::WriteAllText("$OutputFile.stderr.log", $result.StdErr, (New-Object Text.UTF8Encoding($false))) }
    }
    Read-CliEnvelope -Result $result -AllowValidationFailure:$AllowValidationFailure
}

function Assert-EdaBridge {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Doctor, [Parameter(Mandatory)]$Mode)
    if ($Doctor.value.connected -ne $true) { throw 'Editor bridge disconnected. Open the desktop client manually.' }
    if ($Doctor.value.versionMatch -ne $true) { throw 'CLI and bridge versions differ. Restart the desktop client manually.' }
    if ($Mode.value.mode -notin @('ONLINE', 'HALF_OFFLINE', 'OFFLINE')) { throw 'Unknown editor mode.' }
}

Export-ModuleMember -Function Invoke-CapturedProcess, Read-CliEnvelope, Get-EdaInstallation, Invoke-EdaCommand, Assert-EdaBridge
