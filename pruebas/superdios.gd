extends "res://pruebas/construir.gd"
# Construir con Superdios: todo gratis, la mochila no se toca, la estabilidad sigue y al quitarlo todo vuelve a costar.
#   godot --headless --path . res://pruebas/superdios.tscn -- --foto      (con ventana, "--capturas" hace fotos)

const Construccion := preload("res://sistemas/construccion.gd")


func _ready() -> void:
	await _empezar()
	var inv = j.inventario
	for i in inv.casillas.size():
		inv.casillas[i] = null
	inv.anadir("madera", 2)
	inv.anadir("cofre", 1)
	j.conocidas.clear()
	j.seleccion = 5  # nada en la mano
	var mochila := str(inv.casillas)
	var recetas := str(j.conocidas)
	var igual := func() -> bool: return str(inv.casillas) == mochila and str(j.conocidas) == recetas
	var b := _sitio()
	j.global_position = b + Vector3(0, 1.0, 5.0)

	j.alternar_construir()
	_ver("sin Superdios y sin martillo no se construye", not j.construir)
	j.cuerpo.dios = true
	j.alternar_construir()
	_ver("con Superdios se construye con las manos vacías", j.construir)

	# El menú
	var panel = p.interfaz.panel
	panel.abrir_piezas()
	_ver("en el menú todo está descubierto y es gratis", panel.piezas.botones.values().all(func(x): return "Gratis" in x.text))
	await _foto("superdios_menu")
	panel.piezas.botones["pared_cristal"].pressed.emit()
	_ver("y se puede elegir cualquiera", j.tipo_actual() == "pared_cristal")
	panel.cerrar()

	# Todas las piezas, de todos sus materiales
	var mal_puestas := []
	for tipo in j.PIEZAS:
		for mat in j.MATERIALES if Construccion.clase_de(tipo) == "objeto" else Construccion.materiales_de(tipo):
			j.material_actual = mat
			if j.motivo_pieza(tipo, mat) != "" or j.falta_de(Construccion.precio(tipo, mat)) != "":
				mal_puestas.append([tipo, mat])
	_ver("se puede usar cualquier pieza de cualquier material suyo %s" % [mal_puestas], mal_puestas.is_empty())
	j.material_actual = "tejedor"
	_ver("se pone un cimiento de aleación", _poner("cimiento", b))
	_ver("dice que es gratis", "(gratis)" in j.texto_construccion())
	_ver("y paredes", _poner("pared_cristal", b + Vector3(0, 1.3, 1.5)) and _poner("pared_puerta", b + Vector3(0, 1.3, -1.5)) and _poner("pared", b + Vector3(1.5, 1.3, 0)))
	_ver("y un techo", _poner("techo", b + Vector3(0, 2.6, 0)))
	_ver("y una luz", _poner("luz_tejedora", b + Vector3(-1, 0, 1)))
	for id in ["mesa_trabajo", "cama", "hoguera", "cofre"]:
		_ver("y " + id, _poner(id, b + {"mesa_trabajo": Vector3(-4, 0, 1), "cama": Vector3(-4, 0, 4), "hoguera": Vector3(4, 0, 5), "cofre": Vector3(5, 0, 2)}[id]))
	_ver("la mochila sigue exactamente igual", igual.call())
	await _foto("superdios", b + Vector3(8, 5, 9), b + Vector3(0, 1, 0))

	# La estabilidad sigue mandando
	j.material_actual = "madera"
	var vuelo := 0
	var por_que := ""
	for i in range(1, 8):
		j.global_position = b + Vector3(3.0 * i, 1.0, 4.0)
		if _poner("suelo", b + Vector3(3.0 * i, 2.6, 0)):
			vuelo += 1
		elif por_que == "":
			por_que = j.motivo_construir()
	_ver("un voladizo de madera sigue teniendo un límite (%d)" % vuelo, vuelo > 0 and vuelo < 6 and "No se sostendría" in por_que)
	j.global_position = b + Vector3(0, 1.0, 5.0)

	# Cambiar, mejorar, reparar y quitar tampoco tocan la mochila
	var k: Vector4i = e.pieza_cerca(b + Vector3(1.5, 1.3, 0), 1.0)
	_elegir("pared_ventana", b)
	_ver("cambiar es gratis", j.construir_cambiar(b + Vector3(1.5, 1.3, 0)) and e.logica.piezas[k]["tipo"] == "pared_ventana")
	e.logica.piezas[k]["hp"] = 10.0
	_ver("reparar también", j.construir_reparar(b + Vector3(1.5, 1.3, 0)) and e.logica.piezas[k]["hp"] == 600.0)
	var suelo: Vector4i = e.pieza_cerca(b + Vector3(3, 2.6, 0), 1.0)
	j.material_actual = "tejedor"
	_ver("mejorar también", j.construir_mejorar(b + Vector3(3, 2.6, 0)) and e.logica.piezas[suelo]["material"] == "tejedor")
	var cofre := b + Vector3(5, 0, 2)
	cofre.y = e.altura_apoyo(cofre)
	var hay = p.mundo.objeto_en(cofre)
	j.construir_demoler(cofre)
	_ver("quitar un cofre no lo mete en la mochila", hay != null and hay.is_queued_for_deletion())
	var piezas: int = e.logica.piezas.size()
	_ver("derribar no da materiales, y lo de encima se cae", j.construir_demoler(b).size() > 5 and e.logica.piezas.size() < piezas)
	_ver("la mochila y las recetas siguen exactamente igual", igual.call())

	# Al quitarlo
	_poner("cimiento", b)
	j.cuerpo.dios = false
	_elegir("cimiento", b + Vector3(3, 0, 0))
	_ver("sin Superdios la aleación vuelve a pedir su martillo", "martillo tejedor" in j.motivo_construir() and not j.construir_colocar())
	j.material_actual = "madera"
	_ver("y la madera, madera", "Faltan 2 de madera" in j.motivo_construir())
	_elegir("viga", b)
	_ver("lo no descubierto vuelve a estarlo", "La descubrirás" in j.motivo_construir())
	j.set_physics_process(true)
	for i in 3:
		await get_tree().physics_frame
	_ver("y sin martillo se sale de construir", not j.construir)
	j.set_physics_process(false)
	_ver("lo construido se queda y se guarda", e.logica.piezas.size() == 1 and Guardado.guardar(p.mundo, j) and Guardado.leer()["piezas"].size() == 1)
	_ver("al final la mochila está como al principio", igual.call())
	j.cuerpo.dios = true
	j.invitado = true
	_ver("un invitado nunca construye gratis", not j.construye_gratis())
	j.invitado = false
	print("SUPERDIOS: " + ("todo bien" if mal == 0 else "FALLAN %d" % mal))
	get_tree().quit(mal)
