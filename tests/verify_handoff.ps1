param(
    [switch]$Quick,
    [int]$TimeoutSeconds = 180
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root

$godot = "godot_console.exe"
$godotDir = "C:\Users\18406\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe"
if (-not (Get-Command $godot -ErrorAction SilentlyContinue)) {
    $env:Path = "$godotDir;C:\Program Files\Git\cmd;$env:Path"
}
if (-not (Get-Command $godot -ErrorAction SilentlyContinue)) {
    Write-Host "FAIL: godot_console.exe not found. Add it to PATH first." -ForegroundColor Red
    Pop-Location
    exit 2
}

function Invoke-GodotTest {
    param([string]$Scene)

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $godot
    $psi.Arguments = "--headless --path `"$root`" $Scene"
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $psi.WorkingDirectory = $root

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    [void]$proc.Start()
    $stdout = $proc.StandardOutput.ReadToEndAsync()
    $stderr = $proc.StandardError.ReadToEndAsync()

    $finished = $proc.WaitForExit($TimeoutSeconds * 1000)
    if (-not $finished) {
        try { $proc.Kill() } catch {}
        return @{ TimedOut = $true; ExitCode = -1; Output = "" }
    }
    $output = $stdout.Result + "`n" + $stderr.Result
    return @{ TimedOut = $false; ExitCode = $proc.ExitCode; Output = $output }
}

$tests = @(
    @{ Name = "all_levels";        Scene = "res://tests/all_levels_smoke.tscn";        Lane = "core" },
    @{ Name = "campaign";          Scene = "res://tests/campaign_smoke.tscn";          Lane = "core" },
    @{ Name = "attack";            Scene = "res://tests/attack_smoke.tscn";            Lane = "core" },
    @{ Name = "room_mode";         Scene = "res://tests/room_mode_smoke.tscn";         Lane = "rooms" },
    @{ Name = "level_playthrough"; Scene = "res://tests/level_playthrough_smoke.tscn"; Lane = "rooms" },
    @{ Name = "free_move";         Scene = "res://tests/free_move_smoke.tscn";         Lane = "feel" },
    @{ Name = "depth_skill";       Scene = "res://tests/depth_skill_smoke.tscn";       Lane = "feel" },
    @{ Name = "enemy_depth";       Scene = "res://tests/enemy_depth_smoke.tscn";       Lane = "depth" },
    @{ Name = "boss_variety";      Scene = "res://tests/boss_variety_smoke.tscn";      Lane = "boss" },
    @{ Name = "ui_flow";           Scene = "res://tests/ui_flow_smoke.tscn";           Lane = "ui" },
    @{ Name = "hud_clarity";       Scene = "res://tests/hud_clarity_smoke.tscn";       Lane = "ui" },
    @{ Name = "network_4p";        Scene = "res://tests/network_4p_smoke.tscn";        Lane = "net" },
    @{ Name = "downed_revive";     Scene = "res://tests/downed_revive_smoke.tscn";     Lane = "net" }
)

if ($Quick) {
    $quickNames = @("all_levels", "attack", "room_mode", "free_move", "boss_variety", "ui_flow", "network_4p")
    $tests = $tests | Where-Object { $quickNames -contains $_.Name }
}

Write-Host "== Handoff check ==" -ForegroundColor Cyan
Write-Host "repo: $root"
Write-Host "godot: $((Get-Command $godot).Source)"
Write-Host ""

$passed = 0
$failed = 0
$skipped = 0
$results = @()

foreach ($test in $tests) {
    $scenePath = Join-Path $root ($test.Scene -replace "^res://", "")
    if (-not (Test-Path $scenePath)) {
        Write-Host ("SKIP  {0,-18} (missing {1})" -f $test.Name, $test.Scene) -ForegroundColor DarkYellow
        $skipped++
        $results += [pscustomobject]@{ Name = $test.Name; Lane = $test.Lane; Status = "SKIP"; Detail = "missing" }
        continue
    }

    Write-Host ("RUN   {0,-18} [{1}]" -f $test.Name, $test.Lane) -NoNewline
    $run = Invoke-GodotTest -Scene $test.Scene
    $output = $run.Output

    if ($run.TimedOut) {
        Write-Host "  TIMEOUT" -ForegroundColor Red
        $failed++
        $results += [pscustomobject]@{ Name = $test.Name; Lane = $test.Lane; Status = "FAIL"; Detail = "timeout" }
        continue
    }

    $resultLine = ""
    $lines = @($output -split "`r?`n" | Where-Object { $_ -match "RESULT" })
    if ($lines.Count -gt 0) { $resultLine = ([string]$lines[$lines.Count - 1]).Trim() }

    # -cmatch keeps "failed=0" from matching the uppercase FAIL marker.
    $hasFail = $output -cmatch "FAIL"
    $hasFailedCount = $output -match "failed=([1-9][0-9]*)"
    $ranNoChecks = $resultLine -match "total=0\b"
    $ok = (-not $hasFail) -and (-not $hasFailedCount) -and (-not $ranNoChecks) `
        -and ($run.ExitCode -eq 0) -and ($resultLine -ne "")

    if ($ok) {
        Write-Host "  PASS" -ForegroundColor Green
        $passed++
        $results += [pscustomobject]@{ Name = $test.Name; Lane = $test.Lane; Status = "PASS"; Detail = $resultLine }
    } else {
        Write-Host "  FAIL" -ForegroundColor Red
        $failed++
        if ($resultLine -eq "") {
            $reason = "no RESULT line (exit $($run.ExitCode))"
        } elseif ($ranNoChecks) {
            $reason = "test ran 0 checks"
        } else {
            $reason = $resultLine
        }
        $results += [pscustomobject]@{ Name = $test.Name; Lane = $test.Lane; Status = "FAIL"; Detail = $reason }
    }
}

Write-Host ""
$results | Format-Table -AutoSize

$total = $passed + $failed
if ($failed -eq 0) {
    Write-Host ("HANDOFF CHECK: PASS ({0}/{0})" -f $total) -ForegroundColor Green
    if ($skipped -gt 0) { Write-Host ("skipped: {0}" -f $skipped) -ForegroundColor DarkYellow }
    Pop-Location
    exit 0
} else {
    Write-Host ("HANDOFF CHECK: FAIL ({0}/{1})" -f $passed, $total) -ForegroundColor Red
    Pop-Location
    exit 1
}
