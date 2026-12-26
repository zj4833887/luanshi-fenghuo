$py = 'C:\Users\18406\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe'
$project = Split-Path -Parent $PSScriptRoot
$logDir = Join-Path $project 'card_binder\data'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$startupLog = Join-Path $logDir 'startup.log'
function Write-StartupLog([string]$text) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $text
    Add-Content -LiteralPath $startupLog -Value $line -Encoding UTF8
    Write-Host $text
}
Write-StartupLog "Launcher started, Python=$py"
if (-not (Test-Path -LiteralPath $py)) {
    Write-StartupLog "Python not found: $py"
    Read-Host "Press Enter to exit"
    exit 1
}
Set-Location -LiteralPath $project
Write-StartupLog "Workdir=$project"
try {
    & $py -m card_binder
} catch {
    Write-StartupLog "Error: $($_.Exception.Message)"
    Write-StartupLog $_.ScriptStackTrace
}
if ($LASTEXITCODE -ne 0) {
    Write-StartupLog "Exited with code: $LASTEXITCODE"
} else {
    Write-StartupLog "Exited normally"
}
