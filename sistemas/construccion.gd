extends RefCounted
# Las reglas de la construcción, sin nada de gráficos (así se pueden probar solas).
#
# El mundo tiene una cuadrícula de casillas de 3 x 3 m. Cada pieza ocupa un sitio de esa cuadrícula:
#   - losa (cimiento, suelo, techo): una casilla entera, a una altura "y" (su cara de arriba);
#   - pared (pared, con puerta, con ventana): el borde entre dos casillas;
#   - columna: una esquina;
#   - viga: el borde entre dos casillas, pero arriba, bajo el piso siguiente;
#   - hueco (escalera, tejado inclinado): lo de encima de una losa, una casilla entera;
#   - mueble: uno de los nueve cuadros de 1 x 1 m que hay sobre una losa.
# Los objetos (cofre, cama...) no son piezas: se eligen en el mismo menú, pero los guarda el mundo como siempre.
# La clave de cada pieza es Vector4i(x, nivel, z, clase): clase 0 losa, 1 pared a lo largo de X,
# 2 pared a lo largo de Z, 3 columna, 4 hueco, 5 y 6 viga a lo largo de X y de Z, de 10 a 18 mueble. Un nivel son 3 m de altura.
#
# ESTABILIDAD: el cimiento, apoyado en el suelo, vale 1. Cada pieza vale lo de la mejor pieza que la sujeta
# menos una pérdida que depende del material: poca si se apoya hacia abajo (pared sobre suelo), mucha si
# sale de lado (un suelo que vuela fuera del cimiento). Por debajo de 0,3 la pieza se cae.

const S := 3.0
const H := 3.0
const ESPESOR := 0.3
const MIN_SOPORTE := 0.3
const TOL := 0.02
const SUBE := 1.5  # lo que sube un tejado inclinado de un lado a otro
const REACH := 2.2 * S  # solo se miran piezas a menos de esto del punto apuntado

const Texto := preload("res://nucleo/texto.gd")

static var _datos := {}

var version := 0   # sube cada vez que se recalcula quién aguanta a quién
var piezas := {}:   # Vector4i -> {"tipo", "material", "hp", "y", "est"} y, si está dada la vuelta, "giro": 2
	set(v):
		piezas = v
		_sujetan = {}
		_celdas_de = -1
		_mojadas_de = []

# Lo que sigue sale de "piezas" y evita recorrer la obra entera a cada momento (en una base grande daba tirones).
# shortcut: quien cambie "piezas" desde fuera tiene que llamar a relajar(); si no, solo se nota cuando cambia cuántas hay.
var _sujetan := {}     # pieza -> [[la que la sujeta, lo que se pierde, su ficha]]; las del suelo, []
var _encima := {}      # pieza -> [las que se apoyan en ella]
var _celdas := {}      # casilla (Vector2i) -> [piezas]
var _celdas_de := -1   # para cuántas piezas es lo anterior
var _mojadas := []     # la madera sin nada encima
var _mojadas_de := []  # para qué obra es la lista


static func datos() -> Dictionary:
	if _datos.is_empty():
		var f := FileAccess.open("res://datos/piezas.json", FileAccess.READ)
		_datos = JSON.parse_string(f.get_as_text())
	return _datos


# Las que se apoyan en el terreno: no se caen ni las gasta la lluvia.
static func va_al_suelo(tipo: String) -> bool:
	return tipo == "cimiento" or es_valla(tipo)


static func es_valla(tipo: String) -> bool:
	return tipo == "valla" or tipo == "valla_puerta"


static func _remate(tipo: String) -> bool:  # no aguanta nada encima
	return datos()["piezas"][tipo].has("remate")


static func clase_de(tipo: String) -> String:
	return datos()["piezas"][tipo]["clase"]


static func coste(tipo: String) -> int:
	return datos()["piezas"][tipo]["coste"]


# Todo lo que cuesta: el material y, en algunas, algo más (vidrio, carbón...).
static func precio(tipo: String, mat: String) -> Dictionary:
	var p := {material(mat)["item"]: coste(tipo)}
	p.merge(datos()["piezas"][tipo].get("extra", {}))
	return p


# Lo que cuesta cambiar una pieza por otra: positivo se paga, negativo se recupera.
static func diferencia(nuevo: String, viejo: String, mat: String) -> Dictionary:
	var d := precio(nuevo, mat)
	var vuelve := precio(viejo, mat)
	for id in vuelve:
		d[id] = int(d.get(id, 0)) - int(vuelve[id])
	return d


# Los materiales de los que se puede hacer una pieza.
static func materiales_de(tipo: String) -> Array:
	return datos()["piezas"][tipo].get("materiales", datos()["materiales"].keys())


# Las piezas que se descubren al llevar algo encima. Se apuntan junto a las recetas, como "pieza:viga".
static func conocida(tipo: String, conocidas: Dictionary) -> bool:
	return not datos()["piezas"][tipo].has("desbloqueo") or conocidas.has("pieza:" + tipo)


static func nuevas(conocidas: Dictionary, inv) -> Array:
	return datos()["piezas"].keys().filter(func(t): return not conocida(t, conocidas) and datos()["piezas"][t]["desbloqueo"].any(func(i): return inv.contar(i) > 0))


# Dos piezas que ocupan el mismo sitio y aguantan lo mismo: una se puede cambiar por la otra.
static func intercambiables(a: String, b: String) -> bool:
	var g: String = datos()["piezas"][a].get("cambia", "")
	return g != "" and g == datos()["piezas"][b].get("cambia", "")


static func nombre(tipo: String) -> String:
	return Texto.de("pieza." + tipo)


# "Pared de madera", "Wood Wall".
static func nombre_con_material(tipo: String, mat: String) -> String:
	return Texto.de("obra.pieza_de", {"pieza": nombre(tipo), "material": nombre_material(mat)})


static func nombre_material(mat: String) -> String:
	return Texto.de("material." + mat)


static func material(m: String) -> Dictionary:
	return datos()["materiales"][m]


static func hp_max(m: String) -> float:
	return float(material(m)["hp"])


# --- Claves y vecindad ---

static func k_losa(x: int, lv: int, z: int) -> Vector4i:
	return Vector4i(x, lv, z, 0)


static func k_pared(x: int, lv: int, z: int, dir: int) -> Vector4i:
	return Vector4i(x, lv, z, 1 + dir)


static func k_col(x: int, lv: int, z: int) -> Vector4i:
	return Vector4i(x, lv, z, 3)


static func celdas_de_pared(k: Vector4i) -> Array:
	return [Vector2i(k.x, k.z - 1), Vector2i(k.x, k.z)] if k.w == 1 else [Vector2i(k.x - 1, k.z), Vector2i(k.x, k.z)]


static func aristas_de_celda(x: int, lv: int, z: int) -> Array:
	return [k_pared(x, lv, z, 0), k_pared(x, lv, z + 1, 0), k_pared(x, lv, z, 1), k_pared(x + 1, lv, z, 1)]


static func esquinas_de_celda(x: int, lv: int, z: int) -> Array:
	return [k_col(x, lv, z), k_col(x + 1, lv, z), k_col(x, lv, z + 1), k_col(x + 1, lv, z + 1)]


static func celdas_de_esquina(k: Vector4i) -> Array:
	return [Vector2i(k.x - 1, k.z - 1), Vector2i(k.x, k.z - 1), Vector2i(k.x - 1, k.z), Vector2i(k.x, k.z)]


# Las dos esquinas donde acaba una pared o una viga.
static func extremos(k: Vector4i) -> Array:
	return [Vector2i(k.x, k.z), Vector2i(k.x + 1, k.z) if k.w == 1 or k.w == 5 else Vector2i(k.x, k.z + 1)]


# Las cuatro vigas (5) o paredes (1) que salen de una esquina.
static func desde_esquina(e: Vector2i, lv: int, clase: int) -> Array:
	return [Vector4i(e.x, lv, e.y, clase), Vector4i(e.x - 1, lv, e.y, clase), Vector4i(e.x, lv, e.y, clase + 1), Vector4i(e.x, lv, e.y - 1, clase + 1)]


# Hacia dónde sube una escalera o un tejado con ese giro.
static func cuesta(giro: int) -> Vector2i:
	return [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0)][giro]


static func vecinas(x: int, z: int) -> Array:
	return [Vector2i(x + 1, z), Vector2i(x - 1, z), Vector2i(x, z + 1), Vector2i(x, z - 1)]


# Punto del mundo al que se refiere la pieza: el centro de la losa, el centro del borde o la esquina, a la altura y.
static func posicion(k: Vector4i, y: float) -> Vector3:
	match k.w:
		0:
			return Vector3(k.x * S + S / 2.0, y, k.z * S + S / 2.0)
		4:
			return Vector3(k.x * S + S / 2.0, y, k.z * S + S / 2.0)
		1, 5:
			return Vector3(k.x * S + S / 2.0, y, k.z * S)
		2, 6:
			return Vector3(k.x * S, y, k.z * S + S / 2.0)
	if k.w >= 10:
		return Vector3(k.x * S + 0.5 + (k.w - 10) % 3, y, k.z * S + 0.5 + floori((k.w - 10) / 3.0))
	return Vector3(k.x * S, y, k.z * S)


# --- Estabilidad ---

# Qué piezas sujetan a esta, y de qué manera: "v" desde abajo, "h" de lado.
func _apoyos(k: Vector4i, y: float, tipo: String) -> Array:
	var res := []
	match k.w:
		0:
			if tipo == "cimiento":
				return res
			_sujetan_encima(k, y, res)
			for c in vecinas(k.x, k.z):
				var n := k_losa(c.x, k.y, c.y)
				if piezas.has(n) and absf(piezas[n]["y"] - y) < TOL:
					res.append([n, "h"])
		1, 2:
			for c in celdas_de_pared(k):
				var s := k_losa(c.x, k.y, c.y)
				if piezas.has(s) and absf(piezas[s]["y"] - y) < TOL:
					res.append([s, "v"])
			var debajo := Vector4i(k.x, k.y - 1, k.z, k.w)
			if piezas.has(debajo) and not es_valla(piezas[debajo]["tipo"]) and not _remate(piezas[debajo]["tipo"]) and absf(piezas[debajo]["y"] + H - y) < TOL:
				res.append([debajo, "v"])
			debajo.w += 4
			if piezas.has(debajo) and absf(piezas[debajo]["y"] + H - y) < TOL:
				res.append([debajo, "v"])
		3:
			for c in celdas_de_esquina(k):
				var s := k_losa(c.x, k.y, c.y)
				if piezas.has(s) and absf(piezas[s]["y"] - y) < TOL:
					res.append([s, "v"])
			var otra := k_col(k.x, k.y - 1, k.z)
			if piezas.has(otra) and absf(piezas[otra]["y"] + H - y) < TOL:
				res.append([otra, "v"])
		5, 6:
			for e in extremos(k):
				var col := k_col(e.x, k.y, e.y)
				if piezas.has(col) and absf(piezas[col]["y"] - y) < TOL:
					res.append([col, "v"])
				for v in desde_esquina(e, k.y, 5):
					if v != k and piezas.has(v) and absf(piezas[v]["y"] - y) < TOL:
						res.append([v, "h"])
				for p in desde_esquina(e, k.y, 1):
					if piezas.has(p) and not va_al_suelo(piezas[p]["tipo"]) and not _remate(piezas[p]["tipo"]) and absf(piezas[p]["y"] - y) < TOL:
						res.append([p, "v"])
		_:
			var losa := k_losa(k.x, k.y, k.z)
			if piezas.has(losa) and absf(piezas[losa]["y"] - y) < TOL:
				res.append([losa, "v"])
			if tipo == "tejado":
				_sujetan_encima(k, y, res)
				for c in vecinas(k.x, k.z):
					var t := Vector4i(c.x, k.y, c.y, 4)
					if piezas.has(t) and piezas[t]["tipo"] == "tejado":
						var salto := absf(piezas[t]["y"] - y)
						if salto < TOL or absf(salto - SUBE) < TOL:
							res.append([t, "h"])
	return res


# Las paredes, columnas y vigas del piso de abajo en las que se apoya lo que cubre una casilla.
func _sujetan_encima(k: Vector4i, y: float, res: Array) -> void:
	var lv := k.y - 1
	for a in aristas_de_celda(k.x, lv, k.z) + esquinas_de_celda(k.x, lv, k.z):
		if piezas.has(a) and absf(piezas[a]["y"] + H - y) < TOL and not _remate(piezas[a]["tipo"]):
			res.append([a, "v"])
		if a.w != 3:
			a.w += 4
			if piezas.has(a) and absf(piezas[a]["y"] + H - y) < TOL:
				res.append([a, "v"])


# Lo que se pierde al apoyarse: las vigas aguantan más lejos.
static func _perdida(mat: String, tipo: String, modo: String) -> float:
	return float(material(mat)["perdida_" + modo]) * (float(datos()["piezas"][tipo].get("vuelo", 1.0)) if modo == "h" else 1.0)


func _valor(k: Vector4i, y: float, tipo: String, mat: String) -> float:
	var mejor := 0.0
	for a in _apoyos(k, y, tipo):
		mejor = maxf(mejor, piezas[a[0]]["est"] - _perdida(mat, tipo, a[1]))
	return mejor


func relajar() -> void:
	version += 1
	_celdas_de = -1
	_sujetan = {}
	_encima = {}
	# Quién sujeta a quién se mira una sola vez: en una base grande, repetirlo en cada vuelta daba tirones.
	var pendientes := []  # [pieza, [[la que la sujeta, lo que se pierde]]]
	for k in piezas:
		var p: Dictionary = piezas[k]
		p["est"] = 1.0 if va_al_suelo(p["tipo"]) else 0.0
		_enlazar(k)
		if not va_al_suelo(p["tipo"]):
			pendientes.append([p, _sujetan[k]])
	for vuelta in 100:
		var cambio := false
		for par in pendientes:
			var v := 0.0
			for s in par[1]:
				v = maxf(v, s[2]["est"] - s[1])
			if v > par[0]["est"] + 0.000001:
				par[0]["est"] = v
				cambio = true
		if not cambio:
			break


# Apunta quién sujeta a esta pieza.
func _enlazar(k: Vector4i) -> void:
	var p: Dictionary = piezas[k]
	var sujetan := []
	if not va_al_suelo(p["tipo"]):
		for a in _apoyos(k, p["y"], p["tipo"]):
			sujetan.append([a[0], _perdida(p["material"], p["tipo"], a[1]), piezas[a[0]]])
			if not _encima.has(a[0]):
				_encima[a[0]] = []
			_encima[a[0]].append(k)
	_sujetan[k] = sujetan


# Lo que valdrían, sin la pieza "k", las que dependen de ella: pieza -> estabilidad. No toca nada.
func _sin(k: Vector4i) -> Dictionary:
	if _sujetan.size() != piezas.size():
		relajar()
	var tocadas := {k: 0.0}
	var cola := [k]
	while not cola.is_empty():
		for c in _encima.get(cola.pop_back(), []):
			if tocadas.has(c):
				continue
			var est: float = piezas[c]["est"]
			if not _sujetan[c].any(func(s): return not tocadas.has(s[0]) and s[2]["est"] - s[1] >= est - 0.000001):
				tocadas[c] = 0.0
				cola.append(c)
	tocadas.erase(k)
	# Les queda lo que les dé quien no ha cambiado y, de ahí, lo que se pasen entre ellas.
	for c in tocadas:
		for s in _sujetan[c]:
			if s[0] != k and not tocadas.has(s[0]):
				tocadas[c] = maxf(tocadas[c], s[2]["est"] - s[1])
	cola = tocadas.keys()
	while not cola.is_empty():
		var s: Vector4i = cola.pop_back()
		for c in _encima.get(s, []):
			if tocadas.has(c):
				for a in _sujetan[c]:
					if a[0] == s and tocadas[s] - a[1] > tocadas[c] + 0.000001:
						tocadas[c] = tocadas[s] - a[1]
						cola.append(c)
	return tocadas


# De la obra sin "k", lo que no se sostendría. Lo que se apoya en algo que cae vale aún menos: basta con mirar una vez.
func _caidas_sin(k: Vector4i, quedan: Dictionary) -> Array:
	return piezas.keys().filter(func(o): return o != k and quedan.get(o, piezas[o]["est"]) < MIN_SOPORTE - 0.000001)


# Las piezas de las casillas a menos de "radio" de un punto (y alguna más: quien llama mide).
func en_torno(p: Vector3, radio: float) -> Array:
	if _celdas_de != piezas.size():
		_celdas = {}
		for k in piezas:
			_en_celda(k)
		_celdas_de = piezas.size()
	var res := []
	for z in range(floori((p.z - radio) / S) - 1, floori((p.z + radio) / S) + 2):
		for x in range(floori((p.x - radio) / S) - 1, floori((p.x + radio) / S) + 2):
			res.append_array(_celdas.get(Vector2i(x, z), []))
	return res


func _en_celda(k: Vector4i) -> void:
	var c := Vector2i(k.x, k.z)
	if not _celdas.has(c):
		_celdas[c] = []
	_celdas[c].append(k)


# Quita lo que ya no se sostiene (y lo que depende de ello, en cadena). Devuelve lo que se ha caído.
func colapsar() -> Array:
	var caidas := []
	while true:
		relajar()
		var malas := []
		for k in piezas:
			if not va_al_suelo(piezas[k]["tipo"]) and piezas[k]["est"] < MIN_SOPORTE - 0.000001:
				malas.append(k)
		if malas.is_empty():
			break
		for k in malas:
			var p: Dictionary = piezas[k].duplicate()
			p["key"] = k
			caidas.append(p)
			piezas.erase(k)
	return caidas


# --- Dónde se puede poner una pieza ---

func _validar_cimiento(x: int, z: int, y: float, terreno) -> String:
	var alturas := []
	for dx in 2:
		for dz in 2:
			alturas.append(terreno.altura((x + dx) * S, (z + dz) * S))
	alturas.append(terreno.altura(x * S + S / 2.0, z * S + S / 2.0))
	var maxc: float = alturas.max()
	var minc: float = alturas.min()
	if minc < 0.2:
		return Texto.de("obra.en_agua")
	if maxc > y + ESPESOR:
		return Texto.de("obra.sobresale")
	if y - minc > 3.5:
		return Texto.de("obra.desigual")
	return ""


func _y_libre(x: int, z: int, terreno) -> float:
	var maxc := -999.0
	for dx in 2:
		for dz in 2:
			maxc = maxf(maxc, terreno.altura((x + dx) * S, (z + dz) * S))
	maxc = maxf(maxc, terreno.altura(x * S + S / 2.0, z * S + S / 2.0))
	return ceil((maxc + 0.02) * 4.0) / 4.0


# Los sitios donde cabría una pieza de ese tipo cerca de un punto, del más cercano al más lejano.
# Cada uno trae {"key", "tipo", "y", "centro", "motivo"}; "motivo" vacío es que el sitio es válido.
# "sentido" deja solo las paredes a lo largo de X (0) o de Z (1); -1, todas.
func candidatos(tipo: String, punto: Vector3, terreno, sentido := -1) -> Array:
	var anclas := {}
	var conflicto := {}
	var cl := clase_de(tipo)
	var cx := floori(punto.x / S)
	var cz := floori(punto.z / S)
	var a_otra_altura := []  # un tejado puede ir a dos alturas en la misma casilla: decide a dónde miras

	var anadir := func(k: Vector4i, y: float):
		if piezas.has(k):
			return
		var c := posicion(k, y)
		if Vector2(c.x - punto.x, c.z - punto.z).length() > REACH:
			return
		if anclas.has(k) and absf(anclas[k] - y) > TOL:
			if tipo == "tejado":
				if not [k, y] in a_otra_altura:
					a_otra_altura.append([k, y])
				return
			conflicto[k] = true
		anclas[k] = y

	if tipo == "cimiento":
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var x := cx + dx
				var z := cz + dz
				var k := k_losa(x, 0, z)
				if piezas.has(k):
					continue
				var y := NAN
				for c in vecinas(x, z):
					var n := k_losa(c.x, 0, c.y)
					if piezas.has(n) and piezas[n]["tipo"] == "cimiento":
						if is_nan(y):
							y = piezas[n]["y"]
						elif absf(y - piezas[n]["y"]) > TOL:
							conflicto[k] = true
				if is_nan(y):
					y = _y_libre(x, z, terreno)
				anclas[k] = y
	elif es_valla(tipo):
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for a in aristas_de_celda(cx + dx, 0, cz + dz):
					var m := posicion(a, 0.0)
					var y: float = terreno.altura(m.x, m.z)
					for c in celdas_de_pared(a):  # sobre un cimiento, a su altura
						var losa := k_losa(c.x, 0, c.y)
						if piezas.has(losa):
							y = piezas[losa]["y"]
					anadir.call(a, y)
	else:
		for k in en_torno(punto, REACH + S):
			var p: Dictionary = piezas[k]
			if es_valla(p["tipo"]):
				continue
			var c := posicion(k, p["y"])
			if Vector2(c.x - punto.x, c.z - punto.z).length() > REACH + S:
				continue
			match cl:
				"losa":
					if k.w == 0 and tipo == "suelo":
						for n in vecinas(k.x, k.z):
							anadir.call(k_losa(n.x, k.y, n.y), p["y"])
					else:
						for n in _casillas_encima(k, p["tipo"]):
							anadir.call(k_losa(n.x, k.y + 1, n.y), p["y"] + H)
				"hueco":
					if tipo == "escalera":
						if k.w == 0 and p["tipo"] != "techo":
							anadir.call(Vector4i(k.x, k.y, k.z, 4), p["y"])
					elif k.w == 0 and p["tipo"] != "cimiento":
						anadir.call(Vector4i(k.x, k.y, k.z, 4), p["y"])
					elif k.w == 4 and p["tipo"] == "tejado":
						var sube := cuesta(p.get("giro", 0))
						for n in vecinas(k.x, k.z):
							var lado: int = (n.x - k.x) * sube.x + (n.y - k.z) * sube.y
							anadir.call(Vector4i(n.x, k.y, n.y, 4), p["y"] + SUBE * lado)
					else:
						for n in _casillas_encima(k, p["tipo"]):
							anadir.call(Vector4i(n.x, k.y + 1, n.y, 4), p["y"] + H)
				"viga":
					if k.w == 3:
						for v in desde_esquina(Vector2i(k.x, k.z), k.y, 5):
							anadir.call(v, p["y"])
					elif k.w in [1, 2, 5, 6] and not _remate(p["tipo"]):
						for e in extremos(k):
							for v in desde_esquina(e, k.y, 5):
								anadir.call(v, p["y"])
				"mueble":
					if k.w == 0 and absi(k.x - cx) <= 1 and absi(k.z - cz) <= 1 and p["tipo"] != "techo":
						if piezas.get(Vector4i(k.x, k.y, k.z, 4), {}).get("tipo") != "escalera":
							for i in 9:
								anadir.call(Vector4i(k.x, k.y, k.z, 10 + i), p["y"])
				"pared":
					if k.w == 0:
						for a in aristas_de_celda(k.x, k.y, k.z):
							anadir.call(a, p["y"])
					elif k.w in [1, 2] and not _remate(p["tipo"]):
						anadir.call(Vector4i(k.x, k.y + 1, k.z, k.w), p["y"] + H)
					elif k.w in [5, 6]:
						anadir.call(Vector4i(k.x, k.y + 1, k.z, k.w - 4), p["y"] + H)
				"columna":
					if k.w == 0:
						for e in esquinas_de_celda(k.x, k.y, k.z):
							anadir.call(e, p["y"])
					elif k.w == 3:
						anadir.call(k_col(k.x, k.y + 1, k.z), p["y"] + H)

	var lista := []
	for par in anclas.keys().map(func(k): return [k, anclas[k]]) + a_otra_altura:
		var k: Vector4i = par[0]
		var y: float = par[1]
		if sentido >= 0 and cl in ["pared", "viga"] and k.w % 4 != 1 + sentido:
			continue
		var motivo := ""
		if conflicto.has(k):
			motivo = Texto.de("obra.no_encaja")
		elif tipo == "cimiento":
			motivo = _validar_cimiento(k.x, k.z, y, terreno)
		elif es_valla(tipo) and y < 0.2:
			motivo = Texto.de("obra.en_agua")
		lista.append({"key": k, "tipo": tipo, "y": y, "centro": posicion(k, y), "motivo": motivo})
	lista.sort_custom(func(a, b): return _lejania(a, punto) < _lejania(b, punto))
	return lista


# Las casillas que podría cubrir algo apoyado encima de esta pared, viga o columna.
static func _casillas_encima(k: Vector4i, tipo: String) -> Array:
	if k.w == 3:
		return celdas_de_esquina(k)
	if k.w == 0 or k.w == 4 or k.w >= 10 or _remate(tipo):
		return []
	return celdas_de_pared(Vector4i(k.x, k.y, k.z, 2 - k.w % 2))


func _lejania(c: Dictionary, punto: Vector3) -> float:
	var centro: Vector3 = c["centro"]
	var alto := H / 2.0 if c["key"].w in [1, 2, 3] else (H if c["key"].w in [5, 6] else 0.0)
	return Vector2(centro.x - punto.x, centro.z - punto.z).length() + absf(centro.y + alto - punto.y) * 0.6


# La estabilidad que tendría el candidato si se pusiera (sin ponerlo).
func estabilidad_de(c: Dictionary, mat: String) -> float:
	if va_al_suelo(c["tipo"]):
		return 1.0
	return _valor(c["key"], c["y"], c["tipo"], mat)


# Por qué no se puede poner ("" si se puede).
func motivo_de(c: Dictionary, mat: String) -> String:
	if c["motivo"] != "":
		return c["motivo"]
	if estabilidad_de(c, mat) < MIN_SOPORTE - 0.000001:
		return Texto.de("obra.no_se_sostiene")
	return ""


func colocar(c: Dictionary, mat: String, giro := 0) -> bool:
	if motivo_de(c, mat) != "" or piezas.has(c["key"]):
		return false
	var k: Vector4i = c["key"]
	if _sujetan.size() != piezas.size():
		relajar()
	var cerca := en_torno(posicion(k, c["y"]), S)
	piezas[k] = {"tipo": c["tipo"], "material": mat, "hp": hp_max(mat), "y": c["y"], "est": 0.0}
	if giro != 0:
		piezas[k]["giro"] = giro
	# Solo cambia lo que toca a la nueva: se enlaza con sus vecinas y se pasa hacia arriba lo que mejoren.
	version += 1
	_en_celda(k)
	_celdas_de = piezas.size()
	_enlazar(k)
	piezas[k]["est"] = 1.0 if va_al_suelo(c["tipo"]) else 0.0
	for s in _sujetan[k]:
		piezas[k]["est"] = maxf(piezas[k]["est"], s[2]["est"] - s[1])
	for n in cerca:
		if n.w >= 10 and k != k_losa(n.x, n.y, n.z) or va_al_suelo(piezas[n]["tipo"]):
			continue
		for a in _apoyos(n, piezas[n]["y"], piezas[n]["tipo"]):
			if a[0] == k:
				_sujetan[n].append([k, _perdida(piezas[n]["material"], piezas[n]["tipo"], a[1]), piezas[k]])
				if not _encima.has(k):
					_encima[k] = []
				_encima[k].append(n)
	var cola := [k]
	while not cola.is_empty():
		var s: Vector4i = cola.pop_back()
		for n in _encima.get(s, []):
			for a in _sujetan[n]:
				if a[0] == s and a[2]["est"] - a[1] > piezas[n]["est"] + 0.000001:
					piezas[n]["est"] = a[2]["est"] - a[1]
					cola.append(n)
	return true


# Quita una pieza (y lo que se caiga por quedarse sin apoyo). Devuelve todo lo que desaparece, la pieza primero.
func quitar(k: Vector4i) -> Array:
	if not piezas.has(k):
		return []
	var quedan := _sin(k)
	var fuera := [k] + _caidas_sin(k, quedan)
	for o in quedan:
		piezas[o]["est"] = quedan[o]
	var res := []
	for o in fuera:
		var p: Dictionary = piezas[o].duplicate()
		p["key"] = o
		res.append(p)
		piezas.erase(o)
	for o in fuera:
		for c in _encima.get(o, []):
			if piezas.has(c):
				_sujetan[c] = _sujetan[c].filter(func(s): return s[0] != o)
		for s in _sujetan[o]:
			if _encima.has(s[0]):
				_encima[s[0]].erase(o)
		_encima.erase(o)
		_sujetan.erase(o)
	_celdas_de = -1
	version += 1
	return res


func cambiar(k: Vector4i, tipo: String) -> void:
	piezas[k]["tipo"] = tipo
	relajar()


# La gira en su sitio: media vuelta las paredes, un cuarto lo demás.
func girar(k: Vector4i) -> void:
	piezas[k]["giro"] = (int(piezas[k].get("giro", 0)) + (2 if k.w in [1, 2, 5, 6] else 1)) % 4


# Lo que se vendría abajo si se quitara esa pieza, sin tocar nada.
func caerian(k: Vector4i) -> Array:
	return _caidas_sin(k, _sin(k)) if piezas.has(k) else []


func puede_mejorar(k: Vector4i, nuevo: String) -> bool:
	return piezas.has(k) and nuevo in materiales_de(piezas[k]["tipo"]) and material(nuevo)["rango"] > material(piezas[k]["material"])["rango"]


func mejorar(k: Vector4i, nuevo: String) -> bool:
	if not puede_mejorar(k, nuevo):
		return false
	piezas[k]["material"] = nuevo
	piezas[k]["hp"] = hp_max(nuevo)
	relajar()
	return true


# Cuántas unidades de material cuesta reparar del todo: una por cada cuarto de vida que falte.
func coste_reparar(k: Vector4i) -> int:
	var p: Dictionary = piezas[k]
	var m := hp_max(p["material"])
	return int(ceil((m - p["hp"]) / (m / 4.0) - 0.0001))


func reparar(k: Vector4i) -> void:
	piezas[k]["hp"] = hp_max(piezas[k]["material"])


# --- Clima ---

func esta_cubierta(k: Vector4i) -> bool:
	var celdas := [Vector2i(k.x, k.z)]
	if k.w == 3:
		celdas = celdas_de_esquina(k)
	elif k.w in [1, 2, 5, 6]:
		celdas = celdas_de_pared(Vector4i(k.x, k.y, k.z, 2 - k.w % 2))
	for c in celdas:
		for lv in range(k.y + 1, k.y + 7):  # el tejado puede estar varios pisos más arriba: el hueco de una escalera
			if piezas.has(k_losa(c.x, lv, c.y)) or es_tejado(Vector4i(c.x, lv, c.y, 4)):
				return true
		if k.w != 4 and es_tejado(Vector4i(c.x, k.y, c.y, 4)):
			return true
	return false


# La pared en pico se pone sola con el lado alto donde lo tiene el tejado que hay junto a ella.
func giro_hastial(k: Vector4i) -> int:
	for c in celdas_de_pared(k):
		var t := Vector4i(c.x, k.y, c.y, 4)
		if es_tejado(t):
			var sube := cuesta(piezas[t].get("giro", 0))
			if (sube.x if k.w == 1 else -sube.y) == 1:
				return 2
	return 0


func es_tejado(k: Vector4i) -> bool:
	return k.w == 4 and piezas.has(k) and piezas[k]["tipo"] == "tejado"


# La lluvia (de 0 a 1) estropea la madera que no tiene nada encima. Devuelve lo que se rompe por completo.
func desgastar(segundos: float, lluvia: float) -> Array:
	if lluvia <= 0.0:
		return []
	if _mojadas_de != [version, piezas.size()]:
		_mojadas = piezas.keys().filter(func(k): return not va_al_suelo(piezas[k]["tipo"]) and material(piezas[k]["material"])["decae"] and not esta_cubierta(k))
		_mojadas_de = [version, piezas.size()]
	var rotas := []
	for k in _mojadas:
		var p: Dictionary = piezas[k]
		p["hp"] -= 0.6 * lluvia * segundos
		if p["hp"] <= 0.0:
			rotas.append(k)
	var caidas := []
	for k in rotas:
		caidas += quitar(k)
	return caidas
