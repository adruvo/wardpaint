@echo off
rem Renders a model and every animation clip to out\models\<name>\ (frame sequences).
rem   tools\model_preview.cmd res://assets/models/creatures/wolf.glb
rem   tools\model_preview.cmd res://assets/models/viewmodels/shotgun.glb viewmodel
rem   tools\model_preview.cmd res://assets/models/creatures/bubak.glb face
rem Then: python tools\contact_sheet.py out\models\wolf\move
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "MODE=%~2"
if "%MODE%"=="" set "MODE=creature"
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
"%GODOT_BIN%" --path . --resolution 1280x720 -s res://tools/model_preview.gd -- --model=%~1 --mode=%MODE%
exit /b %ERRORLEVEL%
