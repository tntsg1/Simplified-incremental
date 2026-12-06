@echo off
setlocal
set "SKYGUARD_ENGINE=%~dp0..\godot47\Godot_v4.7-stable_win64.exe"
if not exist "%SKYGUARD_ENGINE%" (
  echo Godot 4.7 executable was not found in the adjacent godot47 folder.
  pause
  exit /b 1
)
start "" "%SKYGUARD_ENGINE%" --path "%~dp0." --resolution 1280x720 res://scenes/industry_prototype.tscn
