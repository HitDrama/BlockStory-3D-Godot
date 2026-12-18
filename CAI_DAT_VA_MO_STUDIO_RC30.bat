@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp001_ENGINE_RC30\tools\Run-Studio.ps1"
set "RC=%ERRORLEVEL%"
echo Exit code: %RC%
pause
exit /b %RC%
