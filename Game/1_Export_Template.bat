@echo off
title Riot Games Template Exporter
setlocal

echo Running 1_Export_Template.ps1...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp01_Export_Template.ps1"
echo.
pause
