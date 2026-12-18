@echo off
cd /d "%~dp0"
if exist ".tools\Godot_v4.5.1-stable_win64.exe" (
 start "" ".tools\Godot_v4.5.1-stable_win64.exe" --path "%~dp0."
) else (
 godot --path "%~dp0."
 if errorlevel 1 pause
)
