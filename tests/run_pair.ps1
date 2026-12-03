param(
    [Parameter(Mandatory = $true)][string]$HostScene,
    [Parameter(Mandatory = $true)][string]$ClientScene,
    [Parameter(Mandatory = $true)][string]$Prefix,
    [int]$DelayMs = 1200,
    [int]$TimeoutSeconds = 45
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$artifactDir = Join-Path $PSScriptRoot "artifacts"
New-Item -ItemType Directory -Path $artifactDir -Force | Out-Null
$hostOut = Join-Path $artifactDir "$Prefix`_host.log"
$hostErr = Join-Path $artifactDir "$Prefix`_host.err"
$clientOut = Join-Path $artifactDir "$Prefix`_client.log"
$clientErr = Join-Path $artifactDir "$Prefix`_client.err"

foreach ($path in @($hostOut, $hostErr, $clientOut, $clientErr)) {
    Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
}

$hostProc = Start-Process -FilePath "godot_console.exe" `
    -ArgumentList @("--headless", "--path", $root, "res://tests/$HostScene.tscn") `
    -PassThru -WindowStyle Hidden -RedirectStandardOutput $hostOut -RedirectStandardError $hostErr
Start-Sleep -Milliseconds $DelayMs
$clientProc = Start-Process -FilePath "godot_console.exe" `
    -ArgumentList @("--headless", "--path", $root, "res://tests/$ClientScene.tscn") `
    -PassThru -WindowStyle Hidden -RedirectStandardOutput $clientOut -RedirectStandardError $clientErr

$timeoutMs = $TimeoutSeconds * 1000
$hostDone = $hostProc.WaitForExit($timeoutMs)
$clientDone = $clientProc.WaitForExit($timeoutMs)
if (-not $hostDone) {
    Stop-Process -Id $hostProc.Id -Force
}
if (-not $clientDone) {
    Stop-Process -Id $clientProc.Id -Force
}

Write-Output "$($Prefix.ToUpper())_HOST_EXIT=$($hostProc.ExitCode)"
Write-Output "$($Prefix.ToUpper())_CLIENT_EXIT=$($clientProc.ExitCode)"
Write-Output "--- HOST STDOUT ---"
Get-Content -LiteralPath $hostOut
Write-Output "--- HOST STDERR ---"
Get-Content -LiteralPath $hostErr
Write-Output "--- CLIENT STDOUT ---"
Get-Content -LiteralPath $clientOut
Write-Output "--- CLIENT STDERR ---"
Get-Content -LiteralPath $clientErr
