@echo off
rem Records test\fixtures\replays\yard_*.replay from the scripted runs in ReplayWorld.
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
"%GODOT_BIN%" --headless --path . -s res://tools/record_replays.gd
exit /b %ERRORLEVEL%
