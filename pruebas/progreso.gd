extends "res://pruebas/construir.gd"
# Descubrir piezas, los martillos y materiales mejores, cambiar lo puesto, repararlo y recogerlo todo.
#   godot --headless --path . res://pruebas/progreso.tscn -- --foto      (con ventana, "--capturas" hace fotos)

const Construccion := preload("res://sistemas/construccion.gd")


func _mano(id: String) -> void:
	j.inventario.casillas[0] = {"id": id, "n": 1}
	j.inventario.cambiado.emit()


func _ready() -> void:
	await _empezar()
	var inv = j.inventario
	inv.peso_max = 0.0
	j.seleccion = 0
	j.conocidas.clear()
	_mano("martillo")
	j.construir = true
	var panel = p.interfaz.panel

	# Descubrir
	j.descubrir()
	_ver("las ocho piezas de siempre se conocen desde el principio", ["cimiento", "suelo", "pared", "pared_puerta", "pared_ventana", "techo", "columna", "valla"].all(func(t): return Construccion.conocida(t, j.conocidas)))
	_ver("las demás, no", not Construccion.conocida("escalera", j.conocidas) and not Construccion.conocida("tejado", j.conocidas))
	var vistas := {}
	for i in j.PIEZAS.size() * 2:
		j._pasar_pieza(1)
		vistas[j.tipo_actual()] = true
	_ver("la rueda se salta las que no conoces", not vistas.has("viga") and vistas.has("valla") and vistas.has("cofre"))
	panel.abrir_piezas()
	panel.piezas.botones["viga"].pressed.emit()
	_ver("en el menú tampoco se pueden elegir", panel.piezas.visible and j.tipo_actual() != "viga" and "Por descubrir" in panel.piezas.botones["viga"].text)
	await _foto("descubrir")
	panel.cerrar()
	inv.anadir("madera", 20)
	j.descubrir()
	_ver("la madera descubre la escalera", Construccion.conocida("escalera", j.conocidas) and not Construccion.conocida("viga", j.conocidas))
	inv.anadir("cuerda", 1)
	j.descubrir()
	_ver("la cuerda, la viga y el tejado", Construccion.conocida("viga", j.conocidas) and Construccion.conocida("tejado", j.conocidas))
	for id in ["madera", "piedra", "hierro", "aleacion"]:
		for i in 3:
			inv.anadir(id, 20)
	inv.anadir("vidrio", 10)
	inv.anadir("cristal", 5)
	inv.anadir("carbon", 5)
	j.descubrir()
	_ver("al final se descubren todas", Construccion.nuevas(j.conocidas, inv).is_empty() and j.PIEZAS.all(func(t): return Construccion.conocida(t, j.conocidas)))

	# Martillos y materiales
	var b := _sitio()
	j.global_position = b + Vector3(0, 1.0, 5.0)
	j.material_actual = "hierro"
	_elegir("cimiento", b)
	_ver("con el martillo de piedra no se trabaja el hierro", "martillo de hierro" in j.motivo_construir() and not j.construir_colocar())
	_mano("martillo_hierro")
	_ver("con el de hierro sí", j.tiene_martillo() and _poner("cimiento", b) and inv.contar("hierro") == 56)
	j.material_actual = "tejedor"
	_ver("pero no la aleación", "martillo tejedor" in j.motivo_construir())
	_mano("martillo_tejedor")
	_ver("con el tejedor, todo", _poner("cimiento", b + Vector3(3, 0, 0)))
	j.material_actual = "piedra"
	_elegir("viga", b)
	_ver("una viga no se hace de piedra", "Solo se hace de madera o hierro" in j.motivo_construir())
	j.material_actual = "hierro"
	var vidrio: int = inv.contar("vidrio")
	_ver("la pared de vidrio gasta hierro y vidrio", _poner("pared_cristal", b + Vector3(0, 1.3, 1.5)) and inv.contar("vidrio") == vidrio - 2 and inv.contar("hierro") == 53)
	j.material_actual = "tejedor"
	_ver("la luz tejedora se pone", _poner("luz_tejedora", b + Vector3(1, 0, -1)))
	_ver("y otras paredes", _poner("pared", b + Vector3(3, 1.3, -1.5)) and _poner("pared", b + Vector3(4.5, 1.3, 0)))
	j.material_actual = "madera"
	_ver("con el martillo bueno también vale la madera", _poner("pared", b + Vector3(0, 1.3, -1.5)))
	j.material_actual = "piedra"
	_ver("y la piedra", _poner("pared", b + Vector3(-1.5, 1.3, 0)))

	# Cambiar una pieza puesta
	var donde := b + Vector3(0, 1.3, -1.5)
	var k: Vector4i = e.pieza_cerca(donde, 2.2)
	var madera: int = inv.contar("madera")
	_elegir("pared_ventana", donde)
	_ver("K cambia una pared por una ventana, sin perder nada", j.construir_cambiar(donde) and e.logica.piezas[k]["tipo"] == "pared_ventana" and e.logica.piezas[k]["material"] == "madera" and inv.contar("madera") == madera)
	_elegir("pared_puerta", donde)
	j.construir_cambiar(donde)
	_ver("y otra vez K, si es la misma, la gira", j.construir_cambiar(donde) and e.logica.piezas[k].get("giro") == 2 and cos(e.nodos[k].rotation.y) < -0.99)
	_elegir("pared_cristal", donde)
	_ver("de madera no hay pared de vidrio", not j.construir_cambiar(donde) and e.logica.piezas[k]["tipo"] == "pared_puerta")
	_elegir("pared_baja", donde)
	_ver("ni se cambia por algo que no aguanta igual", not j.construir_cambiar(donde))
	var cristal := b + Vector3(0, 1.3, 1.5)
	vidrio = inv.contar("vidrio")
	_elegir("pared", cristal)
	_ver("al quitar el vidrio se recupera", j.construir_cambiar(cristal) and inv.contar("vidrio") == vidrio + 2)
	inv.quitar("vidrio", inv.contar("vidrio"))
	_elegir("pared_cristal", cristal)
	_ver("y sin vidrio no se vuelve a poner", not j.construir_cambiar(cristal))
	inv.anadir("vidrio", 10)
	j.construir_cambiar(cristal)

	# Mejorar y reparar
	j.material_actual = "hierro"
	_mano("martillo")
	_ver("mejorar a hierro pide su martillo", not j.construir_mejorar(donde))
	_mano("martillo_tejedor")
	var hierro: int = inv.contar("hierro")
	_ver("U la pasa de madera a hierro", j.construir_mejorar(donde) and e.logica.piezas[k]["material"] == "hierro" and inv.contar("hierro") == hierro - 3 and inv.contar("madera") == madera + 3)
	e.logica.piezas[k]["hp"] = 100.0
	j.actualizar_fantasma(donde)
	_ver("se ve cómo está lo que miras", "Miras: pared con puerta de hierro · vida 29 %" in j.texto_construccion())
	_ver("R la repara", j.construir_reparar(donde) and e.logica.piezas[k]["hp"] == 350.0)
	await _foto("materiales", b + Vector3(7, 4.5, 7), b + Vector3(1.5, 1, 0))

	# Recuperar los materiales
	vidrio = inv.contar("vidrio")
	hierro = inv.contar("hierro")
	j.construir_demoler(cristal)
	_ver("derribar devuelve también el vidrio", inv.contar("vidrio") == vidrio + 2 and inv.contar("hierro") == hierro + 3)
	for id in ["cofre", "cama", "mesa_trabajo", "hoguera"]:
		inv.anadir(id, 1)
	j.global_position = b + Vector3(0, 1.0, 6.0)
	var sitios := {"cofre": Vector3(-3, 0, 4), "cama": Vector3(0, 0, 4), "mesa_trabajo": Vector3(3, 0, 4), "hoguera": Vector3(-3, 0, 7)}
	_ver("se ponen cofre, cama, mesa y hoguera", sitios.keys().all(func(id): return _poner(id, b + sitios[id])))
	var cofre = p.mundo.objeto_en(e_suelo(b + sitios["cofre"]))
	cofre.inventario.anadir("piedra", 1)
	j.construir_demoler(cofre.position)
	_ver("un cofre con cosas no se recoge", inv.contar("cofre") == 0 and not cofre.is_queued_for_deletion())
	cofre.inventario.quitar("piedra", 1)
	for id in sitios:
		j.construir_demoler(e_suelo(b + sitios[id]) + Vector3(0, 0.3, 0))
	_ver("vacío sí, y los demás también", sitios.keys().all(func(id): return inv.contar(id) == 1))
	var piezas: int = e.logica.piezas.size()
	j.construir_demoler(p.mundo.cofre_inicial.position)
	_ver("la caja del principio no se toca", not p.mundo.cofre_inicial.is_queued_for_deletion() and e.logica.piezas.size() == piezas)

	# Lo descubierto se guarda
	_ver("se guarda", Guardado.guardar(p.mundo, j))
	var d := Guardado.leer()
	_ver("con lo descubierto y los materiales nuevos", d["jugador"]["conocidas"].has("pieza:viga") and d["piezas"][k]["material"] == "hierro")
	print("PROGRESO: " + ("todo bien" if mal == 0 else "FALLAN %d" % mal))
	get_tree().quit(mal)


func e_suelo(q: Vector3) -> Vector3:
	return Vector3(q.x, e.altura_apoyo(q), q.z)
