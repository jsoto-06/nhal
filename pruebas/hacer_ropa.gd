extends Node
# Cose la ropa sobre el cuerpo del náufrago y la guarda en arte/modelos/ropa/, con su peso en cada hueso:
#   godot --headless --path . res://pruebas/hacer_ropa.tscn
# Las medidas son metros del cuerpo en reposo: de pie, brazos en cruz, mirando a +z.

const Ropa := preload("res://arte/ropa.gd")

var _v: PackedVector3Array      # el cuerpo
var _n: PackedVector3Array
var _hb: PackedInt32Array
var _hp: PackedFloat32Array
var _ind: PackedInt32Array
var _por := 4                   # huesos por punto
var _unido: PackedInt32Array    # punto -> el mismo punto sin repetir (la malla viene cortada por las costuras)
var _binds := {}                # nombre de hueso -> su número en la malla
var _partes := {}               # material -> lo que se va cosiendo
var _base := []                 # [f, vueltas] de la primera tela de la prenda: las de encima se alisan igual y no se cruzan
var _delante := {}              # el frente de la prenda ya cosida, para apoyar botones y correas


func _ready() -> void:
	_leer_cuerpo()
	DirAccess.make_dir_recursive_absolute("res://arte/modelos/ropa")
	for id in ["abrigo", "capa_pieles", "turbante", "mochila_cuero", "camisa_fibra", "pantalon_fibra", "pantalon_fibra_con_abrigo", "sandalias_fibra",
			"mitones_fibra", "capucha_piel", "chaleco_piel", "pantalon_piel", "pantalon_piel_con_abrigo", "botas_piel", "guantes_piel", "cinturon_bolsas", "cinturon_bolsas_con_abrigo",
			"casco_cuero", "peto_cuero", "pantalon_curtido", "pantalon_curtido_con_abrigo", "botas_curtidas", "guantes_curtidos", "guantes_curtidos_con_abrigo",
			"sombrero_velo", "tunica_desierto", "botas_duna", "gafas_vidrio",
			"gorro_cumbres", "parka_cumbres", "pantalon_cumbres", "pantalon_cumbres_con_abrigo", "botas_cumbres", "guantes_cumbres",
			"yelmo_tejedor", "coraza_tejedora", "perneras_tejedoras", "perneras_tejedoras_con_abrigo", "botas_tejedoras", "guantes_tejedores",
			"guantes_tejedores_con_abrigo", "manto_tejedor", "nucleo_tejedor", "nucleo_tejedor_con_abrigo"]:
		_partes = {}
		_base = []
		call("_" + id)
		_guardar(id)
	get_tree().quit()


func _leer_cuerpo() -> void:
	var escena: Node = load("res://arte/modelos/naufrago/cuerpo.gltf").instantiate()
	var m: MeshInstance3D = escena.find_child("SuperHero_Male", true, false)
	var d := m.mesh.surface_get_arrays(0)
	_v = d[Mesh.ARRAY_VERTEX]
	_n = d[Mesh.ARRAY_NORMAL]
	_hb = d[Mesh.ARRAY_BONES]
	_hp = d[Mesh.ARRAY_WEIGHTS]
	_ind = d[Mesh.ARRAY_INDEX]
	_por = _hb.size() / _v.size()
	var esq: Skeleton3D = escena.find_children("*", "Skeleton3D", true, false)[0]
	for i in m.skin.get_bind_count():
		var nombre := String(m.skin.get_bind_name(i))
		_binds[nombre if nombre != "" else esq.get_bone_name(m.skin.get_bind_bone(i))] = i
	for h in Ropa.HUESOS_CAPA:
		_binds[h] = _binds.size()
	var vistos := {}
	_unido.resize(_v.size())
	for i in _v.size():
		var k := Vector3i((_v[i] * 5000.0).round())
		if not vistos.has(k):
			vistos[k] = i
		_unido[i] = vistos[k]
	escena.free()


# --- Puntos, triángulos y pesos ---

func _parte(que: String) -> Dictionary:
	if not _partes.has(que):
		_partes[que] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(),
			"b": PackedInt32Array(), "p": PackedFloat32Array(), "i": PackedInt32Array()}
	return _partes[que]


func _punto(que: String, v: Vector3, n: Vector3, color: Color, pesos: Array) -> int:
	var d := _parte(que)
	d["v"].append(v)
	d["n"].append(n)
	d["c"].append(Color(color, 0.0))
	d["b"].append_array(pesos[0])
	d["p"].append_array(pesos[1])
	return d["v"].size() - 1


# {hueso: cuánto} en el formato de la malla.
func _pesos(de: Dictionary) -> Array:
	var b := PackedInt32Array()
	var p := PackedFloat32Array()
	b.resize(_por)
	p.resize(_por)
	var total := 0.0
	for h in de:
		total += de[h]
	var i := 0
	for h in de:
		b[i] = _binds[h]
		p[i] = de[h] / total
		i += 1
	return [b, p]


func _del_cuerpo(i: int) -> Array:
	return [_hb.slice(i * _por, (i + 1) * _por), _hp.slice(i * _por, (i + 1) * _por)]


# Los del punto del cuerpo más cercano.
func _cerca(p: Vector3) -> Array:
	var mejor := 0
	var d := INF
	for i in _v.size():
		var x := _v[i].distance_squared_to(p)
		if x < d:
			d = x
			mejor = i
	return _del_cuerpo(mejor)


# --- Formas ---

# Tela pegada al cuerpo: el trozo donde f > 0, alisado "vueltas" veces y separado "grosor". Se recorta limpio por el borde.
func _tela(que: String, f: Callable, grosor: float, vueltas: int, color := Color.WHITE) -> void:
	var alisa := f
	if _base.is_empty():
		_base = [f, vueltas]
	else:
		var debajo: Callable = _base[0]
		alisa = func(p): return maxf(debajo.call(p), f.call(p))
		vueltas = _base[1]
	var vecinos := {}
	var tris: Array = []
	for t in range(0, _ind.size(), 3):
		var a := [_ind[t], _ind[t + 1], _ind[t + 2]]
		if a.any(func(i): return alisa.call(_v[i]) > -0.08):
			tris.append(a)
			for k in 3:
				var x: int = _unido[a[k]]
				if not vecinos.has(x):
					vecinos[x] = {}
				vecinos[x][_unido[a[(k + 1) % 3]]] = true
				vecinos[x][_unido[a[(k + 2) % 3]]] = true
	var pos := {}
	for x in vecinos:
		pos[x] = _v[x]
	for vuelta in vueltas:
		var sig := {}
		for x in pos:
			if alisa.call(_v[x]) < -0.05:
				sig[x] = pos[x]
				continue
			var m := Vector3.ZERO
			for y in vecinos[x]:
				m += pos[y]
			sig[x] = pos[x].lerp(m / vecinos[x].size(), 0.5)
		pos = sig
	var nor := {}
	for x in pos:
		nor[x] = Vector3.ZERO
	for a in tris:
		var c: Vector3 = (pos[_unido[a[2]]] - pos[_unido[a[0]]]).cross(pos[_unido[a[1]]] - pos[_unido[a[0]]])
		for k in 3:
			nor[_unido[a[k]]] += c
	var fin := {}
	for x in pos:
		nor[x] = nor[x].normalized()
		var p: Vector3 = pos[x] + nor[x] * grosor
		var falta: float = grosor * 0.55 - (p - _v[x]).dot(_n[x])  # nunca por dentro del cuerpo
		fin[x] = p + _n[x] * maxf(0.0, falta)
	var puestos := {}
	var poner := func(x: int) -> int:
		if not puestos.has(x):
			puestos[x] = _punto(que, fin[x], nor[x], color, _del_cuerpo(x))
		return puestos[x]
	for a in tris:
		var u := [_unido[a[0]], _unido[a[1]], _unido[a[2]]]
		var fs := u.map(func(x): return f.call(_v[x]))
		var poli: Array = []
		for k in 3:
			var j := (k + 1) % 3
			if fs[k] > 0.0:
				poli.append(poner.call(u[k]))
			if (fs[k] > 0.0) != (fs[j] > 0.0):
				var t: float = fs[k] / (fs[k] - fs[j])
				poli.append(_punto(que, fin[u[k]].lerp(fin[u[j]], t), nor[u[k]].lerp(nor[u[j]], t).normalized(), color,
					_del_cuerpo(u[k] if t < 0.5 else u[j])))
		for k in range(1, poli.size() - 1):
			_parte(que)["i"].append_array([poli[0], poli[k], poli[k + 1]])


# Una red de filas de puntos. "centros" dice hacia dónde queda dentro cada fila; "color" y "pesos" reciben el punto.
func _red(que: String, filas: Array, centros: Array, cerrada: bool, pesos: Callable, color := Callable()) -> void:
	var n := filas.size()
	var m: int = filas[0].size()
	var nor := []
	var caras := []
	for i in n:
		var fila := PackedVector3Array()
		fila.resize(m)
		nor.append(fila)
	for i in n - 1:
		for k in (m if cerrada else m - 1):
			var j := (k + 1) % m
			for t in [[[i, k], [i, j], [i + 1, j]], [[i, k], [i + 1, j], [i + 1, k]]]:
				var a: Vector3 = filas[t[0][0]][t[0][1]]
				var c: Vector3 = (filas[t[2][0]][t[2][1]] - a).cross(filas[t[1][0]][t[1][1]] - a)
				if c.dot(a - centros[t[0][0]]) < 0.0:
					c = -c
					t = [t[0], t[2], t[1]]
				for q in 3:
					nor[t[q][0]][t[q][1]] += c
				caras.append(t)
	if filas[0][0].distance_to(filas[n - 1][0]) < 0.0001:  # un aro: el final es el principio
		for k in m:
			var s: Vector3 = nor[0][k] + nor[n - 1][k]
			nor[0][k] = s
			nor[n - 1][k] = s
	var base := []
	for i in n:
		var fila := []
		for k in m:
			var p: Vector3 = filas[i][k]
			fila.append(_punto(que, p, nor[i][k].normalized(), color.call(p) if color.is_valid() else Color.WHITE, pesos.call(p)))
		base.append(fila)
	for t in caras:
		_parte(que)["i"].append_array([base[t[0][0]][t[0][1]], base[t[1][0]][t[1][1]], base[t[2][0]][t[2][1]]])


# Un cordón o una correa a lo largo de un camino: "fuera" es hacia dónde da la cara, "alto" y "ancho" su sección.
func _cordon(que: String, camino: Array, fuera: Array, alto: float, ancho: float, pesos: Callable, lados := 10) -> void:
	var aro: bool = camino[0].distance_to(camino[-1]) < 0.0001
	var filas := []
	var n := camino.size()
	for i in n:
		var antes: Vector3 = camino[i - 1] if i > 0 else (camino[n - 2] if aro else camino[0])
		var despues: Vector3 = camino[i + 1] if i < n - 1 else (camino[1] if aro else camino[n - 1])
		var va := (despues - antes).normalized()
		var lado: Vector3 = va.cross(fuera[i]).normalized()
		var cara := lado.cross(va).normalized()
		var punta := 1.0 if aro else clampf(minf(i, n - 1 - i) / 1.5, 0.05, 1.0)
		var fila := []
		for k in lados:
			var a := k * TAU / lados
			fila.append(camino[i] + (cara * cos(a) * alto + lado * sin(a) * ancho) * punta)
		filas.append(fila)
	if aro:
		filas[n - 1] = filas[0].duplicate()
	_red(que, filas, camino, true, pesos)


# Un aro ovalado alrededor de "c" (giro: inclinación del plano).
func _aro(que: String, c: Vector3, rx: float, rz: float, alto: float, ancho: float, pesos: Callable, giro := Basis.IDENTITY, pasos := 36) -> void:
	var camino := []
	var fuera := []
	for i in pasos + 1:
		var a := (i % pasos) * TAU / pasos
		camino.append(c + giro * Vector3(sin(a) * rx, 0, cos(a) * rz))
		fuera.append(giro * Vector3(sin(a) / rx, 0, cos(a) / rz).normalized())
	_cordon(que, camino, fuera, alto, ancho, pesos)


# Una bolsa de lados redondeados: niveles [altura, tamaño] y medidas a medio ancho y medio fondo.
func _bolsa(que: String, c: Vector3, niveles: Array, medio: Vector2, pesos: Callable) -> void:
	var filas := []
	var centros := []
	var todos := [[niveles[0][0], 0.02]] + niveles + [[niveles[-1][0], 0.02]]
	for nv in todos:
		var fila := []
		for k in 28:
			var a := k * TAU / 28
			var s := sin(a)
			var q := cos(a)
			fila.append(c + Vector3(signf(s) * pow(absf(s), 0.6) * medio.x * nv[1], nv[0], signf(q) * pow(absf(q), 0.6) * medio.y * nv[1]))
		filas.append(fila)
		centros.append(c + Vector3(0, (niveles[0][0] + niveles[-1][0]) / 2.0, 0))
	_red(que, filas, centros, true, pesos)


# Hasta dónde llega por delante (o por detrás) lo que ya está cosido en ese punto.
func _frente(que: String, x: float, y: float, sentido := 1.0) -> float:
	var z := -INF
	var lista: PackedVector3Array = _partes[que]["v"] if _partes.has(que) else _v
	for p in lista:
		if absf(p.x - x) < 0.03 and absf(p.y - y) < 0.03:
			z = maxf(z, p.z * sentido)
	return z * sentido


static func _cuello(p: Vector3) -> float:
	return 1.0 if p.y < 1.47 else minf(1.59 - p.y, Vector2(p.x, p.z + 0.03).length() - 0.095)  # sin la cabeza


func _guardar(id: String) -> void:
	var malla := ArrayMesh.new()
	var formato := (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	if _por == 8:
		formato |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var total := 0
	for que in _partes:
		var d: Dictionary = _partes[que]
		var datos := []
		datos.resize(Mesh.ARRAY_MAX)
		datos[Mesh.ARRAY_VERTEX] = d["v"]
		datos[Mesh.ARRAY_NORMAL] = d["n"]
		datos[Mesh.ARRAY_COLOR] = d["c"]
		datos[Mesh.ARRAY_BONES] = d["b"]
		datos[Mesh.ARRAY_WEIGHTS] = d["p"]
		datos[Mesh.ARRAY_INDEX] = d["i"]
		datos[Mesh.ARRAY_CUSTOM0] = d["v"].to_byte_array().to_float32_array()  # la forma en reposo, para la textura
		datos[Mesh.ARRAY_CUSTOM1] = d["n"].to_byte_array().to_float32_array()
		malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos, [], {}, formato)
		malla.surface_set_name(malla.get_surface_count() - 1, que)
		total += d["i"].size() / 3
	var e := ResourceSaver.save(malla, Ropa.CARPETA % id, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d triángulos, %s %s" % [id, total, _partes.keys(), "" if e == OK else "ERROR %d" % e])


# --- Las prendas ---

# Faldón del abrigo: cuelga de la cadera y acompaña a los muslos.
func _pesos_falda(p: Vector3) -> Array:
	var t := smoothstep(1.0, 0.76, p.y) * 0.97
	var s := smoothstep(-0.1, 0.1, p.x)
	return _pesos({"pelvis": 1.0 - t, "thigh_l": t * s + 0.0001, "thigh_r": t * (1.0 - s) + 0.0001})


static func _falda(t: float, a: float) -> Vector3:
	var r := 1.0 + 0.05 * t * sin(a * 6.0 + 0.7)
	return Vector3(sin(a) * lerpf(0.19, 0.275, t) * r, lerpf(1.02, 0.66, t), lerpf(-0.025, -0.035, t) + cos(a) * lerpf(0.155, 0.225, t) * r)


func _abrigo() -> void:
	_tela("cuero", func(p): return minf(minf(0.63 - absf(p.x), p.y - 0.96), _cuello(p)), 0.03, 14)
	var pecho := func(p): return _pesos_falda(p) if p.y < 1.0 else _cerca(p)
	var filas := []
	var centros := []
	for i in 11:
		var fila := []
		for k in 44:
			fila.append(_falda(i / 10.0, k * TAU / 44))
		filas.append(fila)
		centros.append(Vector3(0, fila[0].y, -0.03))
	_red("cuero", filas, centros, true, _pesos_falda)
	# Borrego en el cuello, los puños y el bajo
	_aro("borrego", Vector3(0, 1.545, -0.025), 0.135, 0.13, 0.042, 0.05, _cerca)
	for x in [-1.0, 1.0]:
		var giro := Basis(Vector3.BACK, PI / 2.0)
		_aro("borrego", Vector3(x * 0.615, 1.445, -0.072), 0.07, 0.065, 0.02, 0.04, _cerca, giro, 24)
	var bajo := []
	var fuera := []
	for k in 45:
		var a := (k % 44) * TAU / 44
		bajo.append(_falda(1.0, a))
		fuera.append(Vector3(sin(a), 0, cos(a)))
	_cordon("borrego", bajo, fuera, 0.02, 0.035, _pesos_falda)
	# La solapa de borrego que cierra delante, con sus botones de hueso
	var cierre := []
	for i in 23:
		var y := lerpf(1.5, 0.67, i / 22.0)
		cierre.append(Vector3(0.0, y, _falda((1.02 - y) / 0.36, 0.0).z if y < 1.0 else _frente("cuero", 0.0, y)))
	_cordon("borrego", cierre, cierre.map(func(_p): return Vector3.BACK), 0.012, 0.028, pecho)
	for y in [1.4, 1.27, 1.14, 0.88]:
		var z: float = _falda((1.02 - y) / 0.36, 0.0).z if y < 1.0 else _frente("cuero", 0.0, y)
		_cordon("correa", [Vector3(-0.06, y, z), Vector3(-0.03, y, z + 0.018), Vector3(0, y, z + 0.022), Vector3(0.03, y, z + 0.018), Vector3(0.06, y, z)],
			[Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK], 0.006, 0.008, pecho, 6)
		_cordon("hueso", [Vector3(0.0, y - 0.03, z + 0.03), Vector3(0.0, y - 0.015, z + 0.032), Vector3(0.0, y, z + 0.033), Vector3(0.0, y + 0.015, z + 0.032), Vector3(0.0, y + 0.03, z + 0.03)],
			[Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK], 0.009, 0.009, pecho, 8)
	# Cinturón y bolsillos
	_aro("correa", Vector3(0, 0.985, -0.025), 0.203, 0.165, 0.012, 0.027, func(_p): return _pesos({"pelvis": 0.8, "spine_01": 0.2}))
	_aro("metal", Vector3(0, 0.985, 0.156), 0.033, 0.03, 0.007, 0.006, func(_p): return _pesos({"pelvis": 0.8, "spine_01": 0.2}), Basis(Vector3.RIGHT, PI / 2.0), 16)
	for x in [-1.0, 1.0]:
		var camino := []
		var cara := []
		for i in 9:
			var a: float = x * lerpf(0.55, 1.15, i / 8.0)
			camino.append(_falda(0.42, a) + Vector3(sin(a), 0, cos(a)) * 0.006)
			cara.append(Vector3(sin(a), 0, cos(a)))
		_cordon("correa", camino, cara, 0.008, 0.022, _pesos_falda)


func _pesos_capa(p: Vector3) -> Array:
	var t := 1.5 - p.y
	var suelta := smoothstep(0.02, 0.2, t)
	var baja := smoothstep(0.3, 0.75, t)
	return _pesos({"spine_03": 1.0 - suelta + 0.0001, "capa_1": suelta * (1.0 - baja) + 0.0001, "capa_2": suelta * baja + 0.0001})


func _capa_pieles() -> void:
	# Sobre los hombros, una piel gruesa; de ella cuelga la capa.
	_tela("pieles", func(p): return minf(minf(0.29 - absf(p.x), p.y - 1.33 - 0.03 * sin(p.x * 40.0)), _cuello(p)), 0.052, 20, Color(0.8, 0.76, 0.72))
	_aro("pieles", Vector3(0, 1.55, -0.03), 0.145, 0.14, 0.05, 0.055, _cerca)
	var azar := FastNoiseLite.new()
	azar.seed = 5
	azar.frequency = 3.0
	var filas := []
	var centros := []
	for i in 19:
		var t := i / 18.0
		var fila := []
		for k in 41:
			var u := k / 20.0 - 1.0
			var a := u * lerpf(1.5, 1.3, t)
			var r := 1.0 + 0.07 * t * sin(u * 13.0) + 0.03 * t * sin(u * 29.0)
			var y := lerpf(1.5, 0.5, t) + pow(t, 4.0) * 0.09 * azar.get_noise_1d(u * 2.2) * 2.0 + 0.1 * u * u * t
			fila.append(Vector3(sin(a) * lerpf(0.29, 0.43, t) * r, y, -0.05 - cos(a) * lerpf(0.17, 0.28, t) * r))
		filas.append(fila)
		centros.append(Vector3(0, fila[20].y, 0.05))
	_red("pieles", filas, centros, false, _pesos_capa,
		func(p):  # varias pieles cosidas, cada una de su tono
			var trozo := Vector2i(floori(p.x * 5.0 + sin(p.y * 4.0) * 0.5), floori(p.y * 4.0))
			return Color.WHITE * (0.5 + 0.8 * absf(fmod(sin(trozo.x * 12.9 + trozo.y * 78.2) * 437.5, 1.0))))
	# El broche
	var z := _frente("pieles", 0.0, 1.42)
	var pecho := func(_p): return _pesos({"spine_03": 1.0})
	_cordon("correa", range(9).map(func(i): return Vector3(lerpf(-0.09, 0.09, i / 8.0), 1.42 - 0.02 * sin(i / 8.0 * PI), z + 0.03)), range(9).map(func(_i): return Vector3.BACK), 0.007, 0.009, pecho, 6)
	for x in [-1.0, 1.0]:
		_aro("metal", Vector3(x * 0.085, 1.42, z + 0.032), 0.02, 0.02, 0.008, 0.008, pecho, Basis(Vector3.RIGHT, PI / 2.0), 14)


func _turbante() -> void:
	var cabeza := func(_p): return _pesos({"Head": 1.0})
	var c := Vector3(0, 1.69, 0.012)
	# Vueltas de tela alrededor del casco, por encima del visor
	for i in 7:
		var h := 0.055 + i * 0.021
		var r := sqrt(maxf(0.001, 0.19 * 0.19 - h * h))
		var giro := Basis(Vector3.RIGHT, -0.36 + 0.03 * i) * Basis(Vector3.BACK, 0.16 * (1.0 if i % 2 == 0 else -1.0) * (1.0 - i * 0.08))
		_aro("lino", c + giro.y * h, r, r, 0.021, 0.03, cabeza, giro)
	var filas := []
	var centros := []
	var eje := Basis(Vector3.RIGHT, -0.2)
	for i in 7:
		var h := lerpf(0.12, 0.2, sin(i / 6.0 * PI / 2.0))
		var r := 0.15 * cos(i / 6.0 * PI / 2.0) + 0.001
		var fila := []
		for k in 24:
			fila.append(c + eje * Vector3(sin(k * TAU / 24) * r, h, cos(k * TAU / 24) * r))
		filas.append(fila)
		centros.append(c)
	_red("lino", filas, centros, true, cabeza)
	# Dos vueltas al cuello y la punta que cae por el pecho
	_aro("lino", Vector3(0, 1.525, -0.02), 0.155, 0.15, 0.03, 0.034, _cerca, Basis(Vector3.RIGHT, 0.16))
	_aro("lino", Vector3(0, 1.56, -0.02), 0.14, 0.135, 0.028, 0.03, _cerca, Basis(Vector3.RIGHT, 0.05) * Basis(Vector3.BACK, 0.12))
	var punta := [Vector3(0.1, 1.56, 0.07), Vector3(0.115, 1.52, 0.115)]
	for i in 9:
		var y := 1.46 - i * 0.045
		punta.append(Vector3(0.115 + 0.006 * sin(i), y, maxf(_frente("", 0.1, y), 0.1) + 0.05))
	_cordon("lino", punta, punta.map(func(_p): return Vector3.BACK), 0.008, 0.055, _cerca)


func _mochila_cuero() -> void:
	var espalda := func(_p): return _pesos({"spine_03": 1.0})
	_bolsa("cuero", Vector3(0, 1.0, -0.285), [[0.0, 0.8], [0.03, 0.94], [0.12, 1.02], [0.34, 1.0], [0.46, 0.9], [0.5, 0.78]], Vector2(0.19, 0.12), espalda)
	_bolsa("cuero", Vector3(0, 1.38, -0.29), [[0.0, 1.04], [0.05, 1.06], [0.11, 1.0], [0.15, 0.8]], Vector2(0.195, 0.13), espalda)
	_bolsa("cuero", Vector3(0, 1.03, -0.425), [[0.0, 0.85], [0.02, 1.0], [0.14, 1.0], [0.18, 0.8]], Vector2(0.115, 0.045), espalda)
	for x in [-1.0, 1.0]:
		_bolsa("cuero", Vector3(x * 0.215, 1.04, -0.28), [[0.0, 0.8], [0.02, 1.0], [0.18, 1.0], [0.22, 0.75]], Vector2(0.045, 0.075), espalda)
		var tira := [Vector3(x * 0.085, 1.54, -0.29), Vector3(x * 0.085, 1.535, -0.38), Vector3(x * 0.085, 1.48, -0.427), Vector3(x * 0.085, 1.38, -0.432), Vector3(x * 0.085, 1.24, -0.45), Vector3(x * 0.085, 1.21, -0.475), Vector3(x * 0.085, 1.12, -0.478)]
		_cordon("correa", tira, [Vector3.UP, Vector3(0, 1, -0.7), Vector3(0, 0.5, -1), Vector3.FORWARD, Vector3(0, 0.4, -1), Vector3.FORWARD, Vector3.FORWARD], 0.007, 0.017, espalda)
		_aro("metal", Vector3(x * 0.085, 1.3, -0.447), 0.023, 0.02, 0.005, 0.005, espalda, Basis(Vector3.RIGHT, PI / 2.0), 14)
		# Los tirantes: de la mochila, por encima del hombro, bajan por el pecho y vuelven por el costado
		var camino := [Vector3(x * 0.1, 1.44, -0.2), Vector3(x * 0.115, 1.53, -0.17), Vector3(x * 0.125, 1.58, -0.09), Vector3(x * 0.13, 1.565, 0.0)]
		var cara := [Vector3(0, 0.3, -1), Vector3(0, 0.8, -0.6), Vector3(0, 1, 0.1), Vector3(0, 0.8, 0.6)]
		for i in 6:
			var y := 1.48 - i * 0.055
			camino.append(Vector3(x * (0.13 + i * 0.006), y, _frente("", x * 0.13, y) + 0.034))
			cara.append(Vector3(0, 0.1, 1))
		for q in [[0.185, 1.15, 0.04], [0.195, 1.12, -0.05], [0.18, 1.09, -0.15], [0.13, 1.07, -0.22]]:
			camino.append(Vector3(x * q[0], q[1], q[2]))
			cara.append(Vector3(x, 0, 0.5 if q[2] > 0 else -0.4))
		_cordon("correa", camino, cara, 0.008, 0.022, func(p): return _cerca(p) if p.z > -0.1 else _pesos({"spine_03": 1.0}))
	# La manta enrollada arriba
	var manta := [-0.232, -0.23, -0.222, -0.1, 0.0, 0.1, 0.222, 0.23, 0.232].map(func(x): return Vector3(x, 1.6, -0.3))
	_cordon("borrego", manta, manta.map(func(_p): return Vector3.UP), 0.06, 0.06, espalda, 16)
	for x in [-0.12, 0.12]:
		_aro("correa", Vector3(x, 1.6, -0.3), 0.066, 0.066, 0.005, 0.014, espalda, Basis(Vector3.BACK, PI / 2.0), 20)


# --- Ropa primitiva: fibra trenzada y pieles sin teñir ---

# Una banda estrecha pegada al cuerpo donde "d" (distancia al centro de la banda) es menor que medio ancho.
func _banda(que: String, d: Callable, medio: float, grosor: float, donde := Callable()) -> void:
	_tela(que, func(p): return minf(medio - absf(d.call(p)), 1.0 if not donde.is_valid() else donde.call(p)), grosor, 10)


# Aplana lo que queda por debajo del suelo: las suelas.
func _suela() -> void:
	var suelo := -0.012
	for que in _partes:
		var v: PackedVector3Array = _partes[que]["v"]
		for i in v.size():
			v[i].y = maxf(v[i].y, suelo)
		suelo -= 0.002  # cada capa, un pelo por debajo de la anterior
		_partes[que]["v"] = v


func _camisa_fibra() -> void:
	_tela("fibra", func(p): return minf(minf(0.41 - absf(p.x), p.y - 0.97), _cuello(p)), 0.03, 12)
	var brazos := func(p): return p.y - 1.2
	_banda("trenza", func(p): return absf(p.x) - 0.4, 0.014, 0.036, brazos)
	# El faldón corto, con su bajo trenzado, y una cuerda a la cintura con las puntas colgando
	var filas := []
	var centros := []
	for i in 6:
		filas.append(range(44).map(func(k): return _falda(i * 0.1, k * TAU / 44)))
		centros.append(Vector3(0, filas[i][0].y, -0.03))
	_red("fibra", filas, centros, true, _pesos_falda)
	var bajo := range(45).map(func(k): return _falda(0.5, (k % 44) * TAU / 44))
	_cordon("trenza", bajo, bajo.map(func(p): return Vector3(p.x, 0, p.z + 0.03).normalized()), 0.008, 0.013, _pesos_falda)
	_aro("trenza", Vector3(0, 0.99, -0.025), 0.202, 0.164, 0.012, 0.013, _pesos_falda)
	for x in [0.05, 0.075]:
		var punta := range(6).map(func(i): return Vector3(x + i * 0.004, 0.99 - i * 0.032, 0.148 + i * 0.008))
		_cordon("trenza", punta, punta.map(func(_p): return Vector3.BACK), 0.008, 0.008, _pesos_falda, 8)
	_aro("trenza", Vector3(0, 1.525, -0.028), 0.118, 0.112, 0.014, 0.02, _cerca)
	# El escote, cerrado con un cordón en zigzag
	var cruce := []
	for i in 9:
		var y := 1.47 - i * 0.022
		var x := 0.022 * (1.0 if i % 2 == 0 else -1.0)
		cruce.append(Vector3(x, y, _frente("fibra", x, y) + 0.004))
	_cordon("trenza", cruce, cruce.map(func(_p): return Vector3.BACK), 0.005, 0.005, _cerca, 6)


func _pantalon(tela: String, grosor: float, bajo: float, tope: float) -> void:
	_tela(tela, func(p): return minf(minf(tope - p.y, p.y - bajo), 0.4 - absf(p.x)), grosor, 12)


func _pantalon_fibra(tope := 1.02) -> void:
	_pantalon("fibra", 0.022, 0.2, tope)
	_banda("trenza", func(p): return p.y - 0.215, 0.014, 0.028)
	for y in [0.27, 0.32]:  # las perneras, atadas a la pantorrilla
		_banda("trenza", func(p): return p.y - y - p.z * 0.35, 0.007, 0.028, func(p): return 0.45 - p.y)
	if tope > 1.0:
		_banda("trenza", func(p): return p.y - 1.0, 0.018, 0.03, func(p): return 0.4 - absf(p.x))


func _pantalon_fibra_con_abrigo() -> void:
	_pantalon_fibra(0.74)


func _pantalon_piel(tope := 1.02) -> void:
	_pantalon("cuero_crudo", 0.026, 0.17, tope)
	# Rodilleras de cuero más grueso y una costura de tiras por fuera de la pierna
	_tela("cuero", func(p): return minf(0.075 - Vector2(p.y - 0.53, (absf(p.x) - 0.13) * 1.1).length(), p.z + 0.06), 0.034, 10)
	for i in 9:
		var y := 0.28 + i * 0.05
		if y < tope - 0.05:
			_banda("correa", func(p): return p.y - y, 0.006, 0.03, func(p): return minf(absf(p.x) - 0.155, 0.4 - absf(p.x)))
	if tope > 1.0:
		_banda("correa", func(p): return p.y - 1.0, 0.018, 0.034, func(p): return 0.4 - absf(p.x))


func _pantalon_piel_con_abrigo() -> void:
	_pantalon_piel(0.74)


func _sandalias_fibra() -> void:
	_tela("trenza", func(p): return 0.026 - p.y, 0.018, 8)
	var pie := func(p): return 0.13 - p.y
	_banda("trenza", func(p): return p.z - 0.045, 0.02, 0.024, pie)
	_banda("trenza", func(p): return p.z + 0.015, 0.018, 0.024, pie)
	for y in [0.115, 0.165, 0.225]:  # las tiras suben cruzadas por el tobillo
		for lado in [-1.0, 1.0]:
			_banda("trenza", func(p): return p.y - y - (p.z + 0.08) * 0.45 * lado, 0.011, 0.024, func(p): return minf(0.32 - p.y, p.y - 0.06))
	_suela()


func _mitones_fibra() -> void:
	_tela("fibra", func(p): return minf(minf(absf(p.x) - 0.58, 0.79 - absf(p.x)), p.y - 1.2), 0.013, 5)
	for x in [0.6, 0.64, 0.68, 0.775]:
		_banda("trenza", func(p): return absf(p.x) - x - p.z * 0.25, 0.006, 0.018, func(p): return p.y - 1.2)


func _botas_piel() -> void:
	_tela("cuero_crudo", func(p): return 0.32 - p.y, 0.028, 22)
	_tela("cuero", func(p): return 0.03 - p.y, 0.036, 22)
	_banda("pelo_crudo", func(p): return p.y - 0.31, 0.035, 0.04)
	for y in [0.12, 0.2]:  # atadas con tiras de cuero
		_banda("correa", func(p): return p.y - y - (p.z + 0.08) * 0.5, 0.009, 0.035)
		_banda("correa", func(p): return p.y - y + (p.z + 0.08) * 0.3, 0.009, 0.035)
	_suela()


func _guantes_piel() -> void:
	_tela("cuero_crudo", func(p): return minf(absf(p.x) - 0.58, p.y - 1.2), 0.011, 2)
	_banda("pelo_crudo", func(p): return absf(p.x) - 0.605, 0.03, 0.022, func(p): return p.y - 1.2)
	_banda("correa", func(p): return absf(p.x) - 0.665, 0.008, 0.016, func(p): return p.y - 1.2)


func _chaleco_piel() -> void:
	var brazo := func(p): return 0.185 - absf(p.x) + (p.y - 1.4) * 0.12  # por dónde sale el brazo
	_tela("cuero_crudo", func(p): return minf(minf(brazo.call(p), p.y - 0.9), _cuello(p)), 0.034, 14)
	_banda("pelo_crudo", brazo, 0.018, 0.04, func(p): return p.y - 1.2)
	_banda("pelo_crudo", func(p): return p.y - 0.915, 0.026, 0.04, func(p): return 0.3 - absf(p.x))
	_aro("pelo_crudo", Vector3(0, 1.53, -0.028), 0.125, 0.12, 0.028, 0.032, _cerca)
	# Abierto por delante y atado con tiras y huesos
	for lado in [-1.0, 1.0]:
		var borde := []
		for i in 15:
			var y := lerpf(1.49, 0.91, i / 14.0)
			borde.append(Vector3(lado * 0.02, y, _frente("cuero_crudo", lado * 0.02, y) + 0.002))
		_cordon("pelo_crudo", borde, borde.map(func(_p): return Vector3.BACK), 0.01, 0.014, _cerca, 8)
	for y in [1.36, 1.22, 1.08]:
		var z := _frente("cuero_crudo", 0.0, y) + 0.018
		var tira := range(7).map(func(i): return Vector3(lerpf(-0.055, 0.055, i / 6.0), y, z + 0.008 * sin(i / 6.0 * PI) - 0.004))
		_cordon("correa", tira, tira.map(func(_p): return Vector3.BACK), 0.006, 0.008, _cerca, 6)
		var hueso := range(5).map(func(i): return Vector3(0.0, y - 0.024 + i * 0.012, z + 0.012))
		_cordon("hueso", hueso, hueso.map(func(_p): return Vector3.BACK), 0.007, 0.007, _cerca, 8)


func _capucha_piel() -> void:
	var cabeza := func(_p): return _pesos({"Head": 1.0})
	var c := Vector3(0, 1.69, 0.0)
	# Una bolsa alrededor del casco, abierta por delante y con un poco de pico detrás
	var filas := []
	var centros := []
	for i in 15:
		var a := lerpf(0.98, PI - 0.02, i / 14.0)
		var fila := []
		for k in 36:
			var g := k * TAU / 36
			var pico := 0.035 * pow(maxf(0.0, -cos(a)), 3.0)
			var r := 0.214 + pico
			var arriba := cos(g)
			var pliegue := 1.0 + 0.012 * sin(g * 7.0 + a * 3.0) * sin(a)
			fila.append(c + Vector3(sin(g) * sin(a) * r * pliegue, arriba * sin(a) * r * pliegue + pico * 0.8, cos(a) * r))
		filas.append(fila)
		centros.append(c + Vector3(0, 0, cos(a) * 0.15))
	_red("cuero_crudo", filas, centros, true, cabeza)
	var borde := []
	var fuera := []
	for k in 37:
		var g := (k % 36) * TAU / 36
		borde.append(c + Vector3(sin(g) * 0.178, cos(g) * 0.178, 0.122))
		fuera.append(Vector3(sin(g), cos(g), 0.5).normalized())
	_cordon("pelo_crudo", borde, fuera, 0.024, 0.03, cabeza)
	# La esclavina, sobre los hombros
	_tela("cuero_crudo", func(p): return minf(minf(0.23 - absf(p.x), p.y - 1.36 - 0.02 * absf(sin(p.x * 30.0))), _cuello(p)), 0.043, 16)
	_aro("cuero_crudo", Vector3(0, 1.535, -0.028), 0.14, 0.135, 0.03, 0.045, _cerca)


func _cinturon(rx: float, rz: float, y: float) -> void:
	var cadera := func(_p): return _pesos({"pelvis": 0.8, "spine_01": 0.2})
	var c := Vector3(0, y, -0.025)
	_aro("cuero", c, rx, rz, 0.009, 0.024, cadera)
	_aro("hueso", c + Vector3(0, 0, rz + 0.008), 0.026, 0.026, 0.007, 0.007, cadera, Basis(Vector3.RIGHT, PI / 2.0), 16)
	for a in [0.75, -0.75, 1.75, -1.75]:  # bolsas a los lados
		var fuera := Vector3(sin(a), 0, cos(a))
		var p := c + Vector3(sin(a) * rx, 0, cos(a) * rz) + fuera * 0.03
		_bolsa("cuero_crudo", p, [[-0.075, 0.8], [-0.06, 1.0], [0.0, 1.0], [0.012, 0.85]], Vector2(0.036, 0.03), cadera)
		_bolsa("cuero", p + fuera * 0.004, [[-0.016, 1.0], [0.012, 1.05], [0.022, 0.85]], Vector2(0.038, 0.031), cadera)


func _cinturon_bolsas() -> void:
	_cinturon(0.2, 0.152, 0.995)


func _cinturon_bolsas_con_abrigo() -> void:
	_cinturon(0.216, 0.18, 0.985)


# --- Cuero trabajado: curtido con corteza y reforzado con hierro ---

const CASCO := Vector3(0, 1.69, 0.012)  # el centro del casco del traje, de 0.19 de radio


# Una cúpula sobre el casco, desde la altura h0 (en su eje inclinado) hasta arriba.
func _cupula(que: String, h0: float, radio: float, eje: Basis) -> void:
	var filas := []
	var centros := []
	for i in 10:
		var a := lerpf(asin(h0 / radio), PI / 2.0 - 0.001, i / 9.0)
		filas.append(range(32).map(func(k): return CASCO + eje * Vector3(sin(k * TAU / 32) * cos(a), sin(a), cos(k * TAU / 32) * cos(a)) * radio))
		centros.append(CASCO)
	_red(que, filas, centros, true, func(_p): return _pesos({"Head": 1.0}))


# Un faldón corto y cerrado, hasta "largo" (1 es el del abrigo).
func _faldon(que: String, largo: float) -> void:
	var filas := []
	var centros := []
	var n := maxi(3, roundi(largo * 10.0) + 1)
	for i in n:
		filas.append(range(44).map(func(k): return _falda(i * largo / (n - 1), k * TAU / 44)))
		centros.append(Vector3(0, filas[i][0].y, -0.03))
	_red(que, filas, centros, true, _pesos_falda)


func _bajo(que: String, largo: float, alto: float, ancho: float) -> void:
	var camino := range(45).map(func(k): return _falda(largo, (k % 44) * TAU / 44))
	_cordon(que, camino, camino.map(func(p): return Vector3(p.x, 0, p.z + 0.03).normalized()), alto, ancho, _pesos_falda)


func _casco_cuero() -> void:
	var cabeza := func(_p): return _pesos({"Head": 1.0})
	var eje := Basis(Vector3.RIGHT, -0.36)
	_cupula("curtido", 0.05, 0.2, eje)
	var r := sqrt(0.2 * 0.2 - 0.05 * 0.05)
	_aro("metal", CASCO + eje.y * 0.05, r, r, 0.009, 0.013, cabeza, eje)
	# Dos nervios de hierro cruzados, con remaches en el aro
	for giro in [0.0, PI / 2.0]:
		var camino := range(19).map(func(i):
			var a := lerpf(asin(0.27), PI - asin(0.27), i / 18.0)
			return CASCO + eje * Basis(Vector3.UP, giro) * Vector3(0, sin(a), cos(a)) * 0.203)
		_cordon("metal", camino, camino.map(func(p): return (p - CASCO).normalized()), 0.006, 0.014, cabeza, 8)
	# Cubrenuca de cuero
	var filas := []
	var centros := []
	for i in 6:
		var t := i / 5.0
		filas.append(range(21).map(func(k):
			var a: float = PI + (k / 20.0 - 0.5) * 2.5
			return CASCO + Vector3(sin(a) * lerpf(0.2, 0.225, t), lerpf(0.0, -0.17, t), cos(a) * lerpf(0.2, 0.225, t))))
		centros.append(CASCO)
	_red("curtido", filas, centros, false, cabeza)
	_cordon("correa", filas[5], filas[5].map(func(p): return Vector3(p.x, 0, p.z).normalized()), 0.008, 0.01, cabeza, 6)


func _peto_cuero() -> void:
	var brazo := func(p): return 0.185 - absf(p.x) + (p.y - 1.4) * 0.12
	_tela("curtido", func(p): return minf(minf(brazo.call(p), p.y - 0.97), _cuello(p)), 0.034, 16)
	_banda("correa", brazo, 0.01, 0.04, func(p): return p.y - 1.2)
	_aro("correa", Vector3(0, 1.525, -0.028), 0.122, 0.117, 0.014, 0.02, _cerca)
	# Peto y espaldar de cuero doble con el borde de hierro, y tres correas al costado
	var placa := func(p): return 0.15 - Vector2(p.x * 1.05, maxf(absf(p.y - 1.27) - 0.06, 0.0) * 1.2).length()
	_tela("cuero", placa, 0.052, 18)
	_tela("metal", func(p): return 0.012 - absf(placa.call(p)), 0.056, 18)
	for y in [1.05, 1.13, 1.21]:
		_banda("correa", func(p): return p.y - y, 0.013, 0.042, func(p): return 0.25 - absf(p.x))
	# Hombreras
	for q in [[0.15, 0.25, 0.06], [0.215, 0.31, 0.047]]:
		_tela("cuero", func(p): return minf(minf(absf(p.x) - q[0], q[1] - absf(p.x)), p.y - 1.41), q[2], 16)
		_tela("metal", func(p): return minf(0.011 - absf(absf(p.x) - q[1] + 0.011), p.y - 1.41), q[2] + 0.003, 16)
	# Tiras de cuero que cuelgan del cinturón
	for k in 14:
		var a := (k + 0.5) * TAU / 14
		var filas := []
		var centros := []
		for i in 5:
			var t := i * 0.13
			var fila := range(5).map(func(j): return _falda(t, a + (j - 2) * 0.1) + Vector3(sin(a), 0, cos(a)) * (0.004 if k % 2 == 0 else 0.012))
			filas.append(fila)
			centros.append(Vector3(0, fila[0].y, -0.03))
		_red("curtido" if k % 2 == 0 else "cuero", filas, centros, false, _pesos_falda)
	var cadera := func(_p): return _pesos({"pelvis": 0.8, "spine_01": 0.2})
	_aro("correa", Vector3(0, 0.995, -0.025), 0.208, 0.17, 0.013, 0.03, cadera)
	_aro("metal", Vector3(0, 0.995, 0.158), 0.035, 0.03, 0.007, 0.007, cadera, Basis(Vector3.RIGHT, PI / 2.0), 16)


func _pantalon_curtido(tope := 1.02) -> void:
	_pantalon("curtido", 0.026, 0.17, tope)
	var delante := func(p): return p.z + 0.06
	var rodilla := func(p): return 0.07 - Vector2((p.y - 0.53) * 0.9, (absf(p.x) - 0.13) * 1.1).length()
	_tela("metal", func(p): return minf(rodilla.call(p), delante.call(p)), 0.038, 12)
	_tela("cuero", func(p): return minf(minf(0.055 - absf(absf(p.x) - 0.13), minf(0.72 - p.y, p.y - 0.62)), delante.call(p)), 0.034, 12)
	for y in [0.45, 0.61]:
		_banda("correa", func(p): return p.y - y, 0.011, 0.034, func(p): return 0.4 - absf(p.x))
	if tope > 1.0:
		_banda("correa", func(p): return p.y - 1.0, 0.018, 0.034, func(p): return 0.4 - absf(p.x))


func _pantalon_curtido_con_abrigo() -> void:
	_pantalon_curtido(0.74)


func _botas_curtidas() -> void:
	_tela("curtido", func(p): return 0.36 - p.y, 0.03, 22)
	_tela("correa", func(p): return 0.03 - p.y, 0.038, 22)
	_banda("correa", func(p): return p.y - 0.352, 0.012, 0.036)
	_tela("cuero", func(p): return minf(minf(0.045 - absf(absf(p.x) - 0.15), minf(0.33 - p.y, p.y - 0.13)), p.z + 0.08), 0.042, 18)  # espinillera
	for y in [0.17, 0.24, 0.3]:
		_banda("correa", func(p): return p.y - y, 0.01, 0.045)
	_suela()


func _guantes_curtidos(brazal := true) -> void:
	_tela("curtido", func(p): return minf(absf(p.x) - (0.6 if brazal else 0.5), p.y - 1.2), 0.011, 2)
	if not brazal:
		return
	_tela("cuero", func(p): return minf(minf(absf(p.x) - 0.47, 0.645 - absf(p.x)), p.y - 1.2), 0.026, 8)  # brazal
	for x in [0.475, 0.64]:
		_banda("metal", func(p): return absf(p.x) - x, 0.006, 0.031, func(p): return p.y - 1.2)
	for x in [0.53, 0.585]:
		_banda("correa", func(p): return absf(p.x) - x, 0.009, 0.031, func(p): return p.y - 1.2)


func _guantes_curtidos_con_abrigo() -> void:  # el brazal no cabe bajo una manga
	_guantes_curtidos(false)


# --- El Pantano: un sombrero con mosquitera ---

func _sombrero_velo() -> void:
	var cabeza := func(_p): return _pesos({"Head": 1.0})
	var c := CASCO + Vector3(0, 0, -0.01)
	var perfil := [[0.0, 0.255], [0.05, 0.245], [0.1, 0.215], [0.15, 0.175], [0.195, 0.125], [0.25, 0.1], [0.31, 0.078], [0.35, 0.068]]
	var filas := []
	var centros := []
	for q in perfil:
		filas.append(range(40).map(func(k): return c + Vector3(sin(k * TAU / 40) * (q[0] + 0.001), q[1], cos(k * TAU / 40) * (q[0] + 0.001))))
		centros.append(c)
	_red("trenza", filas, centros, true, cabeza)
	for q in perfil.slice(1):  # las vueltas de la paja
		_aro("trenza", c + Vector3(0, q[1], 0), q[0], q[0], 0.006, 0.008, cabeza)
	_aro("curtido", c + Vector3(0, 0.133, 0), 0.196, 0.196, 0.008, 0.016, cabeza)
	filas = []
	centros = []
	for i in 9:
		var t := i / 8.0
		filas.append(range(48).map(func(k):
			var r := lerpf(0.245, 0.225, t) * (1.0 + 0.035 * t * sin(k * TAU / 48 * 12.0))
			return c + Vector3(sin(k * TAU / 48) * r, lerpf(0.105, -0.2, t), cos(k * TAU / 48) * r)))
		centros.append(c + Vector3(0, filas[i][0].y - c.y, 0))
	_red("velo", filas, centros, true, cabeza)
	filas[8].append(filas[8][0])
	_cordon("lino", filas[8], filas[8].map(func(p): return Vector3(p.x, 0, p.z - c.z).normalized()), 0.005, 0.007, cabeza, 6)


# --- El Desierto: túnica suelta, botas y gafas contra la arena ---

func _tunica_desierto() -> void:
	_tela("duna", func(p): return minf(minf(0.57 - absf(p.x), p.y - 0.96), _cuello(p)), 0.038, 18)
	_faldon("duna", 1.0)
	_bajo("anil", 1.0, 0.009, 0.026)
	_banda("anil", func(p): return absf(p.x) - 0.55, 0.018, 0.043, func(p): return p.y - 1.2)
	_aro("anil", Vector3(0, 1.525, -0.028), 0.125, 0.12, 0.018, 0.026, _cerca)
	# Cruzada en el pecho y ceñida con una faja
	var cruce := range(12).map(func(i):
		var t: float = i / 11.0
		var p := Vector3(lerpf(0.1, -0.15, t), lerpf(1.49, 1.03, t), 0)
		p.z = _frente("duna", p.x, p.y) + 0.003
		return p)
	_cordon("anil", cruce, cruce.map(func(p): return Vector3(p.x * 2.0, 0, 1).normalized()), 0.007, 0.018, _cerca, 8)
	for i in 3:
		_aro("anil", Vector3(0, 0.965 + i * 0.03, -0.025), 0.208, 0.168, 0.014, 0.019, _pesos_falda, Basis(Vector3.BACK, 0.05 * (i - 1)))
	for x in [0.09, 0.125]:
		var punta := range(8).map(func(i): return _falda(0.12 + i * 0.075, x * 4.0) + Vector3(0, 0, 0.012))
		_cordon("anil", punta, punta.map(func(_p): return Vector3.BACK), 0.006, 0.02, _pesos_falda, 8)


func _botas_duna() -> void:
	_tela("duna", func(p): return 0.31 - p.y, 0.036, 22)
	_tela("curtido", func(p): return 0.05 - p.y, 0.043, 22)
	for i in 6:  # vendas de tela que no dejan entrar la arena
		var y := 0.13 + i * 0.032
		_banda("lino", func(p): return p.y - y - (p.z + 0.08) * (0.25 if i % 2 == 0 else -0.2), 0.013, 0.043)
	_banda("anil", func(p): return p.y - 0.305, 0.012, 0.046)
	_suela()


func _gafas_vidrio() -> void:
	var cabeza := func(_p): return _pesos({"Head": 1.0})
	_aro("curtido", CASCO + Vector3(0, 0.0, 0), 0.196, 0.196, 0.006, 0.017, cabeza)
	for x in [-1.0, 1.0]:
		var giro := Basis(Vector3.UP, x * 0.34)
		var c := CASCO + giro * Vector3(0, 0, 0.197)
		var eje := giro * Basis(Vector3.RIGHT, PI / 2.0)
		_aro("curtido", c, 0.054, 0.046, 0.013, 0.016, cabeza, eje, 24)
		_aro("metal", c + giro.z * 0.017, 0.05, 0.042, 0.006, 0.007, cabeza, eje, 24)
		var filas := []
		var centros := []
		for i in 4:
			var r := cos(i / 3.0 * PI / 2.0) + 0.001
			filas.append(range(24).map(func(k): return c + giro * Vector3(sin(k * TAU / 24) * 0.049 * r, cos(k * TAU / 24) * 0.041 * r, 0.012 + 0.012 * sin(i / 3.0 * PI / 2.0))))
			centros.append(c - giro.z * 0.05)
		_red("lente", filas, centros, true, cabeza)


# --- Las Cumbres: cuero doble forrado de pelo blanco ---

func _gorro_cumbres() -> void:
	var cabeza := func(_p): return _pesos({"Head": 1.0})
	var eje := Basis(Vector3.RIGHT, -0.3)
	_cupula("cuero_gris", 0.04, 0.205, eje)
	_aro("pelo_blanco", CASCO + eje.y * 0.075, 0.192, 0.192, 0.022, 0.042, cabeza, eje)
	for giro in [0.0, PI / 2.0]:  # las costuras
		var camino := range(15).map(func(i):
			var a := lerpf(0.5, PI - 0.5, i / 14.0)
			return CASCO + eje * Basis(Vector3.UP, giro) * Vector3(0, sin(a), cos(a)) * 0.206)
		_cordon("correa", camino, camino.map(func(p): return (p - CASCO).normalized()), 0.004, 0.005, cabeza, 6)
	for x in [-1.0, 1.0]:  # orejeras
		var camino := range(8).map(func(i): return CASCO + Vector3(x * (0.196 + 0.012 * sin(i / 7.0 * PI)), 0.05 - i * 0.03, -0.045 + 0.004 * i))
		_cordon("pelo_blanco", camino, camino.map(func(_p): return Vector3(x, 0, 0)), 0.016, 0.062, cabeza)
	var nuca := range(9).map(func(i): return CASCO + Basis(Vector3.UP, PI + (i / 8.0 - 0.5) * 2.4) * Vector3(0, -0.05, 0.205))
	_cordon("pelo_blanco", nuca, nuca.map(func(p): return Vector3(p.x, 0, p.z).normalized()), 0.018, 0.06, cabeza)


func _parka_cumbres() -> void:
	_tela("cuero_gris", func(p): return minf(minf(0.63 - absf(p.x), p.y - 0.96), _cuello(p)), 0.038, 16)
	_faldon("cuero_gris", 1.0)
	_bajo("pelo_blanco", 1.0, 0.024, 0.045)
	# Pelo en los hombros, el cuello y los puños
	_tela("pelo_blanco", func(p): return minf(minf(0.25 - absf(p.x), p.y - 1.4 - 0.015 * sin(p.x * 35.0)), _cuello(p)), 0.05, 18)
	_aro("pelo_blanco", Vector3(0, 1.55, -0.025), 0.145, 0.14, 0.045, 0.055, _cerca)
	for x in [-1.0, 1.0]:
		_aro("pelo_blanco", Vector3(x * 0.615, 1.445, -0.072), 0.074, 0.069, 0.022, 0.045, _cerca, Basis(Vector3.BACK, PI / 2.0), 24)
	# Acolchada: costuras alrededor del cuerpo y de los brazos
	for y in [1.08, 1.18, 1.28]:
		_banda("cuero_gris", func(p): return p.y - y, 0.016, 0.045, func(p): return 0.25 - absf(p.x))
	for x in [0.36, 0.45, 0.54]:
		_banda("cuero_gris", func(p): return absf(p.x) - x, 0.016, 0.045, func(p): return p.y - 1.2)
	# Cerrada delante con broches de hierro
	var pecho := func(p): return _pesos_falda(p) if p.y < 1.0 else _cerca(p)
	var delante := func(y): return _falda((1.02 - y) / 0.36, 0.0).z if y < 1.0 else _frente("cuero_gris", 0.0, y)
	var cierre := range(20).map(func(i):
		var y := lerpf(1.4, 0.69, i / 19.0)
		return Vector3(0, y, delante.call(y)))
	_cordon("cuero_gris", cierre, cierre.map(func(_p): return Vector3.BACK), 0.01, 0.035, pecho)
	for y in [1.33, 1.23, 1.13, 0.88, 0.78]:
		var z: float = delante.call(y) + 0.014
		_cordon("metal", [Vector3(-0.045, y, z - 0.006), Vector3(-0.02, y, z), Vector3(0.02, y, z), Vector3(0.045, y, z - 0.006)], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK], 0.006, 0.01, pecho, 8)
	_aro("correa", Vector3(0, 0.985, -0.025), 0.207, 0.17, 0.013, 0.03, func(_p): return _pesos({"pelvis": 0.8, "spine_01": 0.2}))
	_aro("metal", Vector3(0, 0.985, 0.162), 0.036, 0.032, 0.007, 0.007, func(_p): return _pesos({"pelvis": 0.8, "spine_01": 0.2}), Basis(Vector3.RIGHT, PI / 2.0), 16)


func _pantalon_cumbres(tope := 1.02) -> void:
	_pantalon("cuero_gris", 0.034, 0.17, tope)
	for y in [0.4, 0.5, 0.6, 0.7]:
		_banda("cuero_gris", func(p): return p.y - y, 0.016, 0.04, func(p): return 0.4 - absf(p.x))
	if tope > 1.0:
		_banda("pelo_blanco", func(p): return p.y - 0.995, 0.025, 0.04, func(p): return 0.4 - absf(p.x))


func _pantalon_cumbres_con_abrigo() -> void:
	_pantalon_cumbres(0.74)


func _botas_cumbres() -> void:
	_tela("cuero_gris", func(p): return 0.16 - p.y, 0.034, 24)
	_tela("correa", func(p): return 0.035 - p.y, 0.043, 24)
	_tela("pelo_blanco", func(p): return minf(0.38 - p.y, p.y - 0.14), 0.044, 22)
	for y in [0.2, 0.27, 0.34]:
		_banda("correa", func(p): return p.y - y - (p.z + 0.08) * (0.3 if y < 0.25 else -0.3), 0.01, 0.068)
	_suela()


func _guantes_cumbres() -> void:
	_tela("cuero_gris", func(p): return minf(absf(p.x) - 0.58, p.y - 1.2), 0.014, 3)
	_banda("pelo_blanco", func(p): return absf(p.x) - 0.615, 0.045, 0.028, func(p): return p.y - 1.2)
	_banda("correa", func(p): return absf(p.x) - 0.675, 0.008, 0.019, func(p): return p.y - 1.2)


# --- Los Tejedores: malla oscura, placas de aleación y venas de energía ---

func _yelmo_tejedor() -> void:
	var cabeza := func(_p): return _pesos({"Head": 1.0})
	var eje := Basis(Vector3.RIGHT, -0.3)
	_cupula("placa", 0.045, 0.206, eje)
	var r := sqrt(0.206 * 0.206 - 0.045 * 0.045)
	_aro("runa", CASCO + eje.y * 0.045, r, r, 0.006, 0.008, cabeza, eje)
	# La nuca y las mejillas, abiertas delante para el visor
	var filas := []
	var centros := []
	for i in 9:
		var a := lerpf(0.35, -0.8, i / 8.0)
		var abre := lerpf(1.0, 0.62, i / 8.0)
		filas.append(range(33).map(func(k):
			var g: float = lerpf(abre, TAU - abre, k / 32.0)
			return CASCO + Vector3(sin(g) * cos(a), sin(a), cos(g) * cos(a)) * 0.2))
		centros.append(CASCO)
	_red("placa", filas, centros, false, cabeza)
	for k in [0, 32]:
		var borde := filas.map(func(f): return f[k])
		_cordon("placa", borde, borde.map(func(p): return (p - CASCO).normalized()), 0.009, 0.011, cabeza, 8)
	# Cresta hacia atrás y dos luces en las sienes
	var cresta := range(13).map(func(i):
		var a: float = lerpf(0.75, 2.75, i / 12.0)
		return CASCO + eje * Vector3(0, sin(a), cos(a)) * (0.206 + 0.03 * sin(i / 12.0 * PI)))
	_cordon("placa", cresta, cresta.map(func(p): return (p - CASCO).normalized()), 0.022, 0.012, cabeza, 8)
	_cordon("runa", cresta.map(func(p): return p + (p - CASCO).normalized() * 0.017), cresta.map(func(p): return (p - CASCO).normalized()), 0.007, 0.005, cabeza, 6)
	for x in [-1.0, 1.0]:
		var c := CASCO + Vector3(x * 0.2, -0.02, 0.02)
		_aro("placa", c, 0.036, 0.036, 0.01, 0.012, cabeza, Basis(Vector3.BACK, PI / 2.0), 20)
		_aro("runa", c + Vector3(x * 0.002, 0, 0), 0.013, 0.013, 0.012, 0.012, cabeza, Basis(Vector3.BACK, PI / 2.0), 14)


func _coraza_tejedora() -> void:
	_tela("malla", func(p): return minf(minf(0.6 - absf(p.x), p.y - 0.96), _cuello(p)), 0.026, 14)
	# Peto y espaldar en dos mitades, con la vena de energía en medio
	_tela("placa", func(p): return minf(minf(minf(0.17 - absf(p.x), absf(p.x) - 0.012), p.y - 1.2 - absf(p.x) * 0.45), minf(1.47 - p.y, _cuello(p))), 0.044, 14)
	_tela("runa", func(p): return minf(minf(0.02 - absf(p.x), p.y - 1.0), 1.46 - p.y), 0.034, 14)
	for y in [1.02, 1.085, 1.15]:  # el vientre, en láminas
		_tela("placa", func(p): return minf(minf(0.026 - absf(p.y - y - absf(p.x) * 0.3), absf(p.x) - 0.02), 0.3 - absf(p.x)), 0.038, 14)
	# Hombreras y placas del brazo
	_tela("placa", func(p): return minf(minf(absf(p.x) - 0.155, 0.285 - absf(p.x)), p.y - 1.4), 0.056, 14)
	_tela("placa", func(p): return minf(minf(absf(p.x) - 0.31, 0.4 - absf(p.x)), p.y - 1.41), 0.042, 14)
	_tela("placa", func(p): return minf(minf(absf(p.x) - 0.455, 0.585 - absf(p.x)), p.y - 1.2), 0.036, 14)
	for x in [0.298, 0.43, 0.59]:
		_banda("runa", func(p): return absf(p.x) - x, 0.012, 0.034, func(p): return p.y - 1.2)
	_aro("placa", Vector3(0, 1.545, -0.028), 0.128, 0.122, 0.034, 0.02, _cerca)
	_aro("runa", Vector3(0, 1.515, -0.028), 0.142, 0.136, 0.005, 0.007, _cerca)
	# El corazón de la coraza
	var pecho := func(_p): return _pesos({"spine_03": 1.0})
	var z := _frente("placa", 0.03, 1.33)
	var tumbado := Basis(Vector3.RIGHT, PI / 2.0)
	_aro("placa", Vector3(0, 1.33, z), 0.045, 0.045, 0.014, 0.012, pecho, tumbado, 24)
	_aro("runa", Vector3(0, 1.33, z + 0.004), 0.02, 0.02, 0.012, 0.018, pecho, tumbado, 20)
	# Faldones de placa: delante, detrás y a los lados
	for k in 6:
		var a := k * TAU / 6 + PI / 6.0
		var filas := []
		var centros := []
		for i in 6:
			var t := 0.06 + i * 0.1
			var medio := 0.4 - maxf(0.0, i - 3) * 0.1
			var fila := range(7).map(func(j): return _falda(t, a + (j / 3.0 - 1.0) * medio) + Vector3(sin(a), 0, cos(a)) * 0.008)
			filas.append(fila)
			centros.append(Vector3(0, fila[0].y, -0.03))
		_red("placa", filas, centros, false, _pesos_falda)
		var borde: Array = filas.map(func(f): return f[0]) + filas[5].slice(1, 6)
		var otro: Array = filas.map(func(f): return f[6])
		otro.reverse()
		borde += otro
		_cordon("runa", borde, borde.map(func(p): return Vector3(p.x, 0, p.z + 0.03).normalized()), 0.004, 0.005, _pesos_falda, 6)
	_aro("malla", Vector3(0, 0.99, -0.025), 0.208, 0.17, 0.012, 0.028, func(_p): return _pesos({"pelvis": 0.8, "spine_01": 0.2}))


func _perneras_tejedoras(tope := 1.02) -> void:
	_pantalon("malla", 0.022, 0.17, tope)
	var fuera := func(p): return maxf(p.z + 0.05, absf(p.x) - 0.13)  # por delante y por fuera de la pierna
	_tela("placa", func(p): return minf(minf(minf(tope - 0.04, 0.87) - p.y, p.y - 0.62), fuera.call(p)), 0.034, 12)
	_tela("placa", func(p): return minf(0.075 - Vector2(p.y - 0.53, (absf(p.x) - 0.13) * 1.1).length(), p.z + 0.06), 0.042, 12)
	_tela("placa", func(p): return minf(minf(0.44 - p.y, p.y - 0.2), fuera.call(p)), 0.033, 12)
	for y in [0.605, 0.455]:
		_banda("runa", func(p): return p.y - y, 0.011, 0.03, func(p): return 0.4 - absf(p.x))
	if tope > 1.0:
		_banda("malla", func(p): return p.y - 1.0, 0.018, 0.032, func(p): return 0.4 - absf(p.x))


func _perneras_tejedoras_con_abrigo() -> void:
	_perneras_tejedoras(0.74)


func _botas_tejedoras() -> void:
	_tela("malla", func(p): return 0.35 - p.y, 0.03, 22)
	_tela("correa", func(p): return 0.03 - p.y, 0.044, 22)
	_tela("runa", func(p): return 0.016 - absf(p.y - 0.045), 0.04, 22)  # la suela que frena las caídas
	_tela("placa", func(p): return minf(minf(0.115 - p.y, p.y - 0.06), 1.0), 0.04, 22)
	_tela("placa", func(p): return minf(minf(0.33 - p.y, p.y - 0.15), p.z + 0.1), 0.043, 22)
	_banda("runa", func(p): return p.y - 0.342, 0.012, 0.038)
	_suela()


func _guantes_tejedores(brazal := true) -> void:
	_tela("malla", func(p): return minf(absf(p.x) - (0.6 if brazal else 0.54), p.y - 1.2), 0.011, 2)
	_tela("placa", func(p): return minf(minf(absf(p.x) - 0.69, 0.78 - absf(p.x)), p.y - 1.445), 0.02, 2)  # el dorso
	_banda("runa", func(p): return absf(p.x) - 0.672, 0.009, 0.019, func(p): return p.y - 1.2)
	if brazal:
		_tela("placa", func(p): return minf(minf(absf(p.x) - 0.5, 0.65 - absf(p.x)), p.y - 1.2), 0.027, 2)
		_banda("runa", func(p): return absf(p.x) - 0.51, 0.011, 0.031, func(p): return p.y - 1.2)


func _guantes_tejedores_con_abrigo() -> void:
	_guantes_tejedores(false)


func _manto_tejedor() -> void:
	var punto := func(u: float, t: float) -> Vector3:
		var a := u * lerpf(1.25, 1.05, t)
		var r := 1.0 + 0.05 * t * cos(u * 14.0)
		return Vector3(sin(a) * lerpf(0.27, 0.42, t) * r, lerpf(1.5, 0.46, t) + 0.3 * t * t * u * u, -0.06 - cos(a) * lerpf(0.17, 0.27, t) * r)
	var filas := []
	var centros := []
	for i in 21:
		filas.append(range(41).map(func(k): return punto.call(k / 20.0 - 1.0, i / 20.0)))
		centros.append(Vector3(0, filas[i][20].y, 0.05))
	_red("seda", filas, centros, false, _pesos_capa)
	# Venas de energía: el borde y un dibujo que se abre desde la nuca
	var fuera := func(camino: Array) -> Array: return camino.map(func(p): return Vector3(p.x * 0.7, 0, p.z).normalized())
	var bordes := [range(41).map(func(k): return punto.call(k / 20.0 - 1.0, 1.0))]
	for u in [-1.0, 1.0]:
		bordes.append(range(21).map(func(i): return punto.call(u, i / 20.0)))
	for u in [-0.66, -0.33, 0.33, 0.66]:
		bordes.append(range(19).map(func(i):
			var t: float = i / 18.0
			return punto.call(u * smoothstep(0.0, 0.45, t), 0.1 + t * 0.78) + Vector3(0, 0, -0.004)))
	for c in bordes:
		_cordon("runa", c, fuera.call(c), 0.004, 0.006, _pesos_capa, 6)
	# Los broches de placa en los hombros y la cadena que los une por detrás
	var espalda := func(_p): return _pesos({"spine_03": 1.0})
	for x in [-1.0, 1.0]:
		_bolsa("placa", Vector3(x * 0.2, 1.505, -0.09), [[0.0, 0.85], [0.02, 1.0], [0.045, 0.9], [0.06, 0.5]], Vector2(0.085, 0.09), espalda)
		_aro("runa", Vector3(x * 0.2, 1.558, -0.09), 0.035, 0.035, 0.006, 0.006, espalda, Basis.IDENTITY, 20)
	var cuello := range(13).map(func(i): return Vector3(sin((i / 6.0 - 1.0) * 1.3) * 0.2, 1.53, -0.05 - cos((i / 6.0 - 1.0) * 1.3) * 0.13))
	_cordon("placa", cuello, cuello.map(func(p): return Vector3(p.x, 0, p.z).normalized()), 0.016, 0.03, espalda)


func _nucleo(rx: float, rz: float) -> void:
	var cadera := func(_p): return _pesos({"pelvis": 0.8, "spine_01": 0.2})
	var c := Vector3(0, 0.99, -0.025)
	_aro("malla", c, rx, rz, 0.008, 0.02, cadera)
	for y in [-0.02, 0.02]:
		_aro("placa", c + Vector3(0, y, 0), rx + 0.003, rz + 0.003, 0.006, 0.005, cadera)
	var z := rz + 0.012
	var tumbado := Basis(Vector3.RIGHT, PI / 2.0)
	_aro("placa", c + Vector3(0, 0, z), 0.052, 0.052, 0.014, 0.014, cadera, tumbado, 24)
	_bolsa("runa", c + Vector3(0, -0.03, z), [[0.0, 0.5], [0.012, 0.9], [0.03, 1.0], [0.048, 0.9], [0.06, 0.5]], Vector2(0.034, 0.026), cadera)
	for a in [0.7, -0.7, 1.1, -1.1]:  # las reservas de cristal
		var p := c + Vector3(sin(a) * (rx + 0.016), 0, cos(a) * (rz + 0.016))
		_bolsa("runa", p, [[-0.035, 0.7], [-0.03, 1.0], [0.03, 1.0], [0.035, 0.7]], Vector2(0.014, 0.014), cadera)
		for y in [-0.042, 0.03]:
			_bolsa("placa", p + Vector3(0, y, 0), [[0.0, 1.0], [0.012, 1.0]], Vector2(0.019, 0.019), cadera)


func _nucleo_tejedor() -> void:
	_nucleo(0.2, 0.152)


func _nucleo_tejedor_con_abrigo() -> void:
	_nucleo(0.217, 0.18)
