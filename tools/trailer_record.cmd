@echo off
rem Records a level played by the bot with Godot's movie maker for the trailer (docs/store.md).
rem   tools\trailer_record.cmd res://content/levels/last_lantern.json [seconds]
rem Writes out\trailer\<level>.avi (1920x1080, 60 fps, with the game's sound) and
rem out\trailer\<level>_events.json. Opens a real window; takes longer than the play time.
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "LEVEL=%~1"
set "SECONDS=%~2"
if "%SECONDS%"=="" set "SECONDS=0"
for %%F in ("%LEVEL:res://=%") do set "NAME=%%~nF"
if not exist out\trailer mkdir out\trailer
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
"%GODOT_BIN%" --path . --resolution 1920x1080 --fixed-fps 60 --write-movie out\trailer\%NAME%.avi -- --trailer=%LEVEL% --seconds=%SECONDS%
exit /b %ERRORLEVEL%
