@echo off
cd /d "%~dp0"
if exist ".local\Windows\FlightTest01.exe" (
    start "" ".local\Windows\FlightTest01.exe"
) else (
    call "routes\D\Open.cmd"
)

