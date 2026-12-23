@echo off
rem Scripted visual playtest with screenshots in out\autoplay\. Opens a real window.
rem   tools\autoplay.cmd                    menus at 1920x1080
rem   tools\autoplay.cmd 1280x800           menus at Steam Deck size (any WxH works)
rem   tools\autoplay.cmd 1920x1080 level    level 1 played by the bot, with frame sequences
rem   tools\autoplay.cmd 1920x1080 arena    the proving yard: every weapon, ward and counter
rem   tools\autoplay.cmd 1920x1080 viewmodels  every weapon idle and firing (framing sheet)
rem   tools\autoplay.cmd 1920x1080 campaign   menu with a run, chapter screens, demo end card
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "SIZE=%~1"
if "%SIZE%"=="" set "SIZE=1920x1080"
set "SCENARIO=%~2"
if "%SCENARIO%"=="" set "SCENARIO=smoke"
set "FIXED="
if "%SCENARIO%"=="level" set "FIXED=--fixed-fps 60"
if "%SCENARIO%"=="arena" set "FIXED=--fixed-fps 60"
if "%SCENARIO%"=="viewmodels" set "FIXED=--fixed-fps 60"
"%GODOT_BIN%" --path . --resolution %SIZE% %FIXED% -- --autoplay=%SCENARIO%
exit /b %ERRORLEVEL%
