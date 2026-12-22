@echo off
rem Builds models from the Blender scripts in art\blender into assets\models\<name>\.
rem   tools\build_models.cmd                 builds art\blender\creatures.py
rem   tools\build_models.cmd creatures       the same, names one or more model scripts
rem Needs Blender 5.2: "blender" on PATH, or set BLENDER_BIN to blender.exe first.
rem Then check the result: tools\model_preview.cmd res://assets/models/creatures/wolf.glb
setlocal
cd /d "%~dp0.."
if "%BLENDER_BIN%"=="" set "BLENDER_BIN=blender"
set "NAMES=%*"
if "%NAMES%"=="" set "NAMES=creatures"
for %%N in (%NAMES%) do (
    "%BLENDER_BIN%" -b --factory-startup --python-exit-code 1 -P art\blender\%%N.py -- assets\models\%%N || exit /b 1
)
exit /b 0
