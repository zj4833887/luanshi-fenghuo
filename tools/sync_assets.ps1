param(
    [string]$SourceRoot = "D:\deepseek\game",
    [string]$TargetRoot = (Join-Path $PSScriptRoot "..\game\assets"),
    [switch]$WhatIf
)

$ErrorActionPreference = "Stop"

$mappings = @(
    @{ Source = "art\characters"; Target = "characters" },
    @{ Source = "art\enemies"; Target = "enemies" },
    @{ Source = "art\bosses"; Target = "bosses" },
    @{ Source = "art\items"; Target = "items" },
    @{ Source = "art\environments"; Target = "environments" },
    @{ Source = "art\ui"; Target = "ui" },
    @{ Source = "art\vfx"; Target = "vfx" },
    @{ Source = "audio\sfx"; Target = "audio\sfx" },
    @{ Source = "audio\music"; Target = "audio\music" },
    @{ Source = "licenses"; Target = "licenses" }
)

if (-not (Test-Path -LiteralPath $SourceRoot)) {
    throw "素材源目录不存在：$SourceRoot"
}

$targetFull = [System.IO.Path]::GetFullPath($TargetRoot)
$copied = 0
$skipped = 0

foreach ($mapping in $mappings) {
    $sourceDir = Join-Path $SourceRoot $mapping.Source
    $targetDir = Join-Path $targetFull $mapping.Target
    if (-not (Test-Path -LiteralPath $sourceDir)) {
        Write-Host "Skip (source missing): $sourceDir"
        continue
    }
    if ($WhatIf) {
        Write-Host "[WhatIf] $sourceDir -> $targetDir"
    } else {
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    }
    $files = Get-ChildItem -LiteralPath $sourceDir -File -Recurse
    foreach ($file in $files) {
        $relative = $file.FullName.Substring($sourceDir.Length).TrimStart('\', '/')
        $destination = Join-Path $targetDir $relative
        if ($WhatIf) {
            Write-Host "[WhatIf] copy $($file.FullName) -> $destination"
            $copied += 1
            continue
        }
        $destinationDir = Split-Path -Parent $destination
        New-Item -ItemType Directory -Path $destinationDir -Force | Out-Null
        if ((Test-Path -LiteralPath $destination) -and
            ((Get-Item -LiteralPath $destination).LastWriteTimeUtc -ge $file.LastWriteTimeUtc) -and
            ((Get-Item -LiteralPath $destination).Length -eq $file.Length)) {
            $skipped += 1
            continue
        }
        Copy-Item -LiteralPath $file.FullName -Destination $destination -Force
        $copied += 1
    }
}

if ($WhatIf) {
    Write-Host ("Preview complete: would copy {0} file(s). No files changed." -f $copied)
} else {
    Write-Host ("Sync complete: copied {0} file(s), skipped {1} unchanged file(s)." -f $copied, $skipped)
    Write-Host ("Target: {0}" -f $targetFull)
}
