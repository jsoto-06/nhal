extends "res://pruebas/construir.gd"
# El derrumbe: los colores que avisan, la caída que se ve y que no queda nada a medias.
#   godot --headless --path . res://pruebas/derrumbe.tscn -- --foto      (con ventana, "--capturas" hace fotos)


func _tenidas(nombre: String) -> int:
	var mat = e._avisos.get(nombre)
	return e.nodos.values().filter(func(n): return n.find_children("*", "MeshInstance3D", true, false).any(func(m): return mat != null and m.material_overlay == mat)).size()


func _ready() -> void:
	await _empezar()
	j.inventario.peso_max = 0.0
	j.inventario.casillas[0] = {"id": "martillo", "n": 1}
	j.seleccion = 0
	for i in 12:
		j.inventario.anadir("madera", 20)
	j.construir = true
	j.material_actual = "madera"
	var b := _sitio()
	j.global_position = b + Vector3(0, 1.0, 6.0)

	# Una caseta con un techo que se alarga en el aire.
	_ver("cimiento", _poner("cimiento", b))
	for d in [Vector3(1.5, 1.3, 0), Vector3(-1.5, 1.3, 0), Vector3(0, 1.3, -1.5)]:
		_ver("pared", _poner("pared", b + d))
	_ver("techo", _poner("techo", b + Vector3(0, 2.6, 0)))
	var vuelo := 0
	for i in range(1, 6):
		j.global_position = b + Vector3(3.0 * i, 1.0, 4.0)
		vuelo += int(_poner("suelo", b + Vector3(3.0 * i, 2.6, 0)))
	_ver("un voladizo tiene un límite", vuelo > 0 and vuelo < 5)
	_poner("pared", b + Vector3(4.5, 3.9, 0))
	j.global_position = b + Vector3(0, 1.0, 6.0)
	j.actualizar_fantasma(b + Vector3(0, 30, 0))
	_ver("lo flojo se avisa en amarillo y lo que está al límite en rojo", _tenidas("amarillo") > 0 and _tenidas("rojo") > 0)
	await _foto("flojo", b + Vector3(11, 6.5, 10), b + Vector3(3, 1.5, 0))

	# Mirar una pieza dice qué se vendría abajo
	var antes: int = e.logica.piezas.size()
	var k: Vector4i = e.pieza_cerca(b, 0.8)
	j.actualizar_fantasma(b)
	_ver("al mirar el cimiento se avisa de lo que cae", "caen %d piezas más" % (antes - 1) in j.texto_construccion() and _tenidas("rojo") == antes - 1)
	_ver("sin tocar nada", e.logica.piezas.size() == antes and e.logica.piezas.has(k))
	await _foto("aviso", b + Vector3(9, 5.5, 10), b + Vector3(3, 1.5, 0))
	var pared: Vector4i = e.pieza_cerca(b + Vector3(0, 1.3, -1.5), 0.8)
	_ver("una pared que no sostiene sola no asusta", e.avisar(pared) == 0)
	j.construir = false
	for i in 3:
		await get_tree().process_frame
	e.quitar_avisos()
	_ver("al dejar de construir se quitan los colores", _tenidas("amarillo") + _tenidas("rojo") + _tenidas("claro") == 0)

	# Se viene abajo, con un cofre encima del techo
	var arriba := b + Vector3(0, 3.0, 0)
	var cofre = p.mundo.colocar("cofre", arriba)
	_ver("un cofre encima del techo", cofre != null and absf(cofre.position.y - arriba.y) < 0.3)
	cofre.inventario.anadir("piedra", 3)
	var madera: int = j.inventario.contar("madera")
	var formas: Array = e.nodos.values()
	var alturas := formas.map(func(n): return n.global_position.y)
	j.construir_demoler(b)
	_ver("al quitar el cimiento no queda ninguna pieza en el juego", e.logica.piezas.is_empty() and e.nodos.is_empty())
	_ver("pero se ven caer", e.derrumbe.cayendo == antes)
	_ver("y ya no chocan", formas.all(func(n): return n.find_children("*", "CollisionObject3D", true, false).all(func(c): return c.collision_layer == 0)))
	_ver("el cofre baja al suelo con lo que tenía dentro", absf(cofre.position.y - p.mundo.terreno.altura(cofre.position.x, cofre.position.z)) < 0.05 and cofre.inventario.contar("piedra") == 3)
	_ver("se recuperan los materiales", j.inventario.contar("madera") > madera)
	_ver("se guarda sin ellas", Guardado.guardar(p.mundo, j) and Guardado.leer()["piezas"].is_empty())
	await get_tree().create_timer(0.55).timeout
	await _foto("derrumbe", b + Vector3(9, 5.5, 10), b + Vector3(3, 1.0, 0))
	await get_tree().create_timer(0.7).timeout
	_ver("han bajado", range(formas.size()).all(func(i): return is_instance_valid(formas[i]) and formas[i].global_position.y <= alturas[i] + 0.3) and formas.filter(func(n): return n.global_position.y > b.y + 1.2).is_empty())
	await _foto("escombros", b + Vector3(9, 5.5, 10), b + Vector3(3, 0.5, 0))
	_ver("se puede volver a construir encima en seguida", _poner("cimiento", b))
	await get_tree().create_timer(4.0).timeout
	_ver("los restos desaparecen", e.derrumbe.cayendo == 0 and e.derrumbe._polvos == 0 and e.derrumbe.get_children().filter(func(n): return not n is AudioStreamPlayer3D).is_empty())
	_ver("quitar una suelta solo levanta polvo", e.quitar(e.pieza_cerca(b, 0.8)).size() == 1 and e.derrumbe.cayendo == 0 and e.derrumbe._polvos == 1)

	# Una base enorme: ni el aviso ni la caída pueden dar tirones
	for x in 12:
		for z in 12:
			var y: float = b.y
			for q in [[0, "cimiento", 0], [1, "pared", 0], [2, "pared", 0], [0, "techo", 1]]:
				var c := Vector4i(x + 100, q[2], z + 100, q[0])
				e.logica.piezas[c] = {"tipo": q[1], "material": "madera", "hp": 100.0, "est": 1.0, "y": y + 2.6 * q[2]}
				e._crear(c)
	e.logica.relajar()
	var t := Time.get_ticks_usec()
	e.avisar(Vector4i(105, 0, 105, 0))
	var primero := (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	for i in 100:
		e.avisar(Vector4i(105, 0, 105, 0))
	var quieto := (Time.get_ticks_usec() - t) / 100000.0
	print("  %d piezas: cambiar de pieza mirada %.1f ms, seguir mirándola %.3f ms" % [e.logica.piezas.size(), primero, quieto])
	_ver("seguir mirando no cuesta", quieto < 0.1)
	var todas: Array = e.logica.piezas.keys().map(func(c): return {"key": c, "material": "madera"})
	e.logica.piezas.clear()
	t = Time.get_ticks_usec()
	e.derrumbar(todas)
	print("  derrumbar %d a la vez: %.1f ms" % [todas.size(), (Time.get_ticks_usec() - t) / 1000.0])
	_ver("como mucho 60 cayendo a la vez", e.derrumbe.cayendo == 60 and e.nodos.is_empty())
	print("DERRUMBE: " + ("todo bien" if mal == 0 else "FALLAN %d" % mal))
	get_tree().quit(mal)
