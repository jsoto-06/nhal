extends "res://pruebas/construir.gd"
# Las piezas nuevas: una casa de dos pisos con escalera, vigas y tejado, sus muebles y lo que se fabrica al ponerlo.
#   godot --headless --path . res://pruebas/piezas.tscn -- --foto      (con ventana, "--capturas" hace fotos)

const Construccion := preload("res://sistemas/construccion.gd")


class Llano:
	func altura(_x: float, _z: float) -> float:
		return 1.0


# Pone sin jugador, solo con las reglas, en la casilla o borde que diga la clave.
func _regla(l, tipo: String, k: Vector4i, mat := "madera", giro := 0, y := NAN) -> bool:
	for c in l.candidatos(tipo, Construccion.posicion(k, 2.0), Llano.new()):
		if c["key"] == k and (is_nan(y) or absf(c["y"] - y) < 0.01):
			return l.colocar(c, mat, giro)
	return false


func _reglas() -> void:
	var l := Construccion.new()
	_regla(l, "cimiento", Vector4i(0, 0, 0, 0))
	var y0: float = l.piezas[Vector4i(0, 0, 0, 0)]["y"]
	_ver("sin apoyo no hay viga", l.candidatos("viga", Vector3(1, 2, 1), Llano.new()).is_empty())
	_regla(l, "columna", Vector4i(1, 0, 0, 3))
	var n := 0
	while _regla(l, "viga", Vector4i(1 + n, 0, 0, 5)):
		n += 1
	_ver("las vigas salen de la columna y se acaban (%d de madera)" % n, n >= 4 and n <= 8)
	var suelos := 0
	while _regla(l, "suelo", Vector4i(1 + suelos, 1, 0, 0)):
		suelos += 1
	var sin := Construccion.new()
	_regla(sin, "cimiento", Vector4i(0, 0, 0, 0))
	_regla(sin, "columna", Vector4i(1, 0, 0, 3))
	var solos := 0
	while _regla(sin, "suelo", Vector4i(1 + solos, 1, 0, 0)):
		solos += 1
	_ver("con vigas el suelo llega más lejos (%d casillas contra %d)" % [suelos, solos], suelos > solos)
	var antes := l.piezas.size()
	_ver("sin la columna se cae todo lo que colgaba", l.quitar(Vector4i(1, 0, 0, 3)).size() == antes - 1 and l.piezas.size() == 1)

	# Paredes que no aguantan nada encima
	_regla(l, "pared_baja", Vector4i(0, 0, 0, 1))
	_ver("sobre una pared baja no va nada", l.candidatos("techo", Vector3(1.5, 4, 1.5), Llano.new()).is_empty() and l.candidatos("tejado", Vector3(1.5, 4, 1.5), Llano.new()).is_empty())
	_ver("columna sobre columna", _regla(l, "columna", Vector4i(0, 0, 0, 3)) and _regla(l, "columna", Vector4i(0, 1, 0, 3)))

	# Tejado de dos filas: la segunda sigue subiendo
	var t := Construccion.new()
	for x in 4:
		_regla(t, "cimiento", Vector4i(x, 0, 0, 0))
	_regla(t, "pared", Vector4i(0, 0, 0, 2))
	_regla(t, "pared", Vector4i(4, 0, 0, 2))
	_ver("el tejado se apoya en la pared", _regla(t, "tejado", Vector4i(0, 1, 0, 4), "madera", 3) and _regla(t, "tejado", Vector4i(3, 1, 0, 4), "madera", 1))
	_ver("y la fila siguiente sube 1,5 m", _regla(t, "tejado", Vector4i(1, 1, 0, 4), "madera", 3, y0 + 4.5) and _regla(t, "tejado", Vector4i(2, 1, 0, 4), "madera", 1, y0 + 4.5))
	_ver("protege de la lluvia lo de debajo", t.esta_cubierta(Vector4i(0, 0, 0, 2)) and not t.esta_cubierta(Vector4i(0, 1, 0, 4)))
	t.quitar(Vector4i(0, 0, 0, 2))
	_ver("un tejado sin pared se queda colgando del otro, más flojo", not t.piezas.has(Vector4i(0, 1, 0, 4)) or t.piezas[Vector4i(0, 1, 0, 4)]["est"] < 0.6)

	# Nueve muebles por casilla, y se van con el suelo
	var m := Construccion.new()
	_regla(m, "cimiento", Vector4i(0, 0, 0, 0))
	for i in 9:
		_regla(m, "maceta", Vector4i(0, 0, 0, 10 + i))
	_ver("caben nueve muebles por casilla", m.piezas.size() == 10)
	_ver("y caen con ella", m.quitar(Vector4i(0, 0, 0, 0)).size() == 10 and m.piezas.is_empty())

	# Una base grande
	var g := Construccion.new()
	for x in 12:
		for z in 12:
			for lv in 3:
				g.piezas[Vector4i(x, lv, z, 0)] = {"tipo": "suelo" if lv else "cimiento", "material": "piedra", "hp": 200.0, "y": 1.25 + lv * 3.0, "est": 0.0}
				g.piezas[Vector4i(x, lv, z, 1)] = {"tipo": "pared", "material": "piedra", "hp": 200.0, "y": 1.25 + lv * 3.0, "est": 0.0}
	var us := Time.get_ticks_usec()
	g.relajar()
	var ms := (Time.get_ticks_usec() - us) / 1000.0
	us = Time.get_ticks_usec()
	for i in 20:
		g.candidatos("tejado", Vector3(15, 8, 15), Llano.new())
	_ver("con 864 piezas, recalcular %.0f ms y buscar sitio %.1f ms" % [ms, (Time.get_ticks_usec() - us) / 20000.0], ms < 60.0)


# Poner y quitar solo recalculan lo de alrededor: tiene que dar lo mismo que recalcular la obra entera.
func _al_azar() -> void:
	var azar := RandomNumberGenerator.new()
	azar.seed = 5
	var l := Construccion.new()
	var mal_est := 0
	var mal_caen := 0
	var quitadas := 0
	var tipos: Array = Construccion.datos()["piezas"].keys().filter(func(t): return Construccion.clase_de(t) != "objeto")
	for i in 500:
		if azar.randf() < 0.88 or l.piezas.is_empty():
			var t: String = "cimiento" if i < 12 else tipos[azar.randi() % tipos.size()]
			var donde := Vector3(azar.randf() * 15.0, azar.randf() * 9.0, azar.randf() * 15.0)
			var mats := Construccion.materiales_de(t)
			var m: String = mats[azar.randi() % mats.size()]
			for c in l.candidatos(t, donde, Llano.new()):
				if l.colocar(c, m):
					break
		else:
			var k: Vector4i = l.piezas.keys()[azar.randi() % l.piezas.size()]
			var entera := Construccion.new()
			entera.piezas = l.piezas.duplicate(true)
			entera.piezas.erase(k)
			var caen: Array = entera.colapsar().map(func(p): return p["key"])
			var dichas := l.caerian(k)
			var fuera: Array = l.quitar(k).map(func(p): return p["key"])
			quitadas += fuera.size()
			caen.sort()
			dichas.sort()
			fuera = fuera.slice(1)
			fuera.sort()
			mal_caen += int(caen != dichas or caen != fuera or l.piezas.size() != entera.piezas.size())
		var otra := Construccion.new()
		otra.piezas = l.piezas.duplicate(true)
		otra.relajar()
		for k in l.piezas:
			mal_est += int(absf(l.piezas[k]["est"] - otra.piezas[k]["est"]) > 0.00001)
	_ver("500 cambios al azar dan lo mismo que recalcularlo todo (%d piezas, %d caídas)" % [l.piezas.size(), quitadas], mal_est == 0 and mal_caen == 0 and quitadas > 100)


func _ready() -> void:
	_reglas()
	_al_azar()
	await _empezar()
	j.inventario.peso_max = 0.0
	j.inventario.casillas[0] = {"id": "martillo", "n": 1}
	j.seleccion = 0
	j.construir = true
	j.usar_entrada_forzada = true
	for i in 12:
		j.inventario.anadir("madera", 20)
	var b := _sitio() + Vector3(0, 0, 3)
	j.global_position = b + Vector3(1.5, 1.0, -0.5)
	var s := func(x: float, y: float, z: float) -> Vector3: return b + Vector3(x, y, z)
	var pon := func(tipo: String, p2: Vector3, giro := -1) -> bool:
		_elegir(tipo, p2)
		j.giro_pieza = giro
		j.actualizar_fantasma(p2)
		var bien: bool = j.construir_colocar()
		if not bien:
			print("    no entra %s: %s" % [tipo, j.motivo_construir()])
		return bien

	for t in j.PIEZAS:
		j.conocidas["pieza:" + t] = true
	j.conocidas["cofre"] = true
	p.interfaz.panel.abrir_piezas()
	await _foto("menu_1")
	p.interfaz.panel.piezas.botones["cofre"].grab_focus()
	await _foto("menu_2")
	p.interfaz.panel.cerrar()

	# Planta baja de 2 x 3 casillas (el centro de la primera es b)
	var ok := true
	for x in [0.0, 3.0]:
		for z in [0.0, -3.0, -6.0]:
			ok = ok and pon.call("cimiento", s.call(x, 0, z))
	for x in [0.0, 3.0]:
		ok = ok and pon.call("pared", s.call(x, 1.5, -7.5))
		for z in [0.0, -3.0, -6.0]:
			ok = ok and pon.call("pared", s.call(-1.5 if x == 0.0 else 4.5, 1.5, z))
	ok = ok and pon.call("pared_puerta", s.call(3, 1.5, 1.5)) and pon.call("pared_ventana", s.call(0, 1.5, 1.5))
	_ver("planta baja", ok)
	_ver("dos vigas cruzan por dentro", pon.call("viga", s.call(0, 2.6, -4.5), 0) and pon.call("viga", s.call(3, 2.6, -4.5), 0))
	_ver("escalera hacia el fondo, girada", pon.call("escalera", s.call(0, 0, -3), 0) and e.nodos.has(j.candidato["key"]))
	_ver("primer piso, con el hueco de la escalera", [Vector2(0, -6), Vector2(3, -6), Vector2(3, -3), Vector2(3, 0), Vector2(0, 0)].all(func(c): return pon.call("suelo", s.call(c.x, 3, c.y))))

	# Se sube andando
	j.set_physics_process(true)
	j.set_process(true)
	j.global_position = s.call(0, 0.3, 0.3)
	j.velocity = Vector3.ZERO
	j.mirar(0.0, -0.2)
	j.entrada_forzada = Vector2(0, -1)
	var tope: float = b.y
	for i in 240:
		await get_tree().physics_frame
		tope = maxf(tope, j.global_position.y)
		if j.global_position.z < b.z - 5.5:
			break
	j.entrada_forzada = Vector2.ZERO
	_ver("se sube la escalera andando (hasta %.2f m, z %.2f)" % [j.global_position.y - b.y, j.global_position.z - b.z], j.global_position.y - b.y > 2.8 and j.global_position.z < b.z - 4.5)
	j.entrada_forzada = Vector2(0, 1)
	for i in 240:
		await get_tree().physics_frame
		if j.global_position.z > b.z - 0.4:
			break
	j.entrada_forzada = Vector2.ZERO
	_ver("y se baja (%.2f m)" % (j.global_position.y - b.y), j.global_position.y - b.y < 0.5)
	j.set_physics_process(false)
	j.set_process(false)
	j.construir = true

	# Piso de arriba: paredes y tejado a dos aguas (sube hacia el centro, a lo largo de X)
	j.global_position = b + Vector3(1.5, 3.2, -3.0)
	ok = true
	for z in [0.0, -3.0, -6.0]:
		ok = ok and pon.call("pared", s.call(-1.5, 4.5, z)) and pon.call("pared", s.call(4.5, 4.5, z))
	for x in [0.0, 3.0]:
		ok = ok and pon.call("pared", s.call(x, 4.5, -7.5)) and pon.call("pared_ventana", s.call(x, 4.5, 1.5))
	_ver("paredes de arriba", ok)
	await _foto("casa_sin_tejado", b + Vector3(-7, 9, 9), b + Vector3(1.5, 2, -3))
	ok = true
	for z in [0.0, -3.0, -6.0]:
		ok = ok and pon.call("tejado", s.call(0, 6, z), 3) and pon.call("tejado", s.call(3, 6, z), 1)
	_ver("tejado a dos aguas", ok)
	ok = true
	for z in [1.5, -7.5]:
		ok = ok and pon.call("hastial", s.call(0, 7, z)) and j._vuelta() == 2 and pon.call("hastial", s.call(3, 7, z)) and j._vuelta() == 0
	_ver("y sus paredes en pico, que se giran solas", ok)
	_ver("dentro estás a cubierto", e.hay_techo(s.call(3, 3.1, -3)) and e.hay_techo(s.call(0, 0.1, -3)))
	var peor := 1.0
	for k in e.logica.piezas:
		peor = minf(peor, e.logica.piezas[k]["est"])
	_ver("nada queda flojo (lo peor, %d %%)" % int(peor * 100), peor > 0.6)

	# Muebles y vallas
	j.global_position = b + Vector3(1.5, 1.0, 1.0)
	j.inventario.anadir("carbon", 1)
	_ver("muebles", pon.call("banco", s.call(2, 0, -4)) and pon.call("mesa_comer", s.call(3, 0, -3)) and pon.call("estanteria", s.call(4, 0, -4), 0) and pon.call("farol", s.call(4, 0, 1)) and pon.call("maceta", s.call(2, 0, 1)))
	_ver("no se ponen donde está la escalera", not e.logica.candidatos("banco", s.call(0, 0, -3), p.mundo.terreno).any(func(c): return absf(c["centro"].x - b.x) < 1.4 and absf(c["centro"].z - b.z + 3.0) < 1.4))
	j.global_position = b + Vector3(-3, 1.0, -2.0)
	_ver("valla con puerta", pon.call("valla", s.call(-4.5, 0, -3), 1) and pon.call("valla_puerta", s.call(-4.5, 0, 0), 1))
	var cancela = e.nodos[j.candidato["key"]].get_children().filter(func(n): return n.has_method("usar"))[0]
	cancela.usar()
	_ver("la puerta de la valla se abre", cancela.abierta and cancela.choque.disabled)

	# Lo que se fabrica al ponerlo
	var hueco: Vector3 = s.call(6.5, 0, -3)
	j.global_position = b + Vector3(6, 1.0, -1.0)
	j.conocidas.erase("cofre")
	_elegir("cofre", hueco)
	_ver("un cofre sin conocer la receta, no", "receta" in j.motivo_construir())
	j.conocidas["cofre"] = true
	_ver("sin mesa cerca, tampoco", "mesa de trabajo" in j.motivo_construir())
	j.inventario.anadir("mesa_trabajo", 1)
	_ver("la mesa que llevas se pone", pon.call("mesa_trabajo", s.call(6.5, 0, 1)) and j.inventario.contar("mesa_trabajo") == 0 and "mesa" in j.estaciones_cerca())
	j.inventario.anadir("cuerda", 2)
	var madera: int = j.inventario.contar("madera")
	var cofres: int = p.mundo.get_children().filter(func(n): return n is Guardado.Cofre).size()
	_ver("el cofre se fabrica al ponerlo", pon.call("cofre", hueco, 1) and j.inventario.contar("madera") == madera - 8 and j.inventario.contar("cuerda") == 0 and j.inventario.contar("cofre") == 0)
	var nuevos: Array = p.mundo.get_children().filter(func(n): return n is Guardado.Cofre)
	_ver("y aparece girado y donde dices", nuevos.size() == cofres + 1 and absf(nuevos[-1].rotation.y - PI / 2.0) < 0.01 and Vector2(nuevos[-1].position.x - hueco.x, nuevos[-1].position.z - hueco.z).length() < 0.01)
	j.inventario.anadir("cofre", 1)
	j.actualizar_fantasma(hueco)
	_ver("no se pone uno encima de otro", j.motivo_construir() == "Ya hay algo ahí")
	_ver("la vista previa del cofre no se puede abrir", not e._fantasma.is_in_group("interactuables"))
	e.ocultar_fantasma()

	# Fotos y guardado
	j.construir = false
	await _foto("casa_fuera", b + Vector3(-7, 6, 12), b + Vector3(1.5, 2.8, -2))
	await _foto("casa_dentro", b + Vector3(4.1, 2.3, 1.1), b + Vector3(0.6, 0.9, -4))
	Reloj.hora = 22.0
	await _foto("casa_noche", b + Vector3(-1.2, 2.3, -0.2), b + Vector3(3.6, 0.9, -2))
	_ver("la partida se guarda", Guardado.guardar(p.mundo, j))
	var copia: Dictionary = Guardado.leer()["piezas"]
	var otro := Edificio.new()
	add_child(otro)
	otro.iniciar(p.mundo.terreno)
	otro.restaurar(copia, [])
	otro.logica.relajar()
	_ver("y al cargar está la casa entera (%d piezas)" % copia.size(), otro.nodos.size() == e.nodos.size() and otro.logica.colapsar().is_empty())
	print("PIEZAS: " + ("todo bien" if mal == 0 else "FALLAN %d" % mal))
	get_tree().quit(mal)
