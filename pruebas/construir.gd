extends Node
# Construir con el menú de piezas: abrirlo, elegir, girar, encajar, avisar y guardar.
#   godot --headless --path . res://pruebas/construir.tscn -- --foto
# Con ventana y "-- --foto --capturas" deja además las fotos en arte/capturas/obra_*.png

const Guardado := preload("res://nucleo/guardado.gd")
const Edificio := preload("res://mundo/edificio.gd")

var mal := 0
var j
var e
var p
var fotos := "--capturas" in OS.get_cmdline_user_args()


func _ver(que: String, bien: bool) -> void:
	print(("  bien  " if bien else "  MAL   ") + que)
	if not bien:
		mal += 1


func _tecla(k: int) -> void:
	var t := InputEventKey.new()
	t.physical_keycode = k
	t.pressed = true
	get_viewport().push_input(t)
	await get_tree().process_frame


func _elegir(tipo: String, punto: Vector3) -> void:
	j.elegir_pieza(j.PIEZAS.find(tipo))
	j.actualizar_fantasma(punto)


func _poner(tipo: String, punto: Vector3) -> bool:
	_elegir(tipo, punto)
	return j.construir_colocar()


func _foto(nombre: String, desde := Vector3.INF, hacia := Vector3.ZERO) -> void:
	if not fotos:
		return
	var cam: Camera3D = null
	if desde != Vector3.INF:
		cam = Camera3D.new()
		add_child(cam)
		cam.look_at_from_position(desde, hacia)
		cam.make_current()
	for i in 20:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("res://arte/capturas/obra_%s.png" % nombre)
	if cam:
		cam.queue_free()
		j.camara.make_current()


# Un cuadro llano de dos cimientos cerca de la playa.
func _sitio() -> Vector3:
	var o: Vector3 = p.mundo.terreno.punto_inicial()
	for r in range(4, 30):
		for g in 12:
			var pt := o + Vector3(cos(g * TAU / 12), 0, sin(g * TAU / 12)) * r * 2.0
			pt.y = p.mundo.terreno.altura(pt.x, pt.z)
			var l: Array = e.logica.candidatos("cimiento", pt, p.mundo.terreno)
			if l.size() == 9 and l.all(func(c): return c["motivo"] == "" and absf(c["y"] - l[0]["y"]) < 0.6):
				return l[0]["centro"]
	return Vector3.ZERO


# Una partida nueva, de día, sin animales y con el martillo en la mano.
func _empezar() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	p.interfaz.dialogo.cerrar()
	Reloj.escala = 0.0
	Reloj.hora = 11.0
	j = p.jugador
	e = p.mundo.edificio
	p.mundo.fauna.automatica = false
	j.set_physics_process(false)
	j.set_process(false)


func _ready() -> void:
	await _empezar()
	var panel = p.interfaz.panel
	var menu = panel.piezas

	# Abrir y elegir
	await _tecla(KEY_B)
	_ver("sin martillo no se abre el menú", not menu.visible and not j.construir)
	j.inventario.peso_max = 0.0
	j.inventario.casillas[0] = {"id": "martillo", "n": 1}
	j.seleccion = 0
	j.inventario.anadir("madera", 60)
	await _tecla(KEY_B)
	_ver("B abre el menú y te quedas quieto", menu.visible and j.construir and j.ui_abierta)
	_ver("salen todas las piezas, con dibujo en los dos materiales", menu.botones.size() == j.PIEZAS.size() and j.PIEZAS.all(func(t): return j.MATERIALES.all(func(m): return menu.dibujo(t, m) != null)))
	await _foto("menu")
	menu.botones["pared_puerta"].pressed.emit()
	_ver("al pulsar una pieza se elige y se cierra", j.tipo_actual() == "pared_puerta" and not menu.visible and not j.ui_abierta and j.construir)
	await _tecla(KEY_V)
	_ver("V lo vuelve a abrir", menu.visible)
	menu._materiales.get_child(1).pressed.emit()
	_ver("se cambia a piedra, y avisa de que falta", j.material_actual == "piedra" and menu.botones["techo"].has_theme_color_override("font_color"))
	j.material_actual = "madera"
	await _tecla(KEY_V)
	_ver("V lo cierra y sigues construyendo", not menu.visible and j.construir)
	await _tecla(KEY_V)
	await _tecla(KEY_ESCAPE)
	_ver("Esc lo cierra sin salir a la pausa", not menu.visible and not get_tree().paused)

	# Vista previa y encaje
	var base := _sitio()
	_ver("hay sitio para construir", base != Vector3.ZERO)
	j.global_position = base + Vector3(0, 0.6, 5.0)
	_elegir("cimiento", base)
	var choques: int = e._fantasma.find_children("*", "CollisionObject3D", true, false).filter(func(c): return c.collision_layer != 0).size()
	_ver("la vista previa está en su sitio y no estorba", e._fantasma.visible and e._fantasma.position.is_equal_approx(j.candidato["centro"]) and choques == 0)
	_ver("dice que se puede", "Aquí se puede colocar" in j.texto_construccion())
	_ver("se pone el cimiento", j.construir_colocar())
	_ver("y otro al lado", _poner("cimiento", base + Vector3(3, 0, 0)))
	var norte := base + Vector3(0, 1.3, -1.5)
	_elegir("pared", norte)
	_ver("la pared se pega al borde al que miras", j.candidato["centro"].is_equal_approx(base + Vector3(0, 0, -1.5)))
	_ver("y se marcan los otros sitios donde encaja", e._puntos.multimesh.visible_instance_count >= 5)

	# Girar
	var suelo_dir: int = j.candidato["key"].w
	await _tecla(KEY_Z)
	j.actualizar_fantasma(norte)
	_ver("Z la pone en el otro sentido", j.candidato["key"].w != suelo_dir and absf(sin(e._fantasma.rotation.y)) > 0.99)
	await _tecla(KEY_Z)
	j.actualizar_fantasma(norte)
	_ver("otra vez Z: mismo borde, dada la vuelta", j.candidato["key"].w == suelo_dir and cos(e._fantasma.rotation.y) < -0.99)
	var puerta_en := base + Vector3(0, 1.0, 1.5)
	_elegir("pared_puerta", puerta_en)
	_ver("cambiar de pieza quita el giro", j.giro_pieza == -1)
	var previas := get_tree().get_nodes_in_group("interactuables").size()
	await _tecla(KEY_Z)
	await _tecla(KEY_Z)
	j.actualizar_fantasma(puerta_en)
	_ver("la puerta de la vista previa no se puede abrir", get_tree().get_nodes_in_group("interactuables").size() == previas)
	await _foto("vista_puerta", base + Vector3(5, 3.2, 7), base + Vector3(0, 1, 0))
	_ver("se pone girada", j.construir_colocar())
	var k_puerta: Vector4i = j.candidato["key"]
	_ver("la puerta queda dada la vuelta", e.logica.piezas[k_puerta].get("giro") == 2 and cos(e.nodos[k_puerta].rotation.y) < -0.99)
	_elegir("cimiento", base)
	await _tecla(KEY_Z)
	_ver("un cimiento no se gira", j.giro_pieza == -1)

	# Avisos
	_ver("se levantan paredes", _poner("pared", norte) and _poner("pared_ventana", base + Vector3(-1.5, 1.3, 0)))
	_elegir("pared", base + Vector3(3, 1.3, -1.5))
	await _foto("vista_verde", base + Vector3(5, 3.2, 7), base + Vector3(1, 1, 0))
	j.material_actual = "piedra"
	j.actualizar_fantasma(base + Vector3(3, 1.3, -1.5))
	_ver("sin material sale en rojo y dice qué falta", e._mat_fantasma.albedo_color.r > 0.8 and "No se puede: Faltan 3 de piedra" in j.texto_construccion())
	await _foto("vista_roja", base + Vector3(5, 3.2, 7), base + Vector3(1, 1, 0))
	j.material_actual = "madera"
	var guardada: Vector3 = j.global_position
	j.global_position += Vector3(30, 0, 0)
	j.actualizar_fantasma(base + Vector3(3, 1.3, -1.5))
	_ver("lejos no deja", "demasiado lejos" in j.motivo_construir())
	j.global_position = guardada

	# El guardado conserva el giro; una partida de antes, sin giro, también vale.
	_ver("la partida se guarda", Guardado.guardar(p.mundo, j))
	var copia: Dictionary = Guardado.leer()["piezas"]
	copia[k_puerta + Vector4i(1, 0, 0, 0)] = {"tipo": "pared_puerta", "material": "madera", "hp": 100.0, "y": base.y, "est": 0.9}
	var otro := Edificio.new()
	add_child(otro)
	otro.iniciar(p.mundo.terreno)
	otro.restaurar(copia, [])
	_ver("al volver a cargar, la girada sigue girada y la antigua normal", cos(otro.nodos[k_puerta].rotation.y) < -0.99 and cos(otro.nodos[k_puerta + Vector4i(1, 0, 0, 0)].rotation.y) > 0.99)
	otro.queue_free()

	# Lo que cuesta la vista previa por imagen
	var t := Time.get_ticks_usec()
	for i in 200:
		_elegir("pared", base + Vector3(3.0 * (i % 2), 1.3, -1.5))
	var ms := (Time.get_ticks_usec() - t) / 200000.0
	_ver("la vista previa es ligera (%.2f ms)" % ms, ms < 2.0)
	await _tecla(KEY_B)
	_ver("B sale del modo construir y borra la vista previa", not j.construir and not e._fantasma.visible and e._puntos.multimesh.visible_instance_count == 0)
	print("CONSTRUIR: " + ("todo bien" if mal == 0 else "FALLAN %d" % mal))
	get_tree().quit(mal)
