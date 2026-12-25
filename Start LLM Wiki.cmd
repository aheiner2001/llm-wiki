@echo off
title LLM Wiki
if not exist "%~dp0app\LLMWiki.ps1" (
  echo.
  echo   LLM Wiki needs to be unzipped first.
  echo   1. Close this window.
  echo   2. Right-click the zip file and choose "Extract All...", then "Extract".
  echo   3. Open the new folder and double-click "Start LLM Wiki".
  echo.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0app\LLMWiki.ps1"
if errorlevel 1 pause
