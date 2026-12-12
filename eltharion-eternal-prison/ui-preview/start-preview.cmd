@echo off
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  if not exist .runtime-node.txt (
    echo Node.js 20 or newer is required.
    pause
    exit /b 1
  )
  set /p PREVIEW_NODE=<.runtime-node.txt
) else (
  set "PREVIEW_NODE=node"
)
if not exist data.js (
  "%PREVIEW_NODE%" build-preview.mjs
  if errorlevel 1 (
    pause
    exit /b 1
  )
)
echo Open http://127.0.0.1:4173 in your browser.
"%PREVIEW_NODE%" server.mjs
pause
