@echo off
setlocal
where pwsh.exe >nul 2>nul
if errorlevel 1 (set "REGZ_V2_SHELL=powershell.exe") else (set "REGZ_V2_SHELL=pwsh.exe")
"%REGZ_V2_SHELL%" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\run.ps1" -Mode Play
if errorlevel 1 pause
