extends Node
# El truco "superdios": solo junto a la nave, se pone y se quita, y con él puesto nada te hace daño.
# y tienes de todo sin fin y un martillo en llamas que pone y rompe lo que sea.
# Se ejecuta con:  godot --headless --path . res://pruebas/truco.tscn -- --foto      (con ventana, "--capturas" prueba los clics y hace fotos)

const Inventario := preload("res://sistemas/inventario.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Recetas := preload("res://sistemas/recetas.gd")
const Construccion := preload("res://sistemas/construccion.gd")

var _mal := 0


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


func _escribir(texto: String) -> void:
	for letra in texto:
		var e := InputEventKey.new()
		e.keycode = OS.find_keycode_from_string(letra.to_upper())
		e.physical_keycode = e.keycode
		e.pressed = true
		Input.parse_input_event(e)
		await get_tree().process_frame
		var suelta: InputEventKey = e.duplicate()
		suelta.pressed = false
		Input.parse_input_event(suelta)
		await get_tree().process_frame


func _foto(nombre: String, desde := Vector3.INF, hacia := Vector3.ZERO) -> void:
	if not "--capturas" in OS.get_cmdline_user_args():
		return
	var cam := Camera3D.new()
	add_child(cam)
	if desde != Vector3.INF:
		cam.look_at_from_position(desde, hacia)
		cam.make_current()
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://capturas/%s.png" % nombre)
	cam.free()


func _clic(j, boton: int) -> void:
	var c := InputEventMouseButton.new()
	c.button_index = boton
	c.pressed = true
	j._unhandled_input(c)


# Todo sin fin: se saca de «Todo», no se gasta, no pesa y no descubre recetas.
func _todo_sin_fin(p, j) -> void:
	var panel = p.interfaz.panel
	var recetas := str(j.conocidas)
	panel.abrir()
	var r = panel._reserva
	_ver("la mochila enseña «Todo», con cada cosa del juego", panel._pestana == 2 and r != null and Objetos.ids().all(func(id): return r.casillas.any(func(c): return c != null and c["id"] == id)))
	await _foto("truco_todo")
	var antes := str(r.casillas)
	var ropa: int = r.casillas.find_custom(func(c): return c != null and c["id"] == "coraza_tejedora")
	j.vestir(r, ropa)
	var hierro: int = r.casillas.find_custom(func(c): return c != null and c["id"] == "hierro")
	Inventario.trasladar(r, hierro, j.inventario)
	Inventario.mover(r, r.casillas.find_custom(func(c): return c != null and c["id"] == "lanza_tejedora"), j.inventario, j.inventario.casillas.find(null))
	_ver("lo que sacas te lo quedas y sigue estando", "coraza_tejedora" in j.puestas() and str(r.casillas) == antes and j.inventario.casillas.any(func(c): return c != null and c["id"] == "hierro" and c["n"] == 20))
	var sitio: int = j.inventario.casillas.find_custom(func(c): return c != null and c["id"] == "hierro")
	Inventario.trasladar(j.inventario, sitio, r)
	_ver("lo que dejas dentro desaparece", j.inventario.casillas[sitio] == null and str(r.casillas) == antes)
	Inventario.trasladar(r, hierro, j.inventario)
	_ver("nada se gasta", j.inventario.quitar("hierro", 500) and j.inventario.casillas[sitio]["n"] == 20 and j.fabricar("cuerda"))
	j.seleccion = j.inventario.casillas.find_custom(func(c): return c != null and c["id"] == "lanza_tejedora")
	j._desgastar("")
	_ver("ni se desgasta", j.inventario.casillas[j.seleccion]["d"] == Objetos.durabilidad("lanza_tejedora"))
	_ver("pero no te da por descubierto lo que no has encontrado", str(j.conocidas) == recetas)
	# Nada pide materiales, mesa, hoguera ni martillo
	var piden := Recetas.todas().keys().filter(func(id): return Recetas.motivo(id, j.inventario, []) != "")
	for tipo in j.PIEZAS:
		if j.motivo_objeto(tipo) != "" if Construccion.clase_de(tipo) == "objeto" else Construccion.materiales_de(tipo).any(func(m): return j.motivo_pieza(tipo, m) != "" or j.falta_de(Construccion.precio(tipo, m)) != ""):
			piden.append(tipo)
	_ver("ninguna receta ni pieza pide nada %s" % [piden], piden.is_empty())
	panel._ver_pestana(0)
	await get_tree().process_frame
	var filas: Array = panel._lista_fab.get_children().filter(func(b): return not b.is_queued_for_deletion())
	_ver("en Fabricar salen todas, encendidas y gratis", filas.size() == Recetas.todas().size() and filas.all(func(b): return not b.disabled and "Gratis" in b.text and not "altan" in b.text and not "ecesitas" in b.text))
	await _foto("truco_fabricar")
	panel._ver_pestana(2)
	panel.cerrar()


func _tecla(j, codigo: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = codigo
	e.keycode = codigo
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	var mano: Node3D = j._modelo.get_node_or_null("herramienta")
	if mano and j.en_mano().ends_with("_llamas"):
		var donde := mano.global_position
		await _foto("truco_" + j.en_mano(), donde + j._modelo.global_basis.x.normalized() * 1.5 - j._modelo.global_basis.z.normalized() * 0.4 + Vector3(0, 0.75, 0), donde + Vector3(0, 0.55, 0))


func _pico_y_hacha(p, j) -> void:
	var m = p.mundo
	await _tecla(j, KEY_F6)
	_ver("F6 saca el pico", j.en_mano() == "pico_llamas" and not j.construir and j._modelo.get_meta("herramienta") == "pico_llamas")
	for tipo in [4, 9]:  # roca y hierro
		for t in m.trozos.values():
			var hay := range(0, t.recolectables.size(), 9).filter(func(b): return int(t.recolectables[b]) == tipo and not m.retirados.has(Vector3i(t.cx, t.cz, b / 9)))
			if hay.is_empty():
				continue
			var k: int = hay[0]
			var pie := Vector3(t.recolectables[k + 1], t.recolectables[k + 2], t.recolectables[k + 3])
			j.golpe_de_dios(pie + Vector3(3, 0.4, 0), pie + Vector3(-0.2, 0.2, 0))
			_ver("un golpe saca lo de tipo %d" % tipo, m.retirados.has(Vector3i(t.cx, t.cz, k / 9)))
			break
	var antes: int = m.terreno.cambios.size()
	var aqui: Vector3 = j.global_position
	for i in 30:  # hasta dar con un sitio en cuesta y sin estorbos
		j.global_position = aqui + Vector3(i * 4 - 60, 0, 25)
		j.global_position.y = m.terreno.altura(j.global_position.x, j.global_position.z) + 0.2
		j._nivel_t = -100.0
		j.golpe_de_dios(j.global_position + Vector3(0, 60, 0), j.global_position + Vector3(0, 61, 0))
		if m.terreno.cambios.size() > antes:
			break
	_ver("y si no hay roca, allana el suelo", m.terreno.cambios.size() > antes)
	j.global_position = aqui
	await _tecla(j, KEY_F7)
	_ver("F7 saca el hacha", j.en_mano() == "hacha_llamas")
	for especie in ["rastrillo", "lobo", "tigre"]:
		var a = m.fauna.crear(especie, j.global_position + j._frente() * 3.0)
		j.golpe_de_dios(j.global_position + Vector3(0, 60, 0), j.global_position + Vector3(0, 61, 0))
		_ver("un solo golpe mata a: " + especie, not a in m.fauna.animales)
	if "--capturas" in OS.get_cmdline_user_args():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var a = m.fauna.crear("lobo", j.global_position + j._frente() * 3.0)
		_clic(j, MOUSE_BUTTON_LEFT)
		_ver("y con el clic también", not a in m.fauna.animales)
	for jefe in [m.fauna.guardian, m.fauna.ahogado, m.fauna.gorm, m.fauna.espejismo, m.fauna.hiemal, m.fauna.coro]:
		var cual: String = jefe.especie
		jefe.global_position = j.global_position + j._frente() * 4.0
		jefe.estado = "aviso"  # así a Gorm la roca lo protege de todo lo demás
		jefe.visible = true
		j.golpe_de_dios(j.global_position + Vector3(0, 60, 0), j.global_position + Vector3(0, 61, 0))
		_ver("y a un jefe: " + cual, m.fauna.get(cual + "_vencido"))
		m.fauna.set(cual + "_vencido", false)
	await _tecla(j, KEY_F7)
	_ver("otra vez F7 la guarda", j.en_mano() == j._id_en_mano())
	await _tecla(j, KEY_F5)
	_ver("F5 saca el martillo", j.martillo_llamas())
	await _tecla(j, KEY_F6)
	_ver("y al pasar al pico se deja de construir", not j.construir and j.en_mano() == "pico_llamas")
	await _tecla(j, KEY_F5)


func _martillo(p, j) -> void:
	var m = p.mundo
	_ver("sale el martillo en llamas", j.martillo_llamas() and j.en_mano() == "martillo_llamas")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ver("y se ve en la mano", j._modelo.get_meta("herramienta", "") == "martillo_llamas")
	await _foto("truco_martillo")
	var mano: Vector3 = j._modelo.get_node("herramienta").global_position
	await _foto("truco_llamas", mano + (mano - j.global_position) * Vector3(1.5, 0, 1.5) - j._modelo.global_basis.z * 1.6 + Vector3(0, 0.6, 0), mano + Vector3(0, 0.3, 0))
	# Un árbol y una roca del mundo, de un golpe
	for tipo in [3, 4]:
		var t = m.trozos[m.clave(j.global_position)]
		for otro in m.trozos.values():
			if range(0, otro.recolectables.size(), 9).any(func(b): return int(otro.recolectables[b]) == tipo):
				t = otro
				break
		var k: int = range(0, t.recolectables.size(), 9).filter(func(b): return int(t.recolectables[b]) == tipo)[0]
		var pie := Vector3(t.recolectables[k + 1], t.recolectables[k + 2], t.recolectables[k + 3])
		var sitio: Vector3 = j.global_position
		j.global_position = pie + Vector3(3, 1, 0)
		var clave := Vector3i(t.cx, t.cz, k / 9)
		_ver("rompe " + ("un árbol" if tipo == 3 else "una roca"), j.romper(pie + Vector3(3, 0.4, 0), pie + Vector3(-0.2, 0.2, 0)) and m.retirados.has(clave))
		j.global_position = sitio
	# Un animal salvaje; los tuyos no
	var a = m.fauna.crear("rastrillo", j.global_position + Vector3(4, 0, 4))
	var ahi: Vector3 = a.global_position + Vector3(0, 0.3, 0)
	a.domado = true
	_ver("a tus animales no les da", m.en_la_mira(ahi + Vector3(2, 0, 0), ahi).get("nodo") != a)
	a.domado = false
	_ver("a uno salvaje sí", j.romper(ahi + Vector3(2, 0, 0), ahi) and not a in m.fauna.animales)
	# Lo construido, y un cofre con cosas dentro
	var b: Vector3 = p.mundo.terreno.punto_inicial()
	for d in 400:  # un sitio libre y seco
		var c: Vector3 = p.mundo.terreno.punto_inicial() + Vector3((d % 20) * 3 - 30, 0, (d / 20) * 3)
		c.y = m.terreno.altura(c.x, c.z)
		if m.motivo_objeto(c) == "" and m.en_la_mira(c + Vector3(1.5, 0.4, 0), c + Vector3(-1.5, 0.4, 0)).is_empty() and m.edificio.pieza_cerca(c, 4.0) == Vector4i.MAX:
			b = c
			break
	var cofre = m.colocar("cofre", b)
	cofre.inventario.anadir("piedra", 7)
	_ver("rompe un cofre y lo que guardaba queda en el suelo", j.romper(b + Vector3(1.5, 0.5, 0), b + Vector3(0, 0.3, 0)) and cofre.is_queued_for_deletion() \
		and get_tree().get_nodes_in_group("interactuables").any(func(n): return n.get("id") == "piedra" and n.get("n") == 7))
	_ver("la caja del principio no se rompe", not j.romper(m.cofre_inicial.position + Vector3(0, 3, 0), m.cofre_inicial.position + Vector3(0, 0.4, 0)) and is_instance_valid(m.cofre_inicial) and not m.cofre_inicial.is_queued_for_deletion())
	if "--capturas" in OS.get_cmdline_user_args():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		j.usar_entrada_forzada = true
		j.global_position = b + Vector3(0, 1, 5)
		await get_tree().physics_frame
		j.elegir_pieza(j.PIEZAS.find("cimiento"))
		j.actualizar_fantasma(b)
		_clic(j, MOUSE_BUTTON_RIGHT)
		_ver("el clic derecho construye", m.edificio.logica.piezas.size() == 1)
		j.mirar(0.0, -0.25)
		await get_tree().physics_frame
		await _foto("truco_construir")
		_clic(j, MOUSE_BUTTON_LEFT)
		_ver("y el izquierdo rompe", m.edificio.logica.piezas.is_empty())
		j.usar_entrada_forzada = false
	var uno := InputEventKey.new()
	uno.physical_keycode = KEY_1
	uno.keycode = KEY_1
	uno.pressed = true
	j._unhandled_input(uno)
	_ver("un número de la barra guarda el martillo", not j.construir and j.seleccion == 0)
	j.alternar_construir()
	_ver("y se vuelve a sacar", j.martillo_llamas())


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	p.interfaz.dialogo.cerrar()
	await get_tree().process_frame
	var j = p.jugador
	var nave: Vector3 = p.mundo.terreno.punto_inicial() + preload("res://arte/restos.gd").SITIO

	j.global_position = nave + Vector3(40, 3, 0)
	await _escribir("superdios")
	_ver("lejos de la nave no hace nada", not j.cuerpo.dios)
	p.interfaz.panel.cerrar()  # lejos, la I abre la mochila como siempre

	j.global_position = nave + Vector3(-3, 1, 3)
	await _escribir("superdios")
	_ver("junto a la nave se activa", j.cuerpo.dios)
	_ver("escribirlo no abre la mochila ni el cofre", not j.ui_abierta)
	j.cuerpo.danar(500.0, "la prueba")
	j.aterrizar(40.0)
	_ver("ni los golpes ni las caídas te dañan", j.cuerpo.salud == 100.0 and j.cuerpo.males.is_empty())

	await _todo_sin_fin(p, j)
	await _martillo(p, j)
	await _pico_y_hacha(p, j)

	j.global_position = nave + Vector3(-3, 1, 3)
	await _escribir("superdios")
	_ver("escrito otra vez se desactiva", not j.cuerpo.dios and not j.inventario.infinito)
	p.interfaz.panel.abrir()
	_ver("y ya no hay «Todo» ni martillo", p.interfaz.panel._pestana == 0 and not j.construir and j.inventario.contar("hierro") == 20)
	p.interfaz.panel.cerrar()
	j.cuerpo.danar(10.0, "la prueba")
	_ver("vuelves a recibir daño", j.cuerpo.salud == 90.0)

	print("TRUCO: " + ("todo bien" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(1 if _mal else 0)
