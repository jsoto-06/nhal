extends RefCounted
# Por dónde se puede ir andando: una rejilla de 4 m sobre el terreno, con el buscador de caminos de Godot.
# Las laderas en las que resbalas no se pisan y el agua profunda cuesta mucho (se nada solo si no queda otra).
# shortcut: solo mira el terreno, no árboles, rocas ni paredes tuyas; añadirlas si la flecha te mete contra ellas.

const CELDA := 4.0
const LADO := 256
const PENDIENTE_MAXIMA := 0.9  # tangente de los 42 grados a partir de los que resbalas
const HONDO := 1.2             # metros de agua a partir de los que nadas
const PESO_AGUA := 5.0

var _terreno
var _rejilla := AStarGrid2D.new()
var _tarea := -1
var _lista := false


func _init(terreno) -> void:
	_terreno = terreno


# Se calcula una sola vez y en segundo plano, para no parar la imagen.
func preparar() -> void:
	if _tarea < 0 and not _lista:
		_tarea = WorkerThreadPool.add_task(_construir)


func lista() -> bool:
	if _tarea >= 0 and WorkerThreadPool.is_task_completed(_tarea):
		esperar()
	return _lista


func esperar() -> void:
	if _tarea >= 0:
		WorkerThreadPool.wait_for_task_completion(_tarea)
		_tarea = -1
		_lista = true


func _construir() -> void:
	_rejilla.region = Rect2i(0, 0, LADO, LADO)
	_rejilla.cell_size = Vector2(CELDA, CELDA)
	_rejilla.offset = Vector2(CELDA, CELDA) / 2.0
	_rejilla.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_rejilla.update()
	for cz in LADO:
		for cx in LADO:
			var x := (cx + 0.5) * CELDA
			var z := (cz + 0.5) * CELDA
			var h: float = _terreno.altura(x, z)
			var cuesta := Vector2(_terreno.altura(x + 1.5, z) - _terreno.altura(x - 1.5, z),
				_terreno.altura(x, z + 1.5) - _terreno.altura(x, z - 1.5)).length() / 3.0
			var c := Vector2i(cx, cz)
			if h < -HONDO:
				_rejilla.set_point_weight_scale(c, PESO_AGUA)
			elif cuesta > PENDIENTE_MAXIMA:
				_rejilla.set_point_solid(c)
			elif cuesta > 0.6:
				_rejilla.set_point_weight_scale(c, 1.6)


func _celda(p: Vector2) -> Vector2i:
	return Vector2i((p / CELDA).floor()).clamp(Vector2i.ZERO, Vector2i.ONE * (LADO - 1))


# La celda pisable más cercana (puedes estar subido a una ladera, o el objetivo estar pegado a una).
func _pisable(c: Vector2i) -> Vector2i:
	for r in 8:
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var v := c + Vector2i(dx, dz)
				if _rejilla.is_in_boundsv(v) and not _rejilla.is_point_solid(v):
					return v
	return c


# Si se puede ir en línea recta sin meterse en nada peor que donde ya estás.
func despejado(a: Vector2, b: Vector2) -> bool:
	var tope := maxf(1.6, _rejilla.get_point_weight_scale(_celda(a)))
	var pasos := ceili(a.distance_to(b) / (CELDA / 2.0))
	for i in range(1, pasos + 1):
		var c := _celda(a.lerp(b, float(i) / pasos))
		if _rejilla.is_point_solid(c) or _rejilla.get_point_weight_scale(c) > tope:
			return false
	return true


# El camino de "desde" a "hasta" (x, z), o vacío si no hay ninguno.
func camino(desde: Vector2, hasta: Vector2) -> PackedVector2Array:
	if despejado(desde, hasta):
		return PackedVector2Array([desde, hasta])
	var r := _rejilla.get_point_path(_pisable(_celda(desde)), _pisable(_celda(hasta)))
	if r.is_empty():
		return r
	r[0] = desde
	r.append(hasta)
	return r


# Hacia qué punto del camino hay que mirar ahora: el más lejano al que puedes ir derecho.
func siguiente(desde: Vector2, ruta: PackedVector2Array) -> Vector2:
	var mejor := ruta[ruta.size() - 1]
	if despejado(desde, mejor):
		return mejor
	# El punto del camino que tienes más cerca: lo anterior ya queda atrás.
	var cerca := 0
	for i in ruta.size():
		if desde.distance_squared_to(ruta[i]) < desde.distance_squared_to(ruta[cerca]):
			cerca = i
	mejor = ruta[mini(cerca + 2, ruta.size() - 1)]
	for i in range(cerca + 3, mini(cerca + 16, ruta.size())):
		if not despejado(desde, ruta[i]):
			break
		mejor = ruta[i]
	return mejor
