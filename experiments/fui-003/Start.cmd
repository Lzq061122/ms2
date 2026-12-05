@echo off
setlocal
cd /d "%~dp0"
if exist ".local\Windows\SignalDeck.exe" (
    start "" ".local\Windows\SignalDeck.exe"
    exit /b
)
if not defined REGZ_V2_GODOT set "REGZ_V2_GODOT=E:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
if not exist "%REGZ_V2_GODOT%" (
    echo Set REGZ_V2_GODOT to the path of your Godot 4 executable.
    pause
    exit /b 1
)
start "" /wait "%REGZ_V2_GODOT%" --headless --path prototype --import
if errorlevel 1 exit /b 1
start "" "%REGZ_V2_GODOT%" --path prototype

