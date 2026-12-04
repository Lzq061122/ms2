@echo off
cd /d "%~dp0"
python console\prepare.py || goto :failed
if exist "%USERPROFILE%\.rive\bin\rive.exe" (
  "%USERPROFILE%\.rive\bin\rive.exe" .console-preview
) else (
  rive .console-preview
)
if errorlevel 1 goto :failed
exit /b 0
:failed
pause
exit /b 1
