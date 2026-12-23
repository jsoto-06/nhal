@echo off
cd /d "%~dp0"
if not exist "..\godot\Godot_v4.8-stable_win64.exe" (
  echo Falta Godot: tiene que estar en la carpeta "godot" junto a la carpeta Nhal.
  pause
  exit /b
)
start "" "..\godot\Godot_v4.8-stable_win64.exe" --path . --resolution 1600x900 res://arte/referencia_costa.tscn
