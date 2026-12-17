param(
    [Parameter(Mandatory = $true)][string]$HostScene,
    [Parameter(Mandatory = $true)][string]$ClientScene,
    [Parameter(Mandatory = $true)][string]$Prefix,
    [int]$DelayMs = 1200,
    [int]$TimeoutSeconds = 45,
    [int]$ClientCount = 1,
    [int]$ClientSpacingMs = 0,
    [string]$GodotPath = "godot_console.exe"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$artifactDir = Join-Path $PSScriptRoot "artifacts"
New-Item -ItemType Directory -Path $artifactDir -Force | Out-Null
$hostOut = Join-Path $artifactDir "$Prefix`_host.log"
$hostErr = Join-Path $artifactDir "$Prefix`_host.err"
$clientOuts = @()
$clientErrs = @()
for ($index = 1; $index -le $ClientCount; $index++) {
    if ($index -eq 1) {
        $clientOuts += Join-Path $artifactDir "$Prefix`_client.log"
        $clientErrs += Join-Path $artifactDir "$Prefix`_client.err"
    } else {
        $clientOuts += Join-Path $artifactDir "$Prefix`_client$index.log"
        $clientErrs += Join-Path $artifactDir "$Prefix`_client$index.err"
    }
}

foreach ($path in @($hostOut, $hostErr) + $clientOuts + $clientErrs) {
    Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
}

$env:LUANSHI_NET_ROLE = "host"
$env:LUANSHI_NET_CLIENT_INDEX = "0"
$hostProc = Start-Process -FilePath $GodotPath `
    -ArgumentList @("--headless", "--path", $root, "res://tests/$HostScene.tscn") `
    -PassThru -WindowStyle Hidden -RedirectStandardOutput $hostOut -RedirectStandardError $hostErr
Start-Sleep -Milliseconds $DelayMs

$clientProcs = @()
for ($index = 1; $index -le $ClientCount; $index++) {
    if ($index -gt 1 -and $ClientSpacingMs -gt 0) {
        Start-Sleep -Milliseconds $ClientSpacingMs
    }
    $env:LUANSHI_NET_ROLE = "client"
    $env:LUANSHI_NET_CLIENT_INDEX = "$index"
    $clientProcs += Start-Process -FilePath $GodotPath `
        -ArgumentList @("--headless", "--path", $root, "res://tests/$ClientScene.tscn") `
        -PassThru -WindowStyle Hidden `
        -RedirectStandardOutput $clientOuts[$index - 1] `
        -RedirectStandardError $clientErrs[$index - 1]
}
Remove-Item Env:LUANSHI_NET_ROLE -ErrorAction SilentlyContinue
Remove-Item Env:LUANSHI_NET_CLIENT_INDEX -ErrorAction SilentlyContinue

$timeoutMs = $TimeoutSeconds * 1000
$hostDone = $hostProc.WaitForExit($timeoutMs)
$clientDone = $true
for ($index = 0; $index -lt $clientProcs.Count; $index++) {
    if (-not $clientProcs[$index].WaitForExit($timeoutMs)) {
        $clientDone = $false
    }
}
if (-not $hostDone) {
    Stop-Process -Id $hostProc.Id -Force
    $hostProc.WaitForExit()
} else {
    $hostProc.WaitForExit()
}
for ($index = 0; $index -lt $clientProcs.Count; $index++) {
    if (-not $clientProcs[$index].HasExited) {
        Stop-Process -Id $clientProcs[$index].Id -Force
    }
    $clientProcs[$index].WaitForExit()
}

$hostProc.Refresh()
$hostExit = if ($hostProc.HasExited) { $hostProc.ExitCode } else { "TIMEOUT" }
if ($null -eq $hostExit) { $hostExit = "UNKNOWN" }
Write-Output "$($Prefix.ToUpper())_HOST_EXIT=$hostExit"
for ($index = 0; $index -lt $clientProcs.Count; $index++) {
    $label = if ($index -eq 0) { "CLIENT" } else { "CLIENT$($index + 1)" }
    $clientProcs[$index].Refresh()
    $clientExit = if ($clientProcs[$index].HasExited) { $clientProcs[$index].ExitCode } else { "TIMEOUT" }
    if ($null -eq $clientExit) { $clientExit = "UNKNOWN" }
    Write-Output "$($Prefix.ToUpper())_$($label)_EXIT=$clientExit"
}
Write-Output "--- HOST STDOUT ---"
Get-Content -LiteralPath $hostOut
Write-Output "--- HOST STDERR ---"
Get-Content -LiteralPath $hostErr
for ($index = 0; $index -lt $clientProcs.Count; $index++) {
    $label = if ($index -eq 0) { "CLIENT" } else { "CLIENT$($index + 1)" }
    Write-Output "--- $label STDOUT ---"
    Get-Content -LiteralPath $clientOuts[$index]
    Write-Output "--- $label STDERR ---"
    Get-Content -LiteralPath $clientErrs[$index]
}
