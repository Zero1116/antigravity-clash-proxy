@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0uninstall.ps1" %*
set "EXIT_CODE=%ERRORLEVEL%"
echo.
if "%EXIT_CODE%"=="0" (
    echo [OK] Uninstall finished.
) else (
    echo [ERROR] Uninstall failed with exit code %EXIT_CODE%.
)
pause
exit /b %EXIT_CODE%
