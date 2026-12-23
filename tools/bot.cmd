@echo off
rem Bot playthrough of a level (default: level 1). Headless, fixed 60 fps.
rem   tools\bot.cmd
rem   tools\bot.cmd res://content/levels/last_lantern.json
rem   tools\bot.cmd 1 hollow_night       on a difficulty (pilgrim, shepherd, night_watch, hollow_night)
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "LEVEL=%~1"
if "%LEVEL%"=="" set "LEVEL=1"
set "DIFFICULTY=%~2"
if "%DIFFICULTY%"=="" set "DIFFICULTY=shepherd"
"%GODOT_BIN%" --headless --fixed-fps 60 --path . -- --bot=%LEVEL% --difficulty=%DIFFICULTY%
exit /b %ERRORLEVEL%
