param(
    [string]$Root = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = "Stop"
$mockups = Join-Path $Root "ui_mockups"
$shots = Join-Path $mockups "shots"
$failed = @()

function Check-File([string]$Path, [string]$Label) {
    if (Test-Path -LiteralPath $Path) {
        Write-Host "  OK  $Label"
    } else {
        $script:failed += $Label
        Write-Host "  MISS $Label"
    }
}

Write-Host "UI mockup validation"
Check-File (Join-Path $mockups "index.html") "index.html"
Check-File (Join-Path $mockups "overview.html") "overview.html"
Check-File (Join-Path $mockups "ui.css") "ui.css"

$expected = @(
    "00-overview.png",
    "01-main-menu.png",
    "02-lobby.png",
    "03-character-select.png",
    "04-campaign-map.png",
    "05-battle-hud.png",
    "06-result.png",
    "07-difficulty.png",
    "08-curse-altar.png",
    "09-ui-kit.png"
)

foreach ($name in $expected) {
    Check-File (Join-Path $shots $name) $name
}

$html = Get-Content -LiteralPath (Join-Path $mockups "index.html") -Raw
foreach ($id in 1..9) {
    if ($html -notmatch ('id="s{0}"' -f $id)) {
        $failed += "screen #s$id"
        Write-Host "  MISS screen #s$id"
    }
}

if (-not ("System.Drawing.Bitmap" -as [type])) {
    Add-Type -AssemblyName System.Drawing
}

foreach ($name in $expected) {
    $path = Join-Path $shots $name
    if (-not (Test-Path -LiteralPath $path)) {
        continue
    }
    $bitmap = [System.Drawing.Bitmap]::FromFile($path)
    try {
        if ($bitmap.Width -ne 1920 -or $bitmap.Height -ne 1080) {
            $failed += "$name size $($bitmap.Width)x$($bitmap.Height)"
            Write-Host "  BAD  $name is $($bitmap.Width)x$($bitmap.Height)"
        }
    } finally {
        $bitmap.Dispose()
    }
}

$navScreens = [regex]::Matches($html, 'data-screen="(s[1-9])"') | ForEach-Object { $_.Groups[1].Value }
if ($navScreens.Count -ne 9 -or @($navScreens | Select-Object -Unique).Count -ne 9) {
    $failed += "navigation s1-s9"
    Write-Host "  BAD  navigation must cover s1-s9 exactly once"
}

$css = Get-Content -LiteralPath (Join-Path $mockups "ui.css") -Raw
foreach ($token in @(".screen-nav", ".screen-nav a.on", ".nav-hint")) {
    if ($css -notmatch [regex]::Escape($token)) {
        $failed += "css $token"
        Write-Host "  MISS css $token"
    }
}

if ($failed.Count -gt 0) {
    Write-Host ""
    Write-Host ("FAILED: " + ($failed -join ", "))
    exit 1
}

Write-Host ""
Write-Host "All UI mockups present at 1920x1080."
