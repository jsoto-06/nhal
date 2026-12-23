extends Node
# Los animales salvajes siguen en su sitio al alejarte y volver, se guardan, y ninguno nace a la vista.
# Se ejecuta con:  godot --headless --path . res://pruebas/fauna.tscn -- --foto

const Guardado := preload("res://nucleo/guardado.gd")
var _mal := 0
var p
var m
var f
var j


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


func _ir(a: Vector3) -> void:
	j.global_position = a + Vector3.UP
	j.velocity = Vector3.ZERO
	m.generar_sincrono(a, 1)
	var fin := Time.get_ticks_msec() + 20000
	await get_tree().create_timer(1.0).timeout
	while m.hay_trabajo_pendiente() and Time.get_ticks_msec() < fin:
		await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout


func _tierra(x: float, z: float) -> Vector3:
	return Vector3(x, m.terreno.altura(x, z), z)


func _solos() -> Array:
	return f.animales.filter(f.es_salvaje)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	p.interfaz.dialogo.cerrar()
	j = p.jugador
	m = p.mundo
	f = m.fauna
	j.cuerpo.dios = true
	var casa: Vector3 = m.terreno.punto_inicial()

	# Nacen donde nadie mira.
	for a in _solos():
		f.retirar(a)
	f._plazo = 1e9  # aquí se puebla a mano
	var vistos := 0
	var nacidos := 0
	for i in 40:
		j.mirar(i * 0.7, 0.0)
		var antes: Array = f.animales.duplicate()
		f._poblar(j.global_position)
		for a in f.animales:
			if not a in antes:
				nacidos += 1
				var hacia: Vector3 = a.global_position - j.global_position
				hacia.y = 0.0
				# Una manada ocupa unos metros: se deja un poco de margen.
				if hacia.length() < 38.0 or hacia.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP, j.mirada().x)) > 0.45:
					vistos += 1
	_ver("nacen animales (%d) y ninguno delante de ti" % nacidos, nacidos > 5 and vistos == 0)

	# A 200 m, a la vista, antes se borraban.
	for a in _solos():
		f.retirar(a)
	var norte := _tierra(casa.x, casa.z - 60.0)
	var grupo: Array = f.crear_manada(norte)
	grupo[0].vida = 7.0
	grupo[1].confianza = 2
	var manso = f.crear("troton", norte + Vector3(8, 0, 0))
	manso.domesticar()
	manso.sigue = false
	await _ir(_tierra(casa.x, casa.z - 60.0 - 200.0))
	_ver("a 200 m siguen ahí", grupo.all(func(a): return is_instance_valid(a) and not a.is_queued_for_deletion()))

	# Muy lejos: se duermen al descargarse su suelo, y no antes.
	await _ir(_tierra(casa.x, casa.z - 60.0 - 550.0))
	_ver("muy lejos se duermen los cuatro", f.dormidos.size() == 4 and _solos().is_empty())
	_ver("el domado no se duerme", is_instance_valid(manso) and manso in f.animales)

	# Guardar y cargar con ellos dormidos.
	var datos = bytes_to_var(var_to_bytes(Guardado._recoger(m, j)))
	_ver("dormidos, se guardan", datos["salvajes"].size() == 4 and datos["animales"].size() == 1)

	# Volver.
	await _ir(norte + Vector3(0, 0, 60))
	var otra: Array = _solos()
	_ver("al volver están los cuatro", otra.size() == 4 and f.dormidos.is_empty())
	_ver("en su sitio", otra.all(func(a): return a.global_position.distance_to(norte) < 40.0))
	_ver("con su herida y su confianza", otra.any(func(a): return a.macho and a.vida == 7.0) and otra.any(func(a): return a.confianza == 2))
	_ver("y siguen siendo una manada", otra.all(func(a): return a.manada.size() == 4))
	_ver("despiertos también se guardan", Guardado._recoger(m, j)["salvajes"].size() == 4)

	# Reglas del olvido.
	for a in otra:
		f.retirar(a)
	var lejos := Vector3(casa.x, 5, casa.z - 700.0)
	var ficha := {"especie": "rastrillo", "macho": false, "pos": lejos, "giro": 0.0, "vida": 5.0, "confianza": 0, "hogar": lejos, "grupo": 0, "queda": 0.1}
	var amiga := ficha.duplicate()
	amiga["confianza"] = 1
	f.poner_dormidos([ficha, amiga])
	f._turnos([j.global_position], 1.0)
	_ver("tras días sin nadie se va el salvaje, no el que comió de tu mano", f.dormidos.size() == 1 and f.dormidos[0]["confianza"] == 1)

	print("FAUNA: " + ("todo bien" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(1 if _mal else 0)
