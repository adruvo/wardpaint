@echo off
rem Level 1 bench: pasture arena, 24 creatures, 60 s measured, vsync off.
rem   tools\level_bench.cmd               (Deck preset at 1280x800)
rem   tools\level_bench.cmd high 1920x1080
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "QUALITY=%~1"
if "%QUALITY%"=="" set "QUALITY=deck"
set "SIZE=%~2"
if "%SIZE%"=="" set "SIZE=1280x800"
"%GODOT_BIN%" --path . --resolution %SIZE% -- --level-bench=%QUALITY%
exit /b %ERRORLEVEL%
