# Esculpe los seis monstruos: cada uno se modela con volúmenes que se funden entre sí (huesos, músculos, placas),
# se convierte en malla y a cada punto se le apunta qué huesos lo mueven. Necesita numpy y scipy.
#   python arte/monstruos/esculpir.py <carpeta temporal> [nombres]    y después    res://pruebas/hacer_monstruos.tscn
# Miran hacia -z, pisan en y = 0 y miden en metros.
import sys, json, os
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree

V = lambda *a: np.array(a, float)
rng = np.random.default_rng(7)
_vol = {}


def ruido(p, frec, sem=0):
    if sem not in _vol:
        _vol[sem] = ndimage.spline_filter(np.random.default_rng(sem).uniform(-1, 1, (24, 24, 24)), mode='grid-wrap').astype('f4')
    return ndimage.map_coordinates(_vol[sem], (p * frec).reshape(-1, 3).T, order=3, mode='grid-wrap', prefilter=False).reshape(p.shape[:-1]) * 1.4


def giro(rx=0, ry=0, rz=0):
    c, s = np.cos, np.sin
    X = np.array([[1, 0, 0], [0, c(rx), -s(rx)], [0, s(rx), c(rx)]])
    Y = np.array([[c(ry), 0, s(ry)], [0, 1, 0], [-s(ry), 0, c(ry)]])
    Z = np.array([[c(rz), -s(rz), 0], [s(rz), c(rz), 0], [0, 0, 1]])
    return Y @ X @ Z


class Bicho:
    def __init__(b, nombre, paso=0.045):
        b.nombre, b.paso, b.huesos, b.grupos, b.tubos = nombre, paso, {}, {}, {}
        b.relieve, b.tinte = {}, {}

    def hueso(b, n, padre, *p):
        b.huesos[n] = (padre, V(*p))

    def _pon(b, g, d):
        b.grupos.setdefault(g, []).append(d)

    # cápsula de un punto a otro con radios distintos
    def cap(b, g, h, a, c, ra, rb, k=0.1, op='+'):
        b._pon(g, dict(t='c', a=V(*a), b=V(*c), ra=ra, rb=rb, h=h, k=k, op=op))

    def elip(b, g, h, c, r, k=0.12, rot=(0, 0, 0), op='+'):
        b._pon(g, dict(t='e', c=V(*c), r=V(*r), R=giro(*rot), h=h, k=k, op=op))

    # Un cuerno, diente, garra o tentáculo: un tubo por una curva. "hs" son los huesos que lo mueven, de la base a la punta.
    def tubo(b, g, hs, pts, r0, r1, lados=9, tramos=14, anillos=0.0, curva=1.0, col=None):
        pts = np.array(pts, float)
        if isinstance(hs, str): hs = [hs]
        P = np.vstack([2 * pts[0] - pts[1], pts, 2 * pts[-1] - pts[-2]])
        t = np.linspace(0, len(pts) - 1 - 1e-6, tramos)
        i = t.astype(int); f = (t - i)[:, None]
        p0, p1, p2, p3 = P[i], P[i + 1], P[i + 2], P[i + 3]
        C = .5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f**2 + (3 * p1 - p0 - 3 * p2 + p3) * f**3)
        T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        n = np.cross(T[0], [0, 0, 1.0]); n = n if np.linalg.norm(n) > .1 else np.cross(T[0], [1.0, 0, 0])
        u = np.linspace(0, 1, tramos)
        R = r1 + (r0 - r1) * (1 - u**curva)
        if anillos: R = R * (1 + anillos * np.sin(u * tramos * 1.9))
        vs, ns = [], []
        a = np.linspace(0, 2 * np.pi, lados, endpoint=False)
        for q in range(tramos):
            n = n - T[q] * n.dot(T[q]); n /= np.linalg.norm(n)
            m = np.cross(T[q], n)
            d = np.cos(a)[:, None] * n + np.sin(a)[:, None] * m
            vs.append(C[q] + d * R[q]); ns.append(d)
        vs.append(C[-1:] + T[-1:] * R[-1]); ns.append(T[-1:])
        vs, ns = np.vstack(vs), np.vstack(ns)
        ix = []
        for q in range(tramos - 1):
            for l in range(lados):
                A, B = q * lados + l, q * lados + (l + 1) % lados
                ix += [A, B, A + lados, B, B + lados, A + lados]
        for l in range(lados):
            ix += [(tramos - 1) * lados + l, (tramos - 1) * lados + (l + 1) % lados, tramos * lados]
        for l in range(1, lados - 1): ix += [0, l, l + 1]  # tapa de la base
        uu = np.append(np.repeat(u, lados), 1.0) * (len(hs) - 1)
        W = np.zeros((len(vs), len(hs)))
        i0 = np.minimum(uu.astype(int), len(hs) - 1); i1 = np.minimum(i0 + 1, len(hs) - 1)
        W[np.arange(len(vs)), i0] += 1 - (uu - i0); W[np.arange(len(vs)), i1] += uu - i0
        c = np.ones((len(vs), 4)); c[:, :3] = (.55 + .45 * np.append(np.repeat(u, lados), 1.0))[:, None]
        if col is not None: c[:, :3] *= col
        c[:, 3] = 0
        b.tubos.setdefault(g, []).append((vs, ns, np.array(ix), W, hs, c))

    # Una bola con pupila que mira hacia "mira"
    def ojo(b, h, c, r, mira=(0, 0, -1), color=(1, .7, .2)):
        la, lo = np.meshgrid(np.linspace(0, np.pi, 13), np.linspace(0, 2 * np.pi, 20, endpoint=False), indexing='ij')
        d = np.stack([np.sin(la) * np.cos(lo), np.cos(la), np.sin(la) * np.sin(lo)], -1).reshape(-1, 3)
        ix = []
        for i in range(12):
            for j in range(20):
                A, B = i * 20 + j, i * 20 + (j + 1) % 20
                ix += [A, B, A + 20, B, B + 20, A + 20]
        m = V(*mira) / np.linalg.norm(mira)
        fr = d @ m
        lado = np.abs(d @ np.cross(m, [0, 1, 0]))
        c4 = np.ones((len(d), 4)); c4[:, :3] = np.array(color)
        c4[(fr > .75) & (lado < .22), :3] = .01
        c4[:, 3] = 1
        b.tubos.setdefault('ojo', []).append((V(*c) + d * r, d, np.array(ix), np.ones((len(d), 1)), [h], c4))

    def _dist(b, q, p):
        if q['t'] == 'c':
            ab = q['b'] - q['a']; w = p - q['a']
            t = np.clip((w @ ab) / (ab @ ab + 1e-9), 0, 1)
            return np.linalg.norm(w - t[..., None] * ab, axis=-1) - (q['ra'] + (q['rb'] - q['ra']) * t)
        w = (p - q['c']) @ q['R']
        k0 = np.linalg.norm(w / q['r'], axis=-1); k1 = np.linalg.norm(w / q['r']**2, axis=-1)
        return k0 * (k0 - 1) / (k1 + 1e-9)

    def campo(b, g, p):
        f = None
        for q in b.grupos[g]:
            d = b._dist(q, p)
            k = q['k']
            if q['op'] == '+':
                if f is None: f = d; continue
                h = np.clip(.5 + .5 * (f - d) / k, 0, 1); f = f * (1 - h) + d * h - k * h * (1 - h)
            else:
                h = np.clip(.5 - .5 * (f + d) / k, 0, 1); f = f * (1 - h) - d * h + k * h * (1 - h)
        return b.relieve[g](p, f) if g in b.relieve else f

    def malla(b, g):
        lo = np.min([np.minimum(q['a'] - q['ra'], q['b'] - q['rb']) if q['t'] == 'c' else q['c'] - q['r'].max() for q in b.grupos[g] if q['op'] == '+'], 0) - .3
        hi = np.max([np.maximum(q['a'] + q['ra'], q['b'] + q['rb']) if q['t'] == 'c' else q['c'] + q['r'].max() for q in b.grupos[g] if q['op'] == '+'], 0) + .3
        s = b.paso; n = np.ceil((hi - lo) / s).astype(int) + 1
        F = np.empty(n, 'f4')
        ys, zs = np.arange(n[1]) * s + lo[1], np.arange(n[2]) * s + lo[2]
        for i in range(0, n[0], 8):
            xs = np.arange(i, min(i + 8, n[0])) * s + lo[0]
            F[i:i + 8] = b.campo(g, np.stack(np.meshgrid(xs, ys, zs, indexing='ij'), -1))
        den = F < 0
        et, cuantas = ndimage.label(den)  # fuera los pedacitos sueltos
        if cuantas > 1:
            t = np.bincount(et.ravel()); t[0] = 0
            for c in np.nonzero(t < t.max() * .02)[0]:
                if c: F[et == c] = .02
            den = F < 0
        c = np.zeros(n - 1, 'i4')
        for d in np.ndindex(2, 2, 2):
            c += den[d[0]:n[0] - 1 + d[0], d[1]:n[1] - 1 + d[1], d[2]:n[2] - 1 + d[2]]
        cel = np.argwhere((c > 0) & (c < 8))
        num = -np.ones(n - 1, 'i4'); num[tuple(cel.T)] = np.arange(len(cel))
        suma, cu = np.zeros((len(cel), 3)), np.zeros(len(cel))
        for e in range(3):
            for o in np.ndindex(2, 2):
                d0 = np.insert(np.array(o), e, 0); d1 = d0.copy(); d1[e] = 1
                f0, f1 = F[tuple((cel + d0).T)], F[tuple((cel + d1).T)]
                x = (f0 < 0) != (f1 < 0)
                t = np.where(x, f0 / (f0 - f1 + 1e-12), 0)
                suma[x] += (cel + d0)[x]; suma[x, e] += t[x]; cu += x
        P = (suma / cu[:, None]) * s + lo
        ix = []
        for e in range(3):
            u, v = (e + 1) % 3, (e + 2) % 3
            sl0 = [slice(None)] * 3; sl1 = [slice(None)] * 3; sl0[e] = slice(0, -1); sl1[e] = slice(1, None)
            A, B = den[tuple(sl0)], den[tuple(sl1)]
            for signo, M in ((1, A & ~B), (0, ~A & B)):
                g0 = np.argwhere(M); g0 = g0[(g0[:, u] > 0) & (g0[:, v] > 0)]
                g0 = g0[(g0[:, u] < n[u] - 1) & (g0[:, v] < n[v] - 1)]
                q = []
                for du, dv in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    c2 = g0.copy(); c2[:, u] -= du; c2[:, v] -= dv; q.append(num[tuple(c2.T)])
                a, b2, c3, d2 = q
                ix.append(np.stack([a, b2, c3, a, c3, d2] if signo else [a, c3, b2, a, d2, c3], 1).reshape(-1))
        ix = np.concatenate(ix)
        G = lambda p, e=.02: np.stack([b.campo(g, p + d) - b.campo(g, p - d) for d in np.eye(3) * e], -1) / (2 * e)
        for _ in range(2):
            gr = G(P); P = P - gr * np.clip(b.campo(g, P), -s, s)[:, None] / (np.sum(gr**2, 1)[:, None] + .05)
        N = G(P); N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
        # hundido = oscuro: cuánto aire hay delante de cada punto
        ao = np.ones(len(P))
        for r in (.06, .14, .3):
            ao *= np.clip(.35 + .65 * b.campo(g, P + N * r) / r, .25, 1)
        ao = np.clip(ao * 1.15, .12, 1)
        C = np.ones((len(P), 4)); C[:, 3] = 0
        if g in b.tinte: C = b.tinte[g](P, N, C)
        C[:, :3] *= ao[:, None]
        hs = sorted({q['h'] for q in b.grupos[g] if q['op'] == '+'})
        D = np.full((len(P), len(hs)), 9.0)
        for q in b.grupos[g]:
            if q['op'] == '+':
                i = hs.index(q['h']); D[:, i] = np.minimum(D[:, i], b._dist(q, P))
        W = np.exp(-(D - D.min(1)[:, None]) / .07)
        return P, N, ix, W, hs, C

    def guardar(b, donde):
        nh = list(b.huesos)
        cab = dict(nombre=b.nombre, huesos=[[n, nh.index(b.huesos[n][0]) if b.huesos[n][0] else -1, *b.huesos[n][1]] for n in nh], grupos=[])
        datos = b''
        tri = 0
        for g in list(b.grupos) + [t for t in b.tubos if t not in b.grupos]:
            partes = ([b.malla(g)] if g in b.grupos else []) + b.tubos.get(g, [])
            ps, ns, cs, bi, bw, ix, base = [], [], [], [], [], [], 0
            for P, N, I, W, hs, C in partes:
                W4 = np.zeros((len(P), max(4, W.shape[1]))); W4[:, :W.shape[1]] = W
                o = np.argsort(-W4, 1)[:, :4]; w = np.take_along_axis(W4, o, 1); w /= w.sum(1)[:, None]
                mapa = np.array([nh.index(h) for h in hs] + [0] * 4)
                ps.append(P); ns.append(N); cs.append(C); bi.append(mapa[o]); bw.append(w)
                # que cada triángulo mire hacia fuera (Godot: sentido de las agujas del reloj)
                T = I.reshape(-1, 3); cara = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
                mal = np.sum(cara * N[T].sum(1), 1) > 0
                T = np.where(mal[:, None], T[:, [0, 2, 1]], T)
                ix.append(T.reshape(-1) + base); base += len(P)
            arr = [np.concatenate(ps).astype('<f4'), np.concatenate(ns).astype('<f4'), np.clip(np.concatenate(cs), 0, 1).astype('<f4'),
                   np.concatenate(bi).astype('<i4'), np.concatenate(bw).astype('<f4'), np.concatenate(ix).astype('<i4')]
            cab['grupos'].append([g, len(arr[0]), len(arr[5])]); tri += len(arr[5]) // 3
            datos += b''.join(a.tobytes() for a in arr)
        open(os.path.join(donde, b.nombre + '.json'), 'w').write(json.dumps(cab))
        open(os.path.join(donde, b.nombre + '.bin'), 'wb').write(datos)
        print(b.nombre, tri, 'triángulos')


def lados(f):
    f(1, 'D'); f(-1, 'I')


def dientes(b, h, centro, ancho, fondo, n, largo, abajo, r=.03, abre=1.0, sem=1):
    """Una fila de dientes en arco de herradura, hacia abajo o hacia arriba."""
    q = np.random.default_rng(sem)
    for i in range(n):
        a = (i / (n - 1) - .5) * np.pi * abre
        p = V(*centro) + V(np.sin(a) * ancho, 0, -np.cos(a) * fondo)
        l = largo * q.uniform(.6, 1.15) * (1.25 if abs(abs(i / (n - 1) - .5) - .22) < .06 else 1)
        s = -1 if abajo else 1
        b.tubo('hueso', h, [p, p + V(np.sin(a) * .03, s * l * .55, -.03), p + V(0, s * l, .02)], r, .004, 6, 6)


def garras(b, g, h, mano, dirs, largo, grueso, garra, hu='cuerno'):
    for d in dirs:
        d = V(*d); d /= np.linalg.norm(d)
        a = V(*mano); m = a + d * largo * .5 + V(0, .05, 0); f = a + d * largo + V(0, -.05, 0)
        b.cap(g, h, a, m, grueso, grueso * .85, .05); b.cap(g, h, m, f, grueso * .85, grueso * .62, .03)
        b.elip(g, h, m, V(1, 1, 1) * grueso * 1.12, .03)
        b.tubo(hu, h, [f - d * .03, f + d * garra * .5 + V(0, -.01, 0), f + d * garra * .85 + V(0, -garra * .42, 0)], grueso * .6, .006, 7, 9)


# ------------------------------------------------------------------ El Ahogado
def ahogado():
    b = Bicho('ahogado', .042)
    b.hueso('raiz', None, 0, 1.3, .1); b.hueso('pecho', 'raiz', 0, 1.75, .05); b.hueso('cuello', 'pecho', 0, 2.45, -.35)
    b.hueso('cabeza', 'cuello', 0, 2.65, -.75); b.hueso('mandibula', 'cabeza', 0, 2.5, -.78)
    P = 'piel'
    b.elip(P, 'raiz', (0, 1.25, .15), (.6, .5, .5)); b.elip(P, 'raiz', (0, 1.5, -.12), (.74, .66, .72), .2)   # vientre hinchado
    b.elip(P, 'pecho', (0, 2.05, 0), (.92, .6, .6), .22); b.elip(P, 'pecho', (0, 2.48, .22), (.74, .42, .52), .2)  # joroba
    b.cap(P, 'cuello', (0, 2.45, -.2), (0, 2.68, -.7), .4, .32, .2)
    b.elip(P, 'cabeza', (0, 2.78, -.92), (.4, .34, .46), .12); b.elip(P, 'cabeza', (0, 2.72, -1.25), (.3, .2, .26), .1)
    b.elip(P, 'cabeza', (0, 2.97, -.75), (.24, .2, .42), .1)

    def lado(s, n):
        b.hueso('hombro' + n, 'pecho', s * .9, 2.35, -.12); b.hueso('codo' + n, 'hombro' + n, s * 1.42, 1.5, -.2); b.hueso('mano' + n, 'codo' + n, s * 1.5, .75, -.85)
        b.hueso('cadera' + n, 'raiz', s * .45, 1.2, .15); b.hueso('rodilla' + n, 'cadera' + n, s * .72, .75, -.2); b.hueso('pie' + n, 'rodilla' + n, s * .68, .2, .1)
        b.elip(P, 'pecho', (s * .4, 2.12, -.42), (.38, .26, .2), .1, (0, s * .3, 0))  # pectoral caído
        b.cap(P, 'pecho', (s * .3, 2.55, -.1), (s * .85, 2.42, -.1), .3, .3, .15)
        b.elip(P, 'hombro' + n, (s * .98, 2.32, -.1), (.36, .38, .36), .1)
        b.cap(P, 'hombro' + n, (s * 1.0, 2.25, -.12), (s * 1.42, 1.5, -.2), .27, .19, .08); b.elip(P, 'hombro' + n, (s * 1.17, 1.95, -.24), (.2, .32, .2), .1, (0, 0, s * .5))
        b.cap(P, 'codo' + n, (s * 1.42, 1.5, -.2), (s * 1.5, .78, -.82), .2, .17, .06); b.elip(P, 'codo' + n, (s * 1.47, 1.28, -.42), (.24, .22, .34), .1, (.8, 0, 0))
        b.tubo('cuerno', 'codo' + n, [(s * 1.45, 1.5, -.05), (s * 1.55, 1.6, .2), (s * 1.6, 1.85, .42)], .1, .01)  # espolón del codo
        b.elip(P, 'mano' + n, (s * 1.5, .62, -.95), (.21, .13, .24), .08, (.5, 0, 0))
        garras(b, P, 'mano' + n, (s * 1.5, .6, -1.02), [(s * -.55, -.55, -.7), (s * -.18, -.5, -1), (s * .2, -.5, -1), (s * .6, -.5, -.75)], .4, .075, .3)
        b.elip(P, 'cadera' + n, (s * .5, 1.12, .12), (.34, .36, .36), .12); b.cap(P, 'cadera' + n, (s * .5, 1.15, .1), (s * .72, .72, -.22), .3, .2, .1)
        b.cap(P, 'rodilla' + n, (s * .72, .72, -.22), (s * .68, .2, .12), .2, .13, .07); b.elip(P, 'rodilla' + n, (s * .73, .76, -.33), (.14, .16, .12), .06)
        b.elip(P, 'pie' + n, (s * .7, .11, -.08), (.2, .11, .34), .08)
        garras(b, P, 'pie' + n, (s * .7, .1, -.3), [(s * -.4, 0, -1), (0, 0, -1), (s * .4, 0, -1)], .24, .07, .2)
        for i in range(5):  # costillas marcadas
            y = 2.05 - i * .15; r = .9 - i * .05
            q = [V(s * r * np.sin(a), y - .1 * np.cos(a), .02 - r * .68 * np.cos(a)) for a in (.55, .95, 1.35, 1.8)]
            for u, v in zip(q, q[1:]): b.cap(P, 'pecho' if i < 3 else 'raiz', u, v, .045, .045, .05)
        b.elip(P, 'cabeza', (s * .2, 2.86, -1.16), (.13, .11, .12), .04, op='-')  # cuenca
        b.cap(P, 'cabeza', (s * .08, 2.96, -1.27), (s * .34, 2.99, -1.0), .06, .07, .05)  # ceja
        b.ojo('cabeza', (s * .2, 2.86, -1.13), .075, (s * .15, -.1, -1), (1, .16, .05))
        b.cap('boca', 'mandibula', (s * .27, 2.5, -.82), (s * .2, 2.33, -1.35), .1, .07, .08)
        for i in range(3):  # aletas rotas
            b.tubo('cuerno', 'cabeza', [(s * .34, 2.85 - i * .1, -.75), (s * (.55 + i * .03), 2.95 - i * .12, -.6), (s * (.75 + i * .02), 3.05 - i * .2, -.35)], .04, .008, 6, 9)
    lados(lado)
    b.elip(P, 'cabeza', (0, 2.52, -1.18), (.26, .14, .42), .06, op='-')
    b.cap('boca', 'mandibula', (-.2, 2.33, -1.35), (.2, 2.33, -1.35), .08, .08, .06); b.elip('boca', 'mandibula', (0, 2.36, -1.0), (.24, .07, .32), .08)
    dientes(b, 'cabeza', (0, 2.62, -1.06), .23, .4, 15, .19, True); dientes(b, 'mandibula', (0, 2.38, -1.02), .2, .38, 13, .17, False, sem=3)
    b.elip('boca', 'mandibula', (0, 2.43, -1.05), (.1, .06, .26), .04)
    q = np.random.default_rng(5)
    for i in range(9):  # espinas del lomo
        y = [3.0, 2.98, 2.9, 2.75, 2.5, 2.25, 2.0, 1.75, 1.5][i]; z = [-.35, -.05, .3, .55, .7, .72, .68, .66, .62][i]
        l = [.3, .45, .6, .62, .55, .45, .35, .28, .2][i]
        b.tubo('cuerno', 'cuello' if i < 1 else ('pecho' if i < 6 else 'raiz'), [(0, y - .12, z - .06), (0, y + l * .5, z + l * .25), (0, y + l * .8, z + l * .85)], .085, .008)
    for i in range(16):  # algas y barbas que cuelgan
        a = q.uniform(-1, 1); s = np.sign(a)
        o = V(a * .28, 2.33, -1.3 + abs(a) * .35) if i < 8 else V(s * q.uniform(.5, 1.05), q.uniform(2.15, 2.5), q.uniform(-.3, .35))
        l = q.uniform(.4, .8) if i < 8 else q.uniform(.6, 1.2)
        f = V(q.uniform(-.1, .1), 0, q.uniform(-.12, .12)) + (V(s * .22, 0, 0) if i >= 8 else 0)
        b.tubo('alga', 'mandibula' if i < 8 else 'pecho', [o, o + f + V(0, -l * .4, 0), o + f * .7 + V(0, -l, 0)], .035 if i < 8 else .05, .01, 5, 9)
    def rel(p, f):
        arr = np.sin(p[..., 1] * 26 + ruido(p, 1.6, 2) * 5) * .012 * np.clip(ruido(p, 1.1, 3) + .6, 0, 1)  # pliegues
        return f + ruido(p, 3.2, 1) * .02 + ruido(p, 8, 4) * .014 + arr
    b.relieve[P] = rel; b.relieve['boca'] = lambda p, f: f + ruido(p, 9, 4) * .012
    def tin(p, n, c):
        barriga = np.clip(-n[:, 2] * .8 - .1, 0, 1) * np.clip((2.4 - p[:, 1]) / .8, 0, 1)
        c[:, :3] = V(.62, .78, .60) * (1 - barriga[:, None]) + V(1.0, 1.05, .82) * barriga[:, None]
        c[:, 3] = np.clip(n[:, 1] * 1.4 + ruido(p, 2.2, 6) * .9 - .35, 0, 1)  # musgo por arriba
        return c
    b.tinte[P] = tin
    return b


# ------------------------------------------------------------------ Gorm
def gorm():
    b = Bicho('gorm', .046)
    b.hueso('raiz', None, 0, 1.35, .15); b.hueso('pecho', 'raiz', 0, 1.9, .1); b.hueso('cabeza', 'pecho', 0, 2.95, -.75); b.hueso('mandibula', 'cabeza', 0, 2.72, -.8)
    P = 'piel'
    b.elip(P, 'raiz', (0, 1.35, .15), (.72, .5, .58), .1); b.elip(P, 'raiz', (0, 1.65, .05), (.78, .45, .62), .12)
    b.elip(P, 'pecho', (0, 2.35, .05), (1.3, .72, .82), .15); b.elip(P, 'pecho', (0, 2.85, .3), (1.05, .5, .65), .12)
    b.elip(P, 'cabeza', (0, 2.98, -1.0), (.42, .36, .46), .08); b.elip(P, 'cabeza', (0, 3.2, -1.12), (.48, .13, .34), .05)  # visera
    b.cap(P, 'cabeza', (0, 2.8, -.4), (0, 2.95, -.9), .45, .38, .1); b.elip(P, 'cabeza', (0, 2.92, -1.42), (.15, .18, .12), .04)
    b.elip(P, 'cabeza', (0, 2.72, -1.35), (.27, .1, .3), .04, op='-')

    def lado(s, n):
        b.hueso('hombro' + n, 'pecho', s * 1.25, 2.6, 0); b.hueso('codo' + n, 'hombro' + n, s * 1.8, 1.6, .05); b.hueso('mano' + n, 'codo' + n, s * 1.85, .7, -.4)
        b.hueso('cadera' + n, 'raiz', s * .55, 1.25, .15); b.hueso('rodilla' + n, 'cadera' + n, s * .78, .75, -.05); b.hueso('pie' + n, 'rodilla' + n, s * .78, .2, .05)
        b.elip(P, 'pecho', (s * .55, 2.35, -.55), (.55, .42, .3), .06, (0, s * .25, 0)); b.elip(P, 'raiz', (s * .27, 1.75, -.48), (.24, .2, .16), .04); b.elip(P, 'raiz', (s * .25, 1.38, -.4), (.22, .2, .16), .04)
        b.elip(P, 'hombro' + n, (s * 1.42, 2.72, .05), (.62, .56, .6), .07); b.cap(P, 'hombro' + n, (s * 1.45, 2.5, .05), (s * 1.8, 1.6, .05), .4, .3, .07)
        b.elip(P, 'codo' + n, (s * 1.82, 1.55, .08), (.33, .3, .33), .05); b.cap(P, 'codo' + n, (s * 1.85, 1.4, -.05), (s * 1.88, .8, -.36), .38, .5, .06)
        b.elip(P, 'mano' + n, (s * 1.88, .55, -.52), (.5, .4, .46), .05)
        for i in range(4):  # nudillos y dedos cerrados
            x = s * (1.55 + i * .22)
            b.elip(P, 'mano' + n, (x, .5, -.92), (.13, .18, .17), .03); b.elip(P, 'mano' + n, (x, .25, -.8), (.12, .14, .2), .03)
        b.elip(P, 'mano' + n, (s * 1.38, .45, -.6), (.15, .22, .24), .04)
        b.cap(P, 'cadera' + n, (s * .55, 1.25, .12), (s * .78, .72, -.08), .42, .34, .07); b.cap(P, 'rodilla' + n, (s * .78, .7, -.08), (s * .78, .22, .05), .32, .36, .06)
        b.elip(P, 'rodilla' + n, (s * .78, .78, -.32), (.24, .24, .16), .04); b.elip(P, 'pie' + n, (s * .8, .14, -.15), (.4, .17, .5), .05)
        for i in range(3): b.elip(P, 'pie' + n, (s * (.57 + i * .22), .12, -.58), (.12, .12, .17), .03)
        b.elip(P, 'cabeza', (s * .2, 3.02, -1.36), (.13, .07, .14), .03, op='-'); b.ojo('cabeza', (s * .2, 3.02, -1.3), .07, (0, 0, -1), (1, .55, .12))
        b.cap(P, 'mandibula', (s * .33, 2.72, -.9), (s * .22, 2.5, -1.4), .16, .13, .05)
        b.tubo('cuerno', 'cabeza', [(s * .32, 3.12, -.9), (s * .75, 3.35, -.85), (s * .98, 3.2, -1.3), (s * .85, 3.05, -1.7)], .17, .02, 10, 20, .05)
        for i, (x, y, z, l) in enumerate([(1.35, 3.1, .15, .75), (1.7, 2.95, .1, .5), (1.05, 3.1, .45, .6), (1.6, 2.7, .45, .45)]):  # cristales de roca
            b.tubo('cuerno', 'hombro' + n, [(s * x, y - .15, z), (s * (x + .1), y + l * .5, z + .08), (s * (x + .17), y + l, z + .22)], .17, .015, 5, 6)
    lados(lado)
    b.cap(P, 'mandibula', (-.22, 2.5, -1.4), (.22, 2.5, -1.4), .15, .15, .05); b.elip(P, 'mandibula', (0, 2.55, -1.1), (.25, .12, .3), .05)
    for s in (-1, 1): b.tubo('hueso', 'mandibula', [(s * .24, 2.55, -1.45), (s * .28, 2.8, -1.55), (s * .24, 3.02, -1.52)], .075, .01)
    dientes(b, 'cabeza', (0, 2.8, -1.1), .24, .32, 9, .12, True, .04)
    for i in range(6): b.tubo('cuerno', 'pecho', [(0, 3.2 - i * .1, .3 + i * .1), (0, 3.55 - i * .16, .5 + i * .12), (0, 3.75 - i * .2, .8 + i * .1)], .16, .015, 5, 6)
    q = np.random.default_rng(11); sem = q.uniform((-2.6, 0, -2), (2.6, 3.9, 1.3), (330, 3)); arbol = cKDTree(sem); bulto = q.uniform(-.05, .06, 330)
    def grieta(p):
        w = p + np.stack([ruido(p, 2.5, 21), ruido(p, 2.5, 22), ruido(p, 2.5, 23)], -1) * .07
        d, i = arbol.query(w.reshape(-1, 3), 2); return (d[:, 1] - d[:, 0]).reshape(p.shape[:-1]), i[:, 0].reshape(p.shape[:-1])
    def rel(p, f):
        d, i = grieta(p)
        return f + np.exp(-(d / .045)**2) * .075 - bulto[i] + ruido(p, 3, 1) * .04 + np.abs(ruido(p, 7, 2)) * .03
    b.relieve[P] = rel
    def tin(p, n, c):
        d, i = grieta(p); c[:, :3] *= (.8 + bulto[i] * 4)[:, None]; c[:, 3] = np.exp(-(d / .05)**2); return c
    b.tinte[P] = tin
    return b


# ------------------------------------------------------------------ Caparazón Hueco
def guardian():
    b = Bicho('guardian', .056)
    b.hueso('raiz', None, 0, 1.1, .3); b.hueso('cabeza', 'raiz', 0, 1.05, -1.15); b.hueso('mandibula', 'cabeza', 0, .9, -1.45)
    P, C = 'piel', 'concha'
    b.elip(C, 'raiz', (0, 1.45, .45), (1.75, 1.2, 1.85), .1); b.elip(C, 'raiz', (0, 2.15, .75), (1.1, .85, 1.15), .25); b.elip(C, 'raiz', (.12, 2.75, 1.05), (.6, .6, .65), .2)
    b.elip(C, 'raiz', (.2, 3.15, 1.25), (.28, .4, .3), .15)
    b.elip(C, 'raiz', (0, .55, .2), (1.55, .75, 1.75), .12, op='-')
    b.elip(P, 'raiz', (0, 1.05, .35), (1.4, .5, 1.5), .15); b.elip(P, 'raiz', (0, 1.0, -.8), (.85, .42, .6), .15)
    b.elip(P, 'cabeza', (0, 1.12, -1.35), (.62, .4, .55), .12); b.elip(P, 'cabeza', (0, 1.32, -1.5), (.5, .16, .42), .08); b.cap(P, 'cabeza', (0, 1.3, -1.3), (0, 1.22, -2.0), .15, .07, .08)
    b.elip(P, 'cabeza', (0, .9, -1.85), (.36, .2, .36), .06, op='-')

    def lado(s, n):
        g = 1.35 if s > 0 else 1.0   # una pinza más grande que la otra
        b.hueso('brazo' + n, 'raiz', s * 1.0, 1.05, -.85); b.hueso('codo' + n, 'brazo' + n, s * 1.85, 1.2, -1.15); b.hueso('pinza' + n, 'codo' + n, s * 1.75, 1.05, -1.75); b.hueso('dedo' + n, 'pinza' + n, s * 1.5, 1.0, -2.1)
        b.elip(P, 'brazo' + n, (s * 1.05, 1.05, -.85), (.34, .3, .34), .08); b.cap(P, 'brazo' + n, (s * 1.1, 1.08, -.88), (s * 1.8, 1.22, -1.12), .22, .29, .07)
        b.elip(P, 'codo' + n, (s * 1.85, 1.2, -1.18), (.3, .29, .3), .04); b.cap(P, 'codo' + n, (s * 1.88, 1.18, -1.3), (s * 1.8, 1.08, -1.68), .2, .27, .05)
        o = V(s * 1.72, 1.02, -2.05)
        b.elip(P, 'pinza' + n, o, V(.42, .36, .55) * g, .06, (0, s * .15, 0)); b.elip(P, 'pinza' + n, o + V(s * .12, .12, .05) * g, V(.33, .32, .38) * g, .05)
        b.cap(P, 'pinza' + n, o + V(s * .2, -.02, -.4) * g, o + V(s * .16, -.02, -.95) * g, .2 * g, .13 * g, .06); b.cap(P, 'pinza' + n, o + V(s * .16, -.02, -.95) * g, o + V(-s * .05, -.02, -1.3) * g, .13 * g, .035 * g, .04)
        b.cap(P, 'dedo' + n, o + V(-s * .22, .02, -.35) * g, o + V(-s * .34, .04, -.85) * g, .16 * g, .1 * g, .03); b.cap(P, 'dedo' + n, o + V(-s * .34, .04, -.85) * g, o + V(-s * .16, .02, -1.2) * g, .1 * g, .03 * g, .03)
        for i in range(5):
            z = -.45 - i * .16
            b.tubo('hueso', 'pinza' + n, [o + V(s * .08, 0, z) * g, o + V(-s * .04, 0, z - .02) * g], .055 * g, .012, 6, 4); b.tubo('hueso', 'dedo' + n, [o + V(-s * .28, .03, z) * g, o + V(-s * .15, .03, z - .02) * g], .05 * g, .012, 6, 4)
        for i in range(4): b.tubo('cuerno', 'pinza' + n, [o + V(s * (.25 + .04 * i), .2, .25 - i * .2) * g, o + V(s * (.42 + .04 * i), .42, .22 - i * .2) * g, o + V(s * (.45 + .04 * i), .6, .12 - i * .2) * g], .08, .008, 7, 7)
        for i, (z, ax) in enumerate([(-.35, -.35), (.45, .05), (1.2, .5)]):  # patas
            h = 'pata%d%s' % (i, n); r = 'canilla%d%s' % (i, n)
            c, k, m, f = V(s * 1.05, .95, z), V(s * 2.0, 1.5, z + ax), V(s * 2.45, .75, z + ax * 1.5), V(s * 2.65, .02, z + ax * 1.8)
            b.hueso(h, 'raiz', *c); b.hueso(r, h, *k)
            b.cap(P, h, c, k, .2, .17, .06); b.elip(P, h, (c + k) / 2 + V(0, .06, 0), (.24, .2, .2), .06); b.elip(P, r, k, (.2, .2, .2), .03); b.cap(P, r, k, m, .16, .13, .04); b.elip(P, r, m, (.15, .15, .15), .02)
            b.cap(P, r, m, m * .4 + f * .6, .12, .08, .03); b.tubo('cuerno', r, [m * .55 + f * .45, m * .25 + f * .75, f], .1, .01, 8, 9)
            for j in range(3): b.tubo('cuerno', r, [k + (m - k) * (.2 + j * .3), k + (m - k) * (.2 + j * .3) + V(s * .16, .12, 0)], .045, .005, 5, 4)
        b.cap(P, 'cabeza', (s * .28, 1.38, -1.55), (s * .42, 1.78, -1.75), .1, .08, .06); b.elip(P, 'cabeza', (s * .43, 1.83, -1.77), (.13, .13, .13), .04)
        b.ojo('cabeza', (s * .44, 1.86, -1.83), .115, (s * .1, -.1, -1), (1, .72, .1))
        b.ojo('cabeza', (s * .17, 1.2, -1.87), .05, (s * .1, 0, -1), (1, .72, .1))
        for i in range(3):  # mandíbulas de fuera
            b.tubo('cuerno', 'mandibula', [(s * (.42 - i * .1), .95 - i * .1, -1.6), (s * (.5 - i * .1), .8 - i * .12, -1.95), (s * (.2 - i * .05), .68 - i * .08, -2.12)], .085 - i * .015, .01, 8, 11)
        b.tubo('cuerno', 'cabeza', [(s * .2, 1.3, -1.85), (s * .5, 1.9, -2.5), (s * 1.0, 2.0, -3.1), (s * 1.6, 1.6, -3.4)], .035, .006, 6, 20)  # antenas
    lados(lado)
    dientes(b, 'cabeza', (0, 1.02, -1.6), .33, .38, 13, .2, True, .04)
    q = np.random.default_rng(3); n0 = 0
    while n0 < 34:  # percebes y púas de la concha
        d = q.normal(size=3); d[1] = abs(d[1]); d /= np.linalg.norm(d); o = V(0, 1.45, .45) + d * V(1.75, 1.2, 1.85)
        if d[1] < .12 or (o[2] < -.9 and abs(o[0]) < .8): continue
        f = float(b.campo(C, o[None])[0])
        for _ in range(12): o = o - d * f * .8; f = float(b.campo(C, o[None])[0])
        l = q.uniform(.1, .2) if n0 % 3 else q.uniform(.5, .95)
        b.tubo('percebe' if n0 % 3 else 'cuerno', 'raiz', [o - d * .06, o + d * l * .6, o + d * l + V(0, 0, l * .3 if n0 % 3 == 0 else 0)], .13 if n0 % 3 else .15, .055 if n0 % 3 else .01, 9, 7, .06); n0 += 1
    def rel(p, f):
        w = p - V(0, 1.3, .4); a = np.arctan2(w[..., 0], w[..., 2] + .3); esp = w[..., 1] * 4.2 + a * .9 + ruido(p, 1.3, 8) * .5
        capa = np.abs(((esp / 2.2) % 1) - .5) * 2  # anillos de crecimiento
        return f - (1 - capa)**2 * .09 + ruido(p, 2.2, 9) * .05 + ruido(p, 6, 10) * .025
    b.relieve[C] = rel
    b.relieve[P] = lambda p, f: f + ruido(p, 4, 1) * .02 + np.maximum(ruido(p, 11, 4) - .25, 0) * -.04
    def tin(p, n, c):
        c[:, :3] = V(1.0, .72, .62) + (V(1.15, 1.0, .8) - V(1.0, .72, .62)) * np.clip(-n[:, 1], 0, 1)[:, None]; return c
    b.tinte[P] = tin
    def tinc(p, n, c):
        c[:, :3] = V(.9, .8, .78); c[:, 3] = np.clip(n[:, 1] + ruido(p, 1.7, 6) * .8 - .5, 0, 1); return c
    b.tinte[C] = tinc
    return b


# ------------------------------------------------------------------ Hiemal
def hiemal():
    b = Bicho('hiemal', .045)
    b.hueso('raiz', None, 0, 1.75, .9); b.hueso('pecho', 'raiz', 0, 1.9, -.1); b.hueso('cuello', 'pecho', 0, 2.25, -.85); b.hueso('cabeza', 'cuello', 0, 2.65, -1.45); b.hueso('mandibula', 'cabeza', 0, 2.5, -1.55); b.hueso('cola', 'raiz', 0, 1.85, 1.5)
    P = 'piel'
    b.elip(P, 'raiz', (0, 1.72, .95), (.58, .62, .72), .15); b.cap(P, 'raiz', (0, 1.72, .9), (0, 1.82, .1), .56, .66, .2)
    b.elip(P, 'pecho', (0, 1.88, -.35), (.76, .86, .82), .2); b.elip(P, 'pecho', (0, 2.45, -.25), (.42, .42, .62), .2)
    b.cap(P, 'cuello', (0, 2.2, -.7), (0, 2.65, -1.35), .56, .36, .15); b.elip(P, 'cuello', (0, 1.95, -1.0), (.42, .5, .36), .15)
    b.elip(P, 'cabeza', (0, 2.72, -1.42), (.3, .3, .3), .1)
    H = 'craneo'  # la cara es un cráneo desnudo
    b.elip(H, 'cabeza', (0, 2.78, -1.65), (.33, .27, .36), .08); b.cap(H, 'cabeza', (0, 2.72, -1.85), (0, 2.58, -2.35), .21, .13, .08); b.elip(H, 'cabeza', (0, 2.55, -2.38), (.15, .11, .14), .06)
    b.elip(H, 'cabeza', (0, 2.66, -2.47), (.075, .07, .1), .03, op='-'); b.elip(H, 'cabeza', (0, 2.42, -1.95), (.17, .07, .45), .04, op='-')
    b.cap(P, 'cola', (0, 1.85, 1.45), (0, 1.45, 1.95), .24, .3, .12); b.cap(P, 'cola', (0, 1.45, 1.95), (0, 1.1, 2.15), .3, .06, .1)

    def lado(s, n):
        b.hueso('hombro' + n, 'pecho', s * .5, 1.75, -.5); b.hueso('codo' + n, 'hombro' + n, s * .68, 1.05, -.3); b.hueso('mano' + n, 'codo' + n, s * .68, .28, -.5)
        b.hueso('cadera' + n, 'raiz', s * .4, 1.65, 1.05); b.hueso('rodilla' + n, 'cadera' + n, s * .6, 1.05, .75); b.hueso('pie' + n, 'rodilla' + n, s * .6, .35, 1.25)
        b.elip(P, 'hombro' + n, (s * .58, 1.85, -.5), (.3, .52, .42), .12, (.2, 0, 0)); b.cap(P, 'hombro' + n, (s * .62, 1.6, -.5), (s * .68, 1.05, -.28), .3, .22, .1)
        b.cap(P, 'codo' + n, (s * .68, 1.05, -.28), (s * .68, .3, -.5), .22, .15, .08); b.elip(P, 'codo' + n, (s * .69, .92, -.33), (.21, .28, .22), .08)
        b.elip(P, 'mano' + n, (s * .68, .15, -.62), (.24, .15, .3), .08); garras(b, P, 'mano' + n, (s * .68, .13, -.72), [(s * -.45, 0, -1), (s * -.12, 0, -1), (s * .2, 0, -1), (s * .5, 0, -.9)], .2, .085, .24)
        b.elip(P, 'cadera' + n, (s * .5, 1.55, 1.0), (.3, .5, .46), .12, (-.3, 0, 0)); b.cap(P, 'cadera' + n, (s * .55, 1.35, .9), (s * .6, 1.02, .72), .32, .22, .1)
        b.cap(P, 'rodilla' + n, (s * .6, 1.02, .75), (s * .6, .38, 1.25), .21, .12, .07); b.cap(P, 'pie' + n, (s * .6, .38, 1.25), (s * .6, .14, .98), .13, .15, .05)
        b.elip(P, 'pie' + n, (s * .6, .13, .85), (.21, .13, .28), .07); garras(b, P, 'pie' + n, (s * .6, .11, .75), [(s * -.4, 0, -1), (0, 0, -1), (s * .4, 0, -1)], .19, .08, .2)
        b.elip(H, 'cabeza', (s * .19, 2.8, -1.93), (.1, .085, .13), .03, op='-'); b.ojo('cabeza', (s * .185, 2.8, -1.87), .055, (s * .2, 0, -1), (.35, .8, 1))
        b.cap(H, 'cabeza', (s * .1, 2.92, -1.98), (s * .3, 2.92, -1.72), .05, .07, .04); b.cap(H, 'cabeza', (s * .28, 2.68, -1.9), (s * .33, 2.62, -1.55), .06, .06, .04)
        b.cap(H, 'mandibula', (s * .25, 2.5, -1.55), (s * .1, 2.28, -2.25), .085, .06, .05)
        A = [(s * .22, 2.95, -1.55), (s * .55, 3.35, -1.35), (s * .95, 3.7, -1.3), (s * 1.15, 4.2, -1.5)]  # cuerna de hielo
        b.tubo('hielo', 'cabeza', A, .13, .02, 8, 18, .04)
        for i, (o, d, l) in enumerate([((.5, 3.3, -1.36), (.1, .7, -.75), .65), ((.75, 3.53, -1.31), (.9, .35, .1), .5), ((.93, 3.68, -1.3), (-.15, .9, .35), .6), ((1.05, 3.95, -1.38), (.75, .6, -.3), .4), ((.4, 3.16, -1.47), (.3, .3, -.95), .45)]):
            o, d = V(s * o[0], o[1], o[2]), V(s * d[0], d[1], d[2]); b.tubo('hielo', 'cabeza', [o, o + d * l * .5 + V(0, .03, 0), o + d * l + V(0, .12, 0)], .055, .008, 6, 9)
        for i in range(9):  # carámbanos del lomo, los hombros y el pecho
            z = -.75 + i * .27; l = .75 - abs(i - 3) * .09
            o = V(s * (.17 + .06 * (i % 2)), 2.72 - max(0, i - 2) * .09 - (.12 if i == 0 else 0), z); b.tubo('hielo', 'pecho' if i < 4 else 'raiz', [o - V(0, .15, 0), o + V(s * l * .22, l * .5, l * .2), o + V(s * l * .4, l * .85, l * .6)], .12, .008, 6, 7)
        for i in range(4):
            o = V(s * (.72 + .02 * i), 2.12 - i * .16, -.75 + i * .2); b.tubo('hielo', 'hombro' + n, [o - V(s * .12, 0, 0), o + V(s * .24, .12, .08), o + V(s * .42, .3, .24)], .1, .008, 6, 7)
        for i in range(5): 
            o = V(s * (.08 + i * .1), 1.42 - .02 * i, -.95 + i * .12); b.tubo('hielo', 'pecho', [o + V(0, .1, 0), o + V(0, -.2, 0), o + V(0, -.42 + .05 * i, 0)], .06, .006, 6, 6)
    lados(lado)
    b.cap(H, 'mandibula', (-.1, 2.28, -2.25), (.1, 2.28, -2.25), .06, .06, .04)
    dientes(b, 'cabeza', (0, 2.5, -1.98), .15, .46, 15, .15, True, .028); dientes(b, 'mandibula', (0, 2.33, -1.92), .13, .38, 13, .13, False, .025, sem=4)
    b.relieve[P] = lambda p, f: f + ruido(p, 2.6, 1) * .045 + ruido(p, 7, 4) * .02
    b.relieve[H] = lambda p, f: f + ruido(p, 6, 2) * .012 + np.abs(ruido(p, 13, 3)) * .01
    def tin(p, n, c):
        t = np.clip((p[:, 1] - .3) / 1.6, 0, 1)[:, None]; c[:, :3] = V(.42, .52, .68) * (1 - t) + V(.95, 1.0, 1.08) * t; c[:, 3] = np.clip(n[:, 1] * 1.2 + ruido(p, 2, 6) * .5 - .3, 0, 1); return c
    b.tinte[P] = tin
    return b


# ------------------------------------------------------------------ Espejismo: una mantis de vidrio
def espejismo():
    b = Bicho('espejismo', .05)
    b.hueso('raiz', None, 0, 1.5, .5); b.hueso('pecho', 'raiz', 0, 1.9, .1); b.hueso('cabeza', 'pecho', 0, 3.0, -.35); b.hueso('mandibula', 'cabeza', 0, 2.9, -.5)
    P = 'piel'
    b.elip(P, 'raiz', (0, 1.45, 1.05), (.36, .32, .85), .1, (.25, 0, 0)); b.cap(P, 'pecho', (0, 1.6, .35), (0, 2.75, -.25), .3, .2, .1); b.elip(P, 'pecho', (0, 2.5, -.15), (.42, .36, .28), .1)
    b.elip(P, 'cabeza', (0, 3.12, -.45), (.32, .22, .24), .06); b.cap(P, 'cabeza', (0, 3.05, -.5), (0, 2.78, -.72), .16, .05, .06)
    for i in range(6): b.tubo('cuerno', 'pecho' if i < 3 else 'raiz', [(0, 2.75 - i * .27, -.05 + i * .2), (0, 3.05 - i * .27, .3 + i * .22), (0, 3.2 - i * .28, .75 + i * .22)], .1, .008, 4, 5)

    def lado(s, n):
        b.hueso('hombro' + n, 'pecho', s * .4, 2.55, -.2); b.hueso('codo' + n, 'hombro' + n, s * .95, 2.0, -.75); b.hueso('mano' + n, 'codo' + n, s * .85, 2.95, -1.25)
        b.cap(P, 'hombro' + n, (s * .25, 2.55, -.15), (s * .95, 2.0, -.75), .17, .13, .08); b.cap(P, 'codo' + n, (s * .95, 2.0, -.75), (s * .85, 2.95, -1.25), .13, .17, .04)
        b.tubo('cuerno', 'mano' + n, [(s * .85, 2.9, -1.2), (s * .82, 2.95, -1.75), (s * .72, 2.3, -2.2), (s * .6, 1.4, -2.3)], .15, .01, 4, 12)
        for i in range(5): b.tubo('cuerno', 'codo' + n, [(s * .93, 2.15 + i * .16, -.78 - i * .09), (s * .9, 2.1 + i * .16, -1.12 - i * .09)], .06, .005, 4, 3)
        b.elip(P, 'cabeza', (s * .28, 3.18, -.5), (.14, .17, .14), .03); b.ojo('cabeza', (s * .3, 3.2, -.55), .12, (s * .5, 0, -1), (.75, 1, 1))
        b.tubo('cuerno', 'cabeza', [(s * .12, 3.28, -.45), (s * .4, 3.8, -.4), (s * .75, 4.1, .1)], .06, .006, 4, 7); b.tubo('cuerno', 'mandibula', [(s * .14, 2.85, -.6), (s * .2, 2.68, -.85), (s * .03, 2.58, -.95)], .05, .006, 4, 6)
        for i, (z, d) in enumerate([(.4, -.5), (1.0, .55)]):
            h, r = 'pata%d%s' % (i, n), 'canilla%d%s' % (i, n); c, k, f = V(s * .25, 1.5, z), V(s * 1.05, 2.05, z + d * .7), V(s * 1.55, .0, z + d * 1.5)
            b.hueso(h, 'raiz', *c); b.hueso(r, h, *k); b.cap(P, h, c - V(s * .15, 0, 0), k, .15, .12, .08); b.elip(P, r, k, (.15, .15, .15), .04); b.tubo('cuerno', r, [k, (k + f) / 2 + V(s * .1, .1, 0), f], .1, .01, 4, 8)
        for i in range(3): b.tubo('cuerno', 'raiz', [(s * .2, 1.6, .7), (s * (.7 + .2 * i), 2.3 - .3 * i, 1.4 + .1 * i), (s * (.6 + .35 * i), 2.6 - .5 * i, 2.4 + .1 * i)], .09, .008, 4, 6)
    lados(lado)
    q = np.random.default_rng(2); ns = q.normal(size=(60, 3)); ns /= np.linalg.norm(ns, axis=1)[:, None]; sem = q.uniform((-1.5, 1, -1.5), (1.5, 3.5, 2), (120, 3)); arbol = cKDTree(sem)
    b.relieve[P] = lambda p, f: f + (arbol.query(p.reshape(-1, 3))[0].reshape(p.shape[:-1]) - .16) * .09
    return b


# ------------------------------------------------------------------ El Coro
def coro():
    b = Bicho('coro', .04)
    b.hueso('raiz', None, 0, 2.2, 0); P = 'piel'
    b.elip(P, 'raiz', (0, 2.45, 0), (.85, 1.05, .85), .1); b.elip(P, 'raiz', (0, 1.5, 0), (.5, .7, .5), .2); b.elip(P, 'raiz', (0, 3.4, .05), (.4, .5, .4), .2)
    q = np.random.default_rng(9); H = 'craneo'
    for i in range(6):
        a = i * np.pi / 3; y = 2.15 + (i % 2) * .85; h = 'cara%d' % i; R = giro(0, -a, 0)   # la primera mira hacia -z
        o = R @ V(0, 0, -.98) + V(0, y, 0); b.hueso(h, 'raiz', *(o * V(.7, 1, .7)))
        M = lambda x, y2, z: o + R @ V(x, y2, z)
        b.cap(P, 'raiz', V(0, y - .2, 0), o * V(.85, 1, .85), .5, .38, .2)
        rot = (0, -a, 0); e = 1.0
        b.elip(H, h, M(0, .06, 0), (.36, .46, .3), .05, rot); b.elip(H, h, M(0, -.3, -.02), (.22, .26, .24), .1, rot)
        b.cap(H, h, M(-.22, .2, -.24), M(.22, .2, -.24), .06, .06, .06); b.cap(H, h, M(0, .16, -.28), M(0, -.03, -.36), .035, .065, .04)
        for s in (-1, 1):
            b.elip(H, h, M(s * .15, .08, -.3), (.095, .075, .16), .03, rot, '-'); b.elip(H, h, M(s * .2, -.08, -.2), (.09, .07, .08), .06, rot)
            b.ojo(h, M(s * .15, .08, -.2), .035, R @ V(0, 0, -1), (.85, .6, 1))
            b.tubo('cuerno', h, [M(s * .25, .35, -.1), M(s * .45, .65, -.05), M(s * .4, .95, .1)], .06, .006, 7, 9)
        b.elip(H, h, M(0, -.3, -.28), (.1, .15, .2), .04, rot, '-')
        for j in range(5): b.tubo('hueso', h, [M(-.08 + j * .04, -.17, -.24), M(-.08 + j * .04, -.26, -.25)], .016, .003, 5, 3)
    for i in range(10):  # tentáculos
        a = i * np.pi / 5 + .3; r = 1.0; hs = []
        d = V(np.sin(a), 0, -np.cos(a)); g = V(-d[2], 0, d[0]) * q.choice([-1, 1]); l = q.uniform(.85, 1.25)
        pts = [d * .3 + V(0, 1.6, 0), d * .75 * l + V(0, 1.0, 0), d * 1.35 * l + g * .2 + V(0, .45, 0), d * 1.9 * l + g * .55 + V(0, .3, 0), d * 2.1 * l + g * 1.0 + V(0, .65, 0)]
        for j, p in enumerate(pts[:4]): n = 'tent%d_%d' % (i, j); b.hueso(n, hs[-1] if hs else 'raiz', *p); hs.append(n)
        b.tubo('tentaculo', hs, pts, .24, .015, 10, 30, .05, 1.0)
    for i in range(14):  # corona de esquirlas
        a = i * 2 * np.pi / 14; d = V(np.sin(a), 0, -np.cos(a)); l = q.uniform(.5, 1.1); b.tubo('cuerno', 'raiz', [d * .3 + V(0, 3.45, 0), d * .55 + V(0, 3.75 + l * .3, 0), d * .6 + V(0, 3.75 + l, 0)], .08, .006, 6, 8)
    def rel(p, f): return f + np.sin(np.arctan2(p[..., 0], p[..., 2]) * 14 + p[..., 1] * 3 + ruido(p, 1.5, 2) * 4) * .035 + ruido(p, 5, 1) * .03
    b.relieve[P] = rel; b.relieve[H] = lambda p, f: f + ruido(p, 7, 3) * .01 + np.maximum(.03 - np.abs(ruido(p, 2.5, 5)) , 0) * .5
    def tin(p, n, c): c[:, 3] = np.clip(np.sin(np.arctan2(p[:, 0], p[:, 2]) * 14 + p[:, 1] * 3 + ruido(p, 1.5, 2) * 4) * 1.5 - .7, 0, 1); return c
    b.tinte[P] = tin
    return b


if __name__ == '__main__':
    from concurrent.futures import ProcessPoolExecutor
    todos = [ahogado, gorm, guardian, hiemal, espejismo, coro]
    for f in todos:
        if len(sys.argv) < 3 or f.__name__ in sys.argv[2:]:
            f().guardar(sys.argv[1])
