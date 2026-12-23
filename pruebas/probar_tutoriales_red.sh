#!/bin/sh
# Un anfitrión y dos invitados sin ventana, cada uno con sus propios datos. Desde la carpeta Nhal: sh pruebas/probar_tutoriales_red.sh
G=../godot/Godot_v4.8-stable_win64_console.exe
T=$(mktemp -d); mkdir "$T/avisos"; A=$(cygpath -m "$T/avisos")
for q in 0 1 2; do
  mkdir "$T/$q"
  APPDATA=$(cygpath -w "$T/$q") timeout 170 $G --headless --path . res://pruebas/tutoriales_red.tscn -- --quien=$q "--avisos=$A" 2>&1 | grep -E "bien|MAL|SCRIPT|Parse|at:" &
done
wait
rm -rf "$T"
