@echo off
rem Bot playthrough of a level (default: level 1). Headless, fixed 60 fps.
rem   tools\bot.cmd
rem   tools\bot.cmd res://content/levels/last_lantern.json
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "LEVEL=%~1"
if "%LEVEL%"=="" set "LEVEL=1"
"%GODOT_BIN%" --headless --fixed-fps 60 --path . -- --bot=%LEVEL%
exit /b %ERRORLEVEL%
