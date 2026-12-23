extends RefCounted
# Picar el terreno: cada golpe de pico lleva el suelo que tienes delante hacia la altura que pisas,
# rebajando lo que sobresale y rellenando lo hundido. No toca lo que se apoya en él: árboles, rocas,
# construcciones, la nave ni los lugares de la historia.

const Texto := preload("res://nucleo/texto.gd")
const Trozo := preload("res://mundo/trozo.gd")
const PASO := 0.6        # metros que cambia como mucho cada golpe
const TOPE := 12.0       # lo más que se aparta del terreno natural
const TOPE_DIOS := 40.0
const RADIO := 2.1
const RADIO_DIOS := 5.0
const MENUDO := [Trozo.T_RAMA, Trozo.T_PIEDRA, Trozo.T_FIBRA, Trozo.T_BAYA, Trozo.T_SETA, Trozo.T_SETA_ROJA, Trozo.T_CORTEZA]


# Un golpe en "punto" para dejar el suelo a la altura "nivel". Devuelve lo que se le dice al jugador ("" si ha picado).
static func golpear(mundo, punto: Vector3, nivel: float, dios := false) -> String:
	nivel = maxf(nivel, 0.4)  # por debajo saldría el mar
	var radio := RADIO_DIOS if dios else RADIO
	var tope := TOPE_DIOS if dios else TOPE
	var t = mundo.terreno
	var estorbos := _estorbos(mundo, punto, radio)
	var parte := {}
	var motivo := Texto.de("picar.ya_llano")
	for z in range(ceili(punto.z - radio), floori(punto.z + radio) + 1):
		for x in range(ceili(punto.x - radio), floori(punto.x + radio) + 1):
			var p := Vector2(x, z)
			if p.distance_to(Vector2(punto.x, punto.z)) > radio or x < 12 or z < 12 or x > t.LADO - 12.0 or z > t.LADO - 12.0:
				continue
			var falta: float = nivel - t.altura(x, z)
			if absf(falta) < 0.02:
				continue
			var natural: float = t.natural(x, z)
			if natural < -1.5:
				motivo = Texto.de("picar.hondo")
				continue
			var pega := estorbos.filter(func(e): return e[0].grow(e[1]).has_point(p) if e[0] is Rect2 else e[0].distance_to(p) < e[1])
			if not pega.is_empty():
				motivo = pega[0][2]
				continue
			var antes: float = t.cambio(x, z)
			var nuevo := clampf(antes + (falta if dios else clampf(falta, -PASO, PASO)), -tope, tope)
			if is_equal_approx(nuevo, antes):
				motivo = Texto.de("picar.tope")
				continue
			parte[Vector2i(x, z)] = nuevo
	if parte.is_empty():
		return motivo
	mundo.remover(parte)
	return ""


# Lo que no se puede dejar en el aire ni enterrar: [punto o rectángulo, distancia, por qué].
static func _estorbos(mundo, punto: Vector3, radio: float) -> Array:
	var l := []
	var aqui := Vector2(punto.x, punto.z)
	var cc: Vector2i = mundo.clave(punto)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var t = mundo.trozos.get(cc + Vector2i(dx, dz))
			if t == null:
				continue
			var r: PackedFloat32Array = t.recolectables
			for k in r.size() / Trozo.PASO:
				var b: int = k * Trozo.PASO
				var p := Vector2(r[b + 1], r[b + 3])
				var tipo := int(r[b])
				if tipo in MENUDO or p.distance_to(aqui) > radio + 4.0 or mundo.retirados.has(Vector3i(t.cx, t.cz, k)):
					continue
				var grueso: float = r[b + 4] * (0.95 if tipo == Trozo.T_ROCA else 0.3)
				l.append([p, grueso + 0.9, Texto.de("picar.arbol" if tipo == Trozo.T_ARBOL else "picar.roca")])
	var lugar := Texto.de("picar.lugar")
	for p in mundo.historia.lugares.values():
		if p is Vector3:
			l.append([Vector2(p.x, p.z), 9.0, lugar])
	for n in mundo.historia.find_children("*", "Node3D", false, false):
		l.append([Vector2(n.global_position.x, n.global_position.z), 3.0, lugar])
	l.append([Vector2(mundo.fauna.guarida.x, mundo.fauna.guarida.z), 12.0, lugar])
	l.append([Vector2(mundo.cofre_inicial.position.x, mundo.cofre_inicial.position.z), 9.0, Texto.de("picar.nave")])
	for k in mundo.edificio.logica.piezas:
		if k.y == 0:
			l.append([Rect2(k.x * 3.0, k.z * 3.0, 3.0, 3.0), 1.0, Texto.de("picar.construido")])
	return l.filter(func(e): return e[0] is Rect2 and e[0].grow(e[1] + radio).has_point(aqui) or e[0] is Vector2 and e[0].distance_to(aqui) < e[1] + radio)
