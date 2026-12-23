@echo off
rem Renders the raw store page pictures from the game (docs/store.md) into out\store\raw\,
rem then lays the logo over them: the finished capsules and backgrounds go to store\.
rem   tools\store_art.cmd                 every composition of tools\store\compositions.json
rem   tools\store_art.cmd key,village     only these compositions
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "ONLY=%~1"
if "%ONLY%"=="" set "ONLY=1"
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
"%GODOT_BIN%" --path . --resolution 1280x720 -- --store-art=%ONLY% || exit /b 1
python tools\store_art.py || exit /b 1
exit /b 0
