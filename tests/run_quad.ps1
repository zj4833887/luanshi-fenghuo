param(
    [double]$Minutes = 1,
    [int]$Port = 24940,
    [int]$ClientSpacingMs = 900,
    [string]$GodotPath = "godot_console.exe"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$artifactDir = Join-Path $PSScriptRoot "artifacts"
New-Item -ItemType Directory -Path $artifactDir -Force | Out-Null
$soakSeconds = [Math]::Max(5, [int]($Minutes * 60))

$hostOut = Join-Path $artifactDir "quad_soak_host.log"
$hostErr = Join-Path $artifactDir "quad_soak_host.err"
$clientOuts = @()
$clientErrs = @()
for ($index = 1; $index -le 3; $index++) {
    $clientOuts += Join-Path $artifactDir "quad_soak_client$index.log"
    $clientErrs += Join-Path $artifactDir "quad_soak_client$index.err"
}
foreach ($path in @($hostOut, $hostErr) + $clientOuts + $clientErrs) {
    Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
}

$env:LUANSHI_NET_PORT = "$Port"
$env:LUANSHI_SOAK_SECONDS = "$soakSeconds"
$env:LUANSHI_NET_ROLE = "host"
$env:LUANSHI_NET_CLIENT_INDEX = "0"
$hostProc = Start-Process -FilePath $GodotPath `
    -ArgumentList @("--headless", "--path", $root, "res://tests/quad_soak.tscn") `
    -PassThru -WindowStyle Hidden -RedirectStandardOutput $hostOut -RedirectStandardError $hostErr
$null = $hostProc.Handle
Start-Sleep -Milliseconds 1200

$clientProcs = @()
for ($index = 1; $index -le 3; $index++) {
    if ($index -gt 1 -and $ClientSpacingMs -gt 0) {
        Start-Sleep -Milliseconds $ClientSpacingMs
    }
    $env:LUANSHI_NET_ROLE = "client"
    $env:LUANSHI_NET_CLIENT_INDEX = "$index"
    $clientProc = Start-Process -FilePath $GodotPath `
        -ArgumentList @("--headless", "--path", $root, "res://tests/quad_soak.tscn") `
        -PassThru -WindowStyle Hidden `
        -RedirectStandardOutput $clientOuts[$index - 1] `
        -RedirectStandardError $clientErrs[$index - 1]
    $null = $clientProc.Handle
    $clientProcs += $clientProc
}
Remove-Item Env:LUANSHI_NET_ROLE -ErrorAction SilentlyContinue
Remove-Item Env:LUANSHI_NET_CLIENT_INDEX -ErrorAction SilentlyContinue
Remove-Item Env:LUANSHI_NET_PORT -ErrorAction SilentlyContinue
Remove-Item Env:LUANSHI_SOAK_SECONDS -ErrorAction SilentlyContinue

$timeoutMs = ($soakSeconds + 150) * 1000
$deadline = (Get-Date).AddMilliseconds($timeoutMs)
$allProcs = @($hostProc) + $clientProcs
while ((Get-Date) -lt $deadline) {
    $running = @($allProcs | Where-Object { -not $_.HasExited })
    if ($running.Count -eq 0) {
        break
    }
    Start-Sleep -Milliseconds 250
}
foreach ($proc in $allProcs) {
    $proc.Refresh()
    if (-not $proc.HasExited) {
        Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
        $proc.WaitForExit()
    }
}

$failed = $false
function Show-Log {
    param([string]$Label, [string]$OutPath, [string]$ErrPath, [System.Diagnostics.Process]$Proc)
    $Proc.Refresh()
    $exitCode = $null
    if ($Proc.HasExited) {
        $Proc.WaitForExit()
        $exitCode = $Proc.ExitCode
    } else {
        $exitCode = "TIMEOUT"
    }
    if ($null -eq $exitCode) { $exitCode = "UNKNOWN" }
    Write-Output "$($Label)_EXIT=$exitCode"
    $stdout = if (Test-Path -LiteralPath $OutPath) { Get-Content -LiteralPath $OutPath } else { @() }
    $stderr = if (Test-Path -LiteralPath $ErrPath) { Get-Content -LiteralPath $ErrPath } else { @() }
    Write-Output "--- $Label STDOUT ---"
    $stdout | ForEach-Object { Write-Output $_ }
    Write-Output "--- $Label STDERR ---"
    $stderr | ForEach-Object { Write-Output $_ }
    $joined = ($stdout -join "`n")
    $badExit = ($exitCode -is [int]) -and ($exitCode -ne 0)
    if ($badExit -or $joined -notmatch "RESULT total=\d+ failed=0") {
        $script:failed = $true
    }
}

Write-Output "QUAD_SOAK_SECONDS=$soakSeconds PORT=$Port"
Show-Log "HOST" $hostOut $hostErr $hostProc
for ($index = 1; $index -le 3; $index++) {
    Show-Log "CLIENT$index" $clientOuts[$index - 1] $clientErrs[$index - 1] $clientProcs[$index - 1]
}
if ($failed) {
    Write-Output "QUAD_SOAK_RESULT=FAIL"
    exit 1
}
Write-Output "QUAD_SOAK_RESULT=PASS"
exit 0
