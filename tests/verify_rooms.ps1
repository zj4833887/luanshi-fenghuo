# 房间线自检 · DeepSeek
#
# 只跑"分支房间 / 关卡流程"这条写集的测试，不碰 Codex 的手感/UI/联机线。
# 这样两边各跑各的，谁也不用等谁。
#
# 用法（注意本机执行策略默认禁止跑 .ps1，必须带 -ExecutionPolicy Bypass）：
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\verify_rooms.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\verify_rooms.ps1 -CoreOnly
#
# 判定规则（这里踩过坑，别改回去）：
#   PowerShell 的 -match 默认不区分大小写，所以 "failed=0" 会被 -match "FAIL" 命中，
#   导致所有测试永远判 FAIL。必须用 -cmatch 或精确匹配 ":FAIL"。

[CmdletBinding()]
param(
    [switch]$CoreOnly
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

# Godot console 不在 PATH，必须显式定位
$godotDir = "C:\Users\18406\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe"
$godot = Join-Path $godotDir "godot_console.exe"
if (-not (Test-Path $godot)) {
    Write-Host "找不到 godot_console.exe：$godot" -ForegroundColor Red
    exit 2
}

# name, scene, 超时秒数
$coreTests = @(
    @{ Name = "room_mode";        Scene = "res://tests/room_mode_smoke.tscn";        Timeout = 180 },
    @{ Name = "room_route";       Scene = "res://tests/room_route_smoke.tscn";       Timeout = 300 },
    @{ Name = "level_playthrough"; Scene = "res://tests/level_playthrough_smoke.tscn"; Timeout = 240 },
    @{ Name = "all_levels";       Scene = "res://tests/all_levels_smoke.tscn";       Timeout = 240 },
    @{ Name = "campaign";         Scene = "res://tests/campaign_smoke.tscn";         Timeout = 180 }
)

$fullTests = $coreTests + @(
    @{ Name = "enemy_roster";     Scene = "res://tests/enemy_roster_smoke.tscn";     Timeout = 180 },
    @{ Name = "heavy_units";      Scene = "res://tests/heavy_units_smoke.tscn";      Timeout = 180 },
    @{ Name = "relic";            Scene = "res://tests/relic_smoke.tscn";            Timeout = 180 },
    @{ Name = "downed_revive";    Scene = "res://tests/downed_revive_smoke.tscn";    Timeout = 180 },
    @{ Name = "affix";            Scene = "res://tests/affix_smoke.tscn";            Timeout = 180 },
    @{ Name = "lighting";         Scene = "res://tests/lighting_smoke.tscn";         Timeout = 180 },
    @{ Name = "occluder";         Scene = "res://tests/occluder_smoke.tscn";         Timeout = 180 },
    @{ Name = "room_rewards";     Scene = "res://tests/room_rewards_smoke.tscn";     Timeout = 180 },
    @{ Name = "audio";            Scene = "res://tests/audio_smoke.tscn";            Timeout = 180 },
    @{ Name = "hero_traits";      Scene = "res://tests/hero_traits_smoke.tscn";      Timeout = 180 },
    @{ Name = "rpc_hardening";    Scene = "res://tests/rpc_hardening_smoke.tscn";    Timeout = 120 },
    @{ Name = "network_4p";       Scene = "res://tests/network_4p_smoke.tscn";       Timeout = 180 },
    @{ Name = "settings";        Scene = "res://tests/settings_smoke.tscn";        Timeout = 150 }
)

$tests = if ($CoreOnly) { $coreTests } else { $fullTests }

Write-Host "== 房间线自检 ==" -ForegroundColor Cyan
Write-Host "repo : $root"
Write-Host "godot: $godot"
Write-Host ""

Push-Location $root
$results = @()
$passed = 0
$failed = 0
$skipped = 0

foreach ($test in $tests) {
    $rel = $test.Scene -replace "^res://", ""
    if (-not (Test-Path (Join-Path $root $rel))) {
        Write-Host ("SKIP  {0,-20}" -f $test.Name) -ForegroundColor DarkYellow
        $skipped++
        $results += [pscustomobject]@{ Name = $test.Name; Status = "SKIP"; Detail = "missing" }
        continue
    }

    Write-Host ("RUN   {0,-20}" -f $test.Name) -NoNewline

    $timeout = [int]$test.Timeout
    # Codex 可能同时在跑 Godot，两个进程争 .godot 锁会把测试拖到超时。
    # 这种是环境噪音不是真失败，所以超时后重试一次。
    $attempt = 0
    $maxAttempts = 2
    $done = $null
    $out = $null
    while ($attempt -lt $maxAttempts) {
        $attempt++
        $job = Start-Job -ScriptBlock {
            param($exe, $p, $scene)
            Set-Location $p
            & $exe --headless --path . $scene 2>&1 | Out-String
        } -ArgumentList $godot, $root, $test.Scene

        $done = Wait-Job $job -Timeout $timeout
        if ($done) {
            $out = Receive-Job $job
            Remove-Job $job -Force -ErrorAction SilentlyContinue
            break
        }
        Stop-Job $job -ErrorAction SilentlyContinue
        Remove-Job $job -Force -ErrorAction SilentlyContinue
        if ($attempt -lt $maxAttempts) {
            Write-Host "  RETRY (another Godot may hold the .godot lock)" -ForegroundColor DarkYellow
            Start-Sleep -Seconds 3
        }
    }

    if (-not $done) {
        Write-Host "  TIMEOUT" -ForegroundColor Red
        $failed++
        $results += [pscustomobject]@{ Name = $test.Name; Status = "FAIL"; Detail = "timeout ${timeout}s x${maxAttempts}" }
        continue
    }

    if ($out -is [array]) { $out = $out -join "`n" }
    $text = [string]$out

    # 最后一个 RESULT 行作为摘要
    $resultLines = @($text -split "`r?`n" | Where-Object { $_ -match "^RESULT" })
    $summary = ""
    if ($resultLines.Count -gt 0) { $summary = [string]$resultLines[$resultLines.Count - 1] }

    # 精确判定：只看 xxx:FAIL 和 failed=N(N>0)
    # 不能用 -match "FAIL"：大小写不敏感会把 "failed=0" 命中。
    $hasCheckFail = $text -cmatch ":FAIL"
    $hasFailedCount = $text -cmatch "failed=([1-9][0-9]*)"
    $ok = (-not $hasCheckFail) -and (-not $hasFailedCount) -and ($summary -ne "")

    if ($ok) {
        Write-Host "  PASS" -ForegroundColor Green
        $passed++
        $results += [pscustomobject]@{ Name = $test.Name; Status = "PASS"; Detail = $summary.Trim() }
    } else {
        Write-Host "  FAIL" -ForegroundColor Red
        $failed++
        $detail = if ($summary -ne "") { $summary.Trim() } else { "no RESULT line" }
        $results += [pscustomobject]@{ Name = $test.Name; Status = "FAIL"; Detail = $detail }
        # 把失败断言打出来，省得再翻日志
        $bad = @($text -split "`r?`n" | Where-Object { $_ -cmatch ":FAIL" })
        foreach ($b in $bad | Select-Object -First 8) {
            Write-Host ("        " + $b.Trim()) -ForegroundColor DarkRed
        }
    }
}

Pop-Location

Write-Host ""
$results | Format-Table -AutoSize

$total = $passed + $failed
if ($failed -eq 0) {
    Write-Host ("ROOMS CHECK: PASS ({0}/{0})" -f $total) -ForegroundColor Green
    if ($skipped -gt 0) { Write-Host ("skipped: {0}" -f $skipped) -ForegroundColor DarkYellow }
    exit 0
} else {
    Write-Host ("ROOMS CHECK: FAIL ({0}/{1})" -f $passed, $total) -ForegroundColor Red
    exit 1
}
