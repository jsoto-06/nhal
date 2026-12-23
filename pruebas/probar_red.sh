#!/bin/sh
# Lanza un anfitrión y un invitado sin ventana y enseña el resultado. Desde la carpeta Nhal: sh pruebas/probar_red.sh
G=../godot/Godot_v4.8-stable_win64_console.exe
F="FALLA|SCRIPT|RED |at:"
timeout 400 $G --headless --path . -- --red-anfitrion 2>&1 | grep -E "$F" &
sleep 4
timeout 360 $G --headless --path . -- --red-invitado --idioma=en 2>&1 | grep -E "$F"
wait
