#requires -Version 5.1
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Import-Module (Join-Path $PSScriptRoot 'lib/EdaCli.psm1') -Force -DisableNameChecking

$git = Get-Command git -ErrorAction Stop
$installation = Get-EdaInstallation -RepositoryRoot $root
$doctor = Invoke-EdaCommand -Executable $installation.executable -Arguments @('doctor')
$mode = Invoke-EdaCommand -Executable $installation.executable -Arguments @('mode', 'query')
Assert-EdaBridge -Doctor $doctor -Mode $mode
$directory = Join-Path $root ('artifacts/bootstrap/' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $directory -Force
$report = [ordered]@{
    checkedAt = [DateTimeOffset]::Now.ToString('o')
    git = $git.Source
    powershell = $PSVersionTable.PSVersion.ToString()
    installation = $installation
    doctor = $doctor.value
    mode = $mode.value.mode
    repositoryRoot = $root
}
$json = ConvertTo-Json -InputObject $report -Depth 20
$path = Join-Path $directory 'environment.json'
[IO.File]::WriteAllText($path, $json, (New-Object Text.UTF8Encoding($false)))
Write-Output ("Detected {0} {1}; connected={2}; versionMatch={3}; mode={4}" -f
    $installation.distribution, $installation.version, $doctor.value.connected, $doctor.value.versionMatch, $mode.value.mode)
Write-Output "Environment report: $path"
