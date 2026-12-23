# Hace las tres voces del lobo por ordenador (sin grabaciones de nadie). Necesita numpy y ffmpeg.
#   python pruebas/hacer_voz_lobo.py
import subprocess
import numpy as np

HZ = 44100
azar = np.random.default_rng(5)


def curva(n, puntos):
    x, y = zip(*puntos)
    return np.interp(np.linspace(0, 1, n), x, y)


def garganta(f0, resonancias, caida):
    """Armónicos de f0, más fuertes cerca de cada resonancia (frecuencia, ancho, fuerza)."""
    fase = 2 * np.pi * np.cumsum(f0) / HZ
    s = np.zeros_like(f0)
    for k in range(1, 40):
        f = f0 * k
        fuerza = sum(g * np.exp(-((f - c) / a) ** 2) for c, a, g in resonancias) + 0.02
        s += np.sin(k * fase) * fuerza / k ** caida * (f < 9000)
    return s


def soplo(n, bajo, alto):
    e = np.fft.rfft(azar.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / HZ)
    e *= np.exp(-((f - (bajo + alto) / 2) / (alto - bajo)) ** 2)
    s = np.fft.irfft(e, n)
    return s / np.abs(s).max()


def suave(n, por_segundo):
    """Ruido lento, para que nada suene fijo."""
    m = max(4, int(n / HZ * por_segundo))
    return np.interp(np.linspace(0, m - 1, n), np.arange(m), azar.standard_normal(m))


def guardar(nombre, s):
    s = s / np.abs(s).max() * 0.5
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(HZ), "-ac", "1", "-i", "-",
        "-c:a", "libvorbis", "-q:a", "5", f"audio/sfx/animales/{nombre}.ogg"], input=s.astype("<f4").tobytes(), check=True)


# Aullido: sube, se sostiene temblando un poco y cae. Con el eco del monte.
n = int(3.6 * HZ)
t = np.arange(n) / HZ
f0 = curva(n, [(0, 270), (0.10, 400), (0.20, 545), (0.27, 525), (0.62, 505), (0.80, 455), (1, 300)])
f0 *= 1 + 0.010 * np.sin(2 * np.pi * 5.3 * t) * curva(n, [(0, 0), (0.3, 0.3), (0.7, 1), (1, 1)]) + 0.004 * suave(n, 14)
voz = garganta(f0, [(520, 260, 1.0), (1050, 300, 0.35), (2500, 500, 0.10)], 0.7) * (1 + 0.06 * suave(n, 20))
voz += 0.035 * soplo(n, 400, 1800)
voz *= curva(n, [(0, 0), (0.07, 0.5), (0.2, 1), (0.7, 0.85), (0.9, 0.3), (1, 0)])
cola = int(1.3 * HZ)
eco = soplo(cola, 300, 1500) * np.exp(-np.arange(cola) / HZ * 4.5)
total = n + cola
mojado = np.fft.irfft(np.fft.rfft(voz, total) * np.fft.rfft(eco, total), total)
seco = np.concatenate([voz, np.zeros(cola)])
s = seco / np.abs(seco).max() + 0.30 * mojado / np.abs(mojado).max()
s[-4000:] *= np.linspace(1, 0, 4000)
guardar("lobo_aullido", s)

# Gruñido: golpes graves e irregulares de garganta, con aire.
n = int(1.5 * HZ)
f0 = curva(n, [(0, 62), (0.4, 78), (1, 58)]) * (1 + 0.09 * suave(n, 60))
pulso = (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(f0 / 2.0) / HZ)) ** 2
s = garganta(f0, [(330, 160, 1.0), (850, 260, 0.7), (1900, 500, 0.35)], 0.25)
s = s / np.abs(s).max() + 0.55 * soplo(n, 500, 2200) * pulso
s *= (0.55 + 0.45 * pulso) * curva(n, [(0, 0), (0.1, 0.8), (0.5, 1), (0.85, 0.6), (1, 0)])
guardar("lobo_grunido", np.tanh(1.8 * s / np.abs(s).max()))

# Quejido: corto, agudo y hacia abajo.
n = int(0.55 * HZ)
f0 = curva(n, [(0, 620), (0.15, 1080), (0.5, 900), (1, 560)]) * (1 + 0.012 * suave(n, 40))
s = garganta(f0, [(1000, 400, 1.0), (2300, 600, 0.4)], 0.8) + 0.04 * soplo(n, 900, 3000)
guardar("lobo_quejido", s * curva(n, [(0, 0), (0.08, 1), (0.6, 0.6), (1, 0)]))
