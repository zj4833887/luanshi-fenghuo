@echo off
setlocal
cd /d "%~dp0.."
set "PY=C:\Users\18406\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe"
if not exist "%PY%" (
    echo Python not found: %PY%
    pause
    exit /b 1
)
"%PY%" -m card_binder
if errorlevel 1 (
    echo.
    echo Program exited with an error.
    pause
)
endlocal
