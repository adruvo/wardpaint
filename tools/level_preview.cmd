@echo off
rem Builds a level and saves stills from fixed viewpoints to out\level\<level>\.
rem   tools\level_preview.cmd res://content/levels/last_lantern.json [quality 0-4] [view,view]
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "QUALITY=%~2"
if "%QUALITY%"=="" set "QUALITY=3"
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
"%GODOT_BIN%" --path . --resolution 1920x1080 res://tools/level_preview.tscn -- --level=%~1 --quality=%QUALITY% --only=%~3
exit /b %ERRORLEVEL%
