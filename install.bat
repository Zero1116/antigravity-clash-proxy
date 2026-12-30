@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
set "EXIT_CODE=%ERRORLEVEL%"
echo.
if "%EXIT_CODE%"=="0" (
    echo [OK] Setup finished.
) else (
    echo [ERROR] Setup failed with exit code %EXIT_CODE%.
)
pause
exit /b %EXIT_CODE%
