@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\build\launch-game.ps1" -Mode clear
if errorlevel 1 pause
