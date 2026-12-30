@echo off
setlocal
title Cai ung dung
if not exist "%~dp0Script\UngDung.ps1" (
  echo Khong thay Script\UngDung.ps1. Hay chay file nay ngay trong thu muc bo cai.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Script\UngDung.ps1" & exit /b
