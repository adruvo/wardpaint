@echo off
rem Writes ci\steam\rich_presence_english.vdf and _slovak.vdf from locale\strings.csv.
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
"%GODOT_BIN%" --headless --path . -s res://tools/rich_presence_tokens.gd
exit /b %ERRORLEVEL%
