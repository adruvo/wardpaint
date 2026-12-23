@echo off
rem "All creatures" bench: pasture arena, every creature kind in the ring, 60 s measured.
rem   tools\creature_bench.cmd               (Deck preset at 1280x800)
rem   tools\creature_bench.cmd high 1920x1080
rem   tools\creature_bench.cmd deck 1280x800 mora,vodnik   (only these kinds)
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "QUALITY=%~1"
if "%QUALITY%"=="" set "QUALITY=deck"
set "SIZE=%~2"
if "%SIZE%"=="" set "SIZE=1280x800"
set "KINDS=%~3"
"%GODOT_BIN%" --path . --resolution %SIZE% -- --creature-bench=%QUALITY% --bench-kinds=%KINDS%
exit /b %ERRORLEVEL%
