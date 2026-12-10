#requires -Version 5.1
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib/EdaCli.psm1') -Force -DisableNameChecking
$count = 0
function Assert-Throws([scriptblock]$Action, [string]$Label) {
    $thrown = $false
    try { $null = & $Action } catch { $thrown = $true }
    if (-not $thrown) { throw "Expected failure: $Label" }
    $script:count++
    Write-Output "PASS $Label"
}
function New-Response([string]$Json, [int]$ExitCode = 0) {
    [pscustomobject]@{ ExitCode = $ExitCode; StdOut = $Json; StdErr = '' }
}
$good = Read-CliEnvelope -Result (New-Response '{"ok":true,"value":{"answer":42}}')
if ($good.value.answer -ne 42) { throw 'Valid JSON envelope lost data.' }; $count++
foreach ($json in @('{"ok":true,"value":{}}', '{"ok":true,"value":42}', '{"ok":true,"value":[]}', '{"ok":true,"value":null}', '{"ok":true}')) {
    $null = Read-CliEnvelope -Result (New-Response $json)
    $count++
}
Write-Output 'PASS empty, primitive, array, null and omitted success values'
Assert-Throws { Read-CliEnvelope -Result (New-Response 'not json') } 'malformed JSON rejected'
Assert-Throws { Read-CliEnvelope -Result (New-Response '{"value":1}') } 'missing ok rejected'
Assert-Throws { Read-CliEnvelope -Result (New-Response '{"ok":"true"}') } 'nonboolean ok rejected'
Assert-Throws { Read-CliEnvelope -Result (New-Response '{"ok":false,"error":{"code":"TEST"}}') } 'top-level failure rejected'
Assert-Throws { Read-CliEnvelope -Result (New-Response '{"ok":true,"value":{"ok":false}}') } 'nested failure rejected'
Assert-Throws { Read-CliEnvelope -Result (New-Response '{"ok":true,"value":{}}' 9) } 'nonzero exit rejected'
$negative = Read-CliEnvelope -Result (New-Response '{"ok":true,"value":{"ok":false}}') -AllowValidationFailure
if ($negative.value.ok -ne $false) { throw 'Expected negative validation result missing.' }; $count++
$doctor = [pscustomobject]@{ value = [pscustomobject]@{ connected = $true; versionMatch = $true } }
$mode = [pscustomobject]@{ value = [pscustomobject]@{ mode = 'ONLINE' } }
Assert-EdaBridge -Doctor $doctor -Mode $mode; $count++
$doctor.value.connected = $false
Assert-Throws { Assert-EdaBridge -Doctor $doctor -Mode $mode } 'disconnected bridge rejected'
$doctor.value.connected = $true; $doctor.value.versionMatch = $false
Assert-Throws { Assert-EdaBridge -Doctor $doctor -Mode $mode } 'bridge version mismatch rejected'

# Run Node directly, without a shell, to check actual Windows argv round trips.
$node = Get-Command node -ErrorAction SilentlyContinue
if ($node) {
    $argumentsToCheck = @('plain', 'a b', '', 'embedded"quote', 'C:\path with space\', '{"a":"b c"}', ('line1' + [char]10 + 'line2'))
    $captured = Invoke-CapturedProcess -Executable $node.Source -Arguments (@('-e', 'console.log(JSON.stringify(process.argv.slice(1)))', '--') + $argumentsToCheck)
    if ($captured.ExitCode -ne 0) { throw $captured.StdErr }
    $actual = ConvertFrom-Json -InputObject $captured.StdOut
    if ($actual.Count -ne $argumentsToCheck.Count) { throw ('Windows argv count mismatch. Expected: ' + (ConvertTo-Json -InputObject $argumentsToCheck -Compress) + '; actual: ' + $captured.StdOut) }
    for ($index = 0; $index -lt $actual.Count; $index++) {
        if ($actual[$index] -cne $argumentsToCheck[$index]) { throw "Windows argv mismatch at $index" }
    }
    $count++; Write-Output 'PASS Windows argv round trip'
} else { Write-Output 'SKIP optional Node argv round-trip test (Node not installed)' }
Write-Output "Unit checks passed: $count"
