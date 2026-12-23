extends Node
# El lobo salvaje: desconfía, te rodea, se va, ataca si le provocas o de noche, respeta el fuego y duerme en manada.
#   godot --headless --path . res://pruebas/lobo.tscn -- --foto

const Estacion := preload("res://entidades/estacion.gd")
var _mal := 0
var m
var f
var j


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


# Espera, como mucho "s" segundos de juego, a que pase algo.
func _hasta(que: Callable, s: float) -> bool:
	for i in int(s * 60.0):
		if que.call():
			return true
		await get_tree().physics_frame
	return que.call()


func _jauria(d: float) -> Array:
	for a in f.animales.filter(f.es_salvaje):
		f.retirar(a)
	var c: Vector3 = j.global_position + Vector3(0, 0, -d)
	c.y = m.terreno.altura(c.x, c.z)
	var l: Array = f.crear_jauria(c)
	for a in l:
		a._aullido = 1e9
	return l


func _todos(l: Array, estados: Array) -> bool:
	return l.all(func(a): return a.estado in estados)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	p.interfaz.dialogo.cerrar()
	Engine.time_scale = 3.0  # y los pasos de física, a la par
	Engine.physics_ticks_per_second = 180
	Reloj.escala = 0.0
	Reloj.hora = 12.0
	j = p.jugador
	m = p.mundo
	f = m.fauna
	f.automatica = false
	j.cuerpo.dios = true
	f.viento = Vector3.RIGHT

	var l := _jauria(17.0)
	_ver("son tres, con un jefe", l.size() == 3 and l.filter(func(a): return a.macho).size() == 1 and l.all(func(a): return a.manada.size() == 3))
	for a in l:
		a.rotation.y = PI  # mirando hacia ti
	_ver("te ven y se avisan", await _hasta(func(): return _todos(l, ["alerta", "rondar"]), 3.0))
	_ver("de día te rodean", await _hasta(func(): return _todos(l, ["rondar"]), 4.0))
	var ataques := [0]
	var cerca := [99.0]
	_ver("y al rato se van sin atacar", await _hasta(func():
		for a in l:
			ataques[0] += 1 if a.estado == "embestir" else 0
			cerca[0] = minf(cerca[0], a.global_position.distance_to(j.global_position))
		return _todos(l, ["huir"]), 24.0) and ataques[0] == 0)
	_ver("sin acercarse a menos de 7 m (%.1f)" % cerca[0], cerca[0] > 7.0)

	l = _jauria(16.0)
	for a in l:
		a.cambiar("rondar")
	l[0].global_position = j.global_position + Vector3(0, 0.3, -6)
	_ver("si te echas encima, ataca la manada", await _hasta(func(): return _todos(l, ["embestir"]), 1.0))
	j.cuerpo.dios = false
	j.cuerpo.salud = 100.0
	_ver("y muerden", await _hasta(func(): return j.cuerpo.salud < 100.0, 8.0))
	j.cuerpo.dios = true
	var juntos := l.filter(func(a): return l.any(func(b): return b != a and a.global_position.distance_to(b.global_position) < 0.25))
	_ver("sin ponerse unos encima de otros", juntos.is_empty())
	l[1].vida = 5.0
	_ver("el malherido huye", await _hasta(func(): return l[1].estado == "huir", 1.0))

	l = _jauria(16.0)
	l[2].recibir(3.0, false, 1.0)
	_ver("si hieres a uno, atacan todos", _todos(l, ["embestir"]))
	l[1].morir()
	l[2].morir()
	_ver("el que se queda solo huye", await _hasta(func(): return l[0].estado == "huir", 1.0))

	Reloj.hora = 0.0
	l = _jauria(16.0)
	for a in l:
		a.cambiar("rondar")
	_ver("de noche acaban atacando", await _hasta(func(): return _todos(l, ["embestir"]), 12.0))
	var hoguera := Estacion.new()
	hoguera.iniciar("hoguera")
	m.add_child(hoguera)
	hoguera.global_position = j.global_position + Vector3(2, -0.5, 0)
	l = _jauria(16.0)
	for a in l:
		a.cambiar("rondar")
	ataques[0] = 0
	await _hasta(func():
		ataques[0] += l.filter(func(a): return a.estado == "embestir").size()
		return _todos(l, ["huir"]), 24.0)
	_ver("junto a la hoguera no se atreven", ataques[0] == 0 and _todos(l, ["huir"]))
	hoguera.queue_free()

	l = _jauria(70.0)
	l[0]._aullido = 0.1
	_ver("aúlla el jefe y le contestan", await _hasta(func(): return _todos(l, ["aullar"]), 4.0))
	await _hasta(func(): return p.voces.tocadas.get("lobo_aullido", 0) >= 3, 2.0)
	_ver("y se oye", p.voces.tocadas.get("lobo_aullido", 0) >= 3)

	var ficha: Dictionary = f.ficha(l[0])
	f.retirar(l[0])
	f._despertar(ficha)
	_ver("al despertar vuelve a su manada", l[1].manada.size() == 3 and l[1].manada.any(func(a): return is_instance_valid(a) and a.macho))

	# Dónde viven: se prueban muchos sitios del mapa.
	var t = m.terreno
	var hay := {"lobos": 0, "mal": 0}
	for x in range(20, 1010, 14):
		for z in range(20, 1010, 14):
			if f.puede_haber_lobos(Vector3(x, 0, z)):
				hay["lobos"] += 1
				if t.en_desierto(x, z) or t.en_pantano(x, z) or Vector2(x, z).distance_to(Vector2(t.punto_inicial().x, t.punto_inicial().z)) < 150.0:
					hay["mal"] += 1
	_ver("tienen sitio (%d de 5041) y nunca en desierto, pantano ni cerca de la salida" % hay["lobos"], hay["lobos"] > 200 and hay["mal"] == 0)

	print("LOBO: " + ("todo bien" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(1 if _mal else 0)
