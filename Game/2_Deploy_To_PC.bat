@echo off
title Riot Games Tournament Deployer
setlocal

:: Auto-elevate to Administrator if not already elevated
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting Administrator privileges...
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

echo Running 2_Deploy_To_PC.ps1...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp02_Deploy_To_PC.ps1"
echo.
pause
