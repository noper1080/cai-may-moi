@echo off
setlocal
title Cap nhat Windows 26H2
set "SELF=%~f0"
if not exist "%~dp0Script\CapNhat.ps1" (
  echo Khong thay Script\CapNhat.ps1. Hay chay file nay ngay trong thu muc bo cai.
  pause
  exit /b 1
)
net session >nul 2>&1
if errorlevel 1 (
  echo Dang xin quyen quan tri, hay bam Yes...
  powershell.exe -NoProfile -Command "try { Start-Process -FilePath $env:SELF -Verb RunAs -ErrorAction Stop } catch { exit 1 }" || (echo Chua duoc cap quyen quan tri. & pause)
  exit /b
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Script\CapNhat.ps1" & exit /b
