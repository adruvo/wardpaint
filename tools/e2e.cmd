@echo off
rem End-to-end run: menu, new game, checkpoint, quit, continue, death, finish, results.
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
"%GODOT_BIN%" --headless --fixed-fps 60 --path . -- --e2e
exit /b %ERRORLEVEL%
