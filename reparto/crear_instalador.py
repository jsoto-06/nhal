# Crea ..\Nhal_instalador.exe con lo que haya en ..\Nhal_para_amigos. No hace falta instalar nada: usa el compilador de Windows.
#   python reparto\crear_instalador.py
import os, subprocess, zipfile

aqui = os.path.dirname(os.path.abspath(__file__))
base = os.path.dirname(os.path.dirname(aqui))
juego = os.path.join(base, "Nhal_para_amigos")
salida = os.path.join(base, "Nhal_instalador.exe")
net = r"C:\Windows\Microsoft.NET\Framework64\v4.0.30319"
subprocess.run([os.path.join(net, "csc.exe"), "/nologo", "/target:winexe", "/platform:x64", "/optimize", "/codepage:65001",
    "/out:" + salida, "/win32icon:" + os.path.join(os.path.dirname(aqui), "arte", "icono.ico"),
    "/win32manifest:" + os.path.join(aqui, "instalador.manifest"),
    *("/r:" + d for d in ("System.IO.Compression.dll", "System.Windows.Forms.dll", "System.Drawing.dll", "Microsoft.CSharp.dll")),
    os.path.join(aqui, "instalador.cs")], check=True)
with open(salida, "rb") as f:
    programa = f.read()
with zipfile.ZipFile(salida, "a", zipfile.ZIP_DEFLATED, compresslevel=6) as z:  # se pega detrás del programa
    for n in ("Nhal.exe", "LEEME.txt", "CREDITOS.txt"):
        z.write(os.path.join(juego, n), n)
    z.writestr("desinstalar.exe", programa)
with zipfile.ZipFile(salida) as z:
    assert z.testzip() is None
print(salida, os.path.getsize(salida) // 10**6, "MB")
