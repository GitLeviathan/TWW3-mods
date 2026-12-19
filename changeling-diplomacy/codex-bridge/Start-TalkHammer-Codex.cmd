@echo off
where.exe wt.exe >nul 2>&1
if errorlevel 1 goto classic
wt.exe --window new --size 100,15 new-tab --title "TalkHammer Codex" --suppressApplicationTitle powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-TalkHammer-Codex.ps1" %*
if not errorlevel 1 exit /b 0

:classic
title TalkHammer Codex
mode con cols=100 lines=15 >nul 2>&1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-TalkHammer-Codex.ps1" %*
if errorlevel 1 pause
