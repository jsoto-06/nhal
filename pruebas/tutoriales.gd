extends Node
# Los tutoriales: que salen cuando toca, una sola vez, sin estorbar, y que se recuerdan.
#   godot --headless --path . res://pruebas/tutoriales.tscn -- --foto

const Guardado := preload("res://nucleo/guardado.gd")
const Tutorial := preload("res://interfaz/tutorial.gd")
var _mal := 0
var _t
var _j


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


# Deja pasar el tiempo de los tutoriales sin esperar de verdad.
func _pasar(segundos: float) -> void:
	for i in ceili(segundos / 0.1):
		_t._process(0.1)


func _tecla(k: int, abajo := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = abajo
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _usar(accion: String) -> void:
	_tecla(Ajustes.teclas[accion][0])
	_pasar(0.1)
	_tecla(Ajustes.teclas[accion][0], false)


func _foto(nombre: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			for i in 60:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.substr(9) + "/tuto_%s.png" % nombre)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Guardado.ruta = "user://pruebas_tuto.sav"
	Guardado.borrar()
	DirAccess.remove_absolute(Tutorial.ruta)
	var p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	_t = p.interfaz.tutorial
	_j = p.jugador
	_j.set_physics_process(false)
	_j.inventario.casillas.fill(null)
	Tutorial.activos = true
	var guias := Tutorial.datos().keys().filter(func(id): return Tutorial.datos()[id].has("cuando"))
	for id in guias:  # primero la introducción sola
		_t.vistos[id] = "visto"
	_pasar(5.0)
	_ver("mientras habla MERA no sale nada", _t.actual == "" and not _t.visible)
	p.interfaz.dialogo.cerrar()
	_pasar(5.0)
	_ver("una partida nueva empieza por enseñar a moverse", _t.actual == "moverse" and _t.visible)
	_ver("sin detener el juego", not get_tree().paused and not _j.ui_abierta)
	await _foto("1")
	for a in ["avanzar", "izquierda", "retroceder"]:
		_usar(a)
	_ver("las teclas se encienden al usarlas y falta el resto", _t._usadas.size() == 3 and _t.actual == "moverse" and not _t.vistos.has("moverse"))
	_usar("derecha")
	_j.mirar(1.0, -0.2)
	_pasar(3.0)
	_ver("al usarlas todas queda aprendido y hay un descanso", _t.vistos.get("moverse") == "visto" and _t.actual == "")
	_pasar(4.0)
	_ver("luego toca correr", _t.actual == "correr" and _t.visible)
	# Peligro: se esconde y espera, sin darse por visto
	var fauna = p.mundo.fauna
	fauna.automatica = false
	var lobo = fauna.crear("lobo", _j.global_position + Vector3(8, 0, 0))
	lobo.set_physics_process(false)
	lobo.estado = "perseguir"
	_pasar(50.0)
	_ver("con un lobo encima se esconde y no cuenta como visto", not _t.visible and _t.actual == "correr" and not _t.vistos.has("correr"))
	fauna.retirar(lobo)
	await get_tree().process_frame
	_pasar(0.5)
	_ver("al pasar el peligro vuelve", _t.visible)
	_j.cuerpo.danar(5.0, "una prueba")
	_pasar(0.5)
	_ver("si te hieren también se aparta", not _t.visible)
	_pasar(9.0)
	_ver("y vuelve con calma", _t.visible)
	for a in ["correr", "saltar", "agacharse"]:
		_usar(a)
	_pasar(0.2)
	_ver("correr, saltar y agacharse", _t.vistos.get("correr") == "visto")
	# Recoger madera delante de la mano
	_t._jugado = 0.0  # el de los indicadores, más tarde
	_j.objetivo = {}
	_pasar(8.0)
	_ver("recoger no sale si no hay nada delante", _t.actual == "")
	_j.objetivo = {"clase": "prueba"}
	_pasar(1.0)
	_ver("y sí cuando lo hay", _t.actual == "recoger" and _t._icono.visible)
	await _foto("2")
	_j.objetivo = {"clase": "prueba"}
	_pasar(3.0)
	_j.inventario.anadir("madera", 4)
	_pasar(0.2)
	_ver("al recogerlo queda aprendido", _t.vistos.get("recoger") == "visto")
	_pasar(6.0)
	_ver("después, la mochila", _t.actual == "mochila" and _t.visible)
	_pasar(3.0)
	p.interfaz.panel.abrir()
	_pasar(0.2)
	_ver("al abrirla se quita de en medio", _t.vistos.get("mochila") == "visto" and not _t.visible)
	_pasar(20.0)
	_ver("con la mochila abierta no sale nada", _t.actual == "")
	p.interfaz.panel.cerrar()
	_pasar(6.0)
	_ver("la barra rápida", _t.actual == "barra")
	var intro := InputEventKey.new()
	intro.physical_keycode = KEY_ENTER
	intro.pressed = true
	_t._unhandled_key_input(intro)
	_ver("con Intro se da por entendido", _t.vistos.get("barra") == "visto" and not _t.visible)
	_pasar(40.0)
	_ver("los indicadores se leen y se van solos", _t.vistos.get("cuerpo") == "visto")
	# Lo que ya sabes no se explica
	_j.hace.emit("fabricar")
	_pasar(1.0)
	_ver("si ya has fabricado, no se explica", _t.vistos.get("fabricar") == "sabido" and _t.actual != "fabricar")
	_j.inventario.anadir("martillo", 1)
	_pasar(8.0)
	_ver("con un martillo, construir", _t.actual == "construir")
	await _foto("3")
	_pasar(45.0)
	_ver("si no te interesa, se va sola", _t.actual != "construir" and _t.vistos.get("construir") == "visto")
	_pasar(150.0)
	_ver("y al final, guardar", _t.vistos.get("guardar") == "visto")
	_ver("no queda ninguno por enseñar", Tutorial.datos().keys().all(func(id): return _t.vistos.has(id) or Tutorial.datos()[id].has("solo_guia")))
	_j.inventario.anadir("madera", 4)
	_pasar(30.0)
	_ver("volver a recoger madera no repite nada", _t.actual == "")
	await _descubrimientos(p, guias)
	_t.cargar()
	var t0 := Time.get_ticks_usec()
	_pasar(100.0)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / 1000.0
	_ver("no frena el juego (%.3f ms por imagen)" % ms, ms < 0.2)
	# Otra sesión: se recuerda. Y otro jugador empieza de cero.
	var otra = Tutorial.new()
	add_child(otra)
	_ver("al volver a abrir el juego se recuerda", otra.vistos == _t.vistos and otra.vistos.size() >= 60)
	var suyo := Tutorial.ruta
	Tutorial.ruta = "user://tutoriales_otro.cfg"
	DirAccess.remove_absolute(Tutorial.ruta)
	otra.cargar()
	_ver("otro jugador tiene los suyos", otra.vistos.is_empty())
	otra._apuntar("moverse", "visto")
	_t.cargar()
	_ver("y apunta aparte", _t.vistos.size() == 1)
	DirAccess.remove_absolute(Tutorial.ruta)
	Tutorial.ruta = suyo
	_t.cargar()
	# Todos los textos se pueden dibujar
	for id in Tutorial.datos():
		var d: Dictionary = Tutorial.datos()[id]
		if d.has("cuando"):
			_ver("%s tiene imagen" % id, d.has("foto") and ResourceLoader.exists("res://arte/guias/%s.jpg" % d["foto"]) or preload("res://sistemas/objetos.gd").icono(d.get("icono", "")) != null)
		var teclas_bien: bool = d.get("teclas", []).all(func(t): return Ajustes.teclas.has(t[0]) or Ajustes.mando.GESTOS.has(t[0]))
		_t._mostrar(id)
		for i in 4:
			_t.visible = true
			_t.modulate.a = 1.0
			_t.reset_size()
			await get_tree().process_frame
		_ver("%s cabe en su ficha" % id, teclas_bien and _t.size.x <= 352.0 and _t.size.y < 480.0 and _t.size.y > 100.0)
	await _videos(p)
	await _menu(p, guias)
	Guardado.borrar()
	print("TUTORIALES: %s" % ("todo bien" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit()


# Todo menos lo que se va a probar cuenta como visto; así no se cruza nada.
func _solo(guias: Array, ids: Array) -> void:
	for id in guias:
		_t.vistos[id] = "visto"
	for id in ids:
		_t.vistos.erase(id)
	_t._avistados.clear()
	_t._ya.clear()
	_t.actual = ""
	_t._descanso = 0.0
	_pasar(0.6)


func _descubrimientos(p, guias: Array) -> void:
	var m = p.mundo
	var c = _j.cuerpo
	var ids: Array = Tutorial.datos().keys()
	_ver("hay guías de todas las clases pedidas", ["madera", "piedra", "fibra", "carne", "lobo", "obra", "ropa", "dano", "hambre", "sed", "frio", "sofoco", "region_pantano"].all(func(id): return id in ids))
	_ver("cada animal tiene la suya", preload("res://entidades/criatura.gd").datos().keys().all(func(e): return guias.any(func(id): return e in Tutorial.datos()[id]["cuando"].get("animal", []))))
	# Cada cosa que se nombra existe de verdad
	for id in guias:
		for cosa in Tutorial.datos()[id]["cuando"].get("cosa", []):
			if cosa != "*ropa" and preload("res://sistemas/objetos.gd").nombre(cosa) in ["", cosa]:
				_ver("%s existe" % cosa, false)
	_j.inventario.casillas.fill(null)
	_solo(guias, ["madera", "piedra"])
	_ver("sin madera no hay guía de madera", _t.actual == "")
	_j.inventario.anadir("madera", 1)
	_pasar(0.6)
	_ver("la primera madera trae su guía", _t.actual == "madera" and _t.visible)
	await _foto("madera")
	_j.inventario.anadir("piedra", 1)
	_pasar(18.0)
	_ver("dos descubrimientos no salen seguidos", _t.vistos.has("madera") and _t.actual == "" and not _t.vistos.has("piedra"))
	_pasar(25.0)
	_ver("el segundo espera su turno", _t.actual == "piedra")
	# Lo que ya traía la partida no se explica
	_solo(guias, ["madera"])
	_t.actual = ""
	_t.jugador = null
	_j.hace.disconnect(_j.hace.get_connections()[0]["callable"])
	_t.conectar(_j)
	_pasar(10.0)
	_ver("con una partida empezada no se explica lo que ya llevas", _t.actual == "" and not _t.vistos.has("madera"))
	# Un lobo: se ve, se espera a que pase el peligro y entonces se cuenta
	_solo(guias, ["lobo"])
	var delante: Vector3 = _j.camara.global_position - _j.camara.global_basis.z * 14.0
	var lobo = m.fauna.crear("lobo", delante)
	lobo.set_physics_process(false)
	lobo.estado = "rondar"
	lobo.estado = "embestir"
	_pasar(5.0)
	_ver("con el lobo atacando no sale nada", _t.actual == "" and not _t.vistos.has("lobo"))
	lobo.estado = "pastar"
	_pasar(1.0)
	_ver("cuando se calma, sí", _t.actual == "lobo" and _t._foto.visible)
	await _foto("lobo")
	_j.inventario.anadir("carne_cruda", 1)
	_solo(guias, ["domar_lobo"])
	_ver("con carne y un lobo cerca, cómo domesticarlo", _t.actual == "domar_lobo")
	lobo.domesticar()
	_solo(guias, ["companero"])
	_ver("y al domesticarlo, qué hace", _t.actual == "companero")
	m.fauna.retirar(lobo)
	await get_tree().process_frame
	# El cuerpo
	for v in [["hambre", "hambre", 20.0], ["sed", "sed", 20.0], ["frio", "calor", 20.0], ["sueno", "sueno", 10.0], ["dano", "salud", 60.0]]:
		c.set(v[1], v[2])
		_solo(guias, [v[0]])
		_pasar(9.0)
		_ver("guía de %s" % v[0], _t.actual == v[0])
		c.set(v[1], 90.0)
	_solo(guias, ["hambre"])
	c.hambre = 20.0
	_j.ui_abierta = true
	_t.actual = "hambre"
	_t._visible_t = 0.0
	c.hambre = 90.0
	_pasar(1.0)
	_ver("si ya has comido antes de verla, no cuenta", _t.actual == "" and not _t.vistos.has("hambre"))
	_j.ui_abierta = false
	c.males["corte"] = 0.0
	_solo(guias, ["herida"])
	_ver("guía de una herida", _t.actual == "herida")
	c.males.clear()
	_j.inventario.anadir("camisa_fibra", 1)
	_solo(guias, ["ropa"])
	_ver("la primera prenda", _t.actual == "ropa")
	_j.hace.emit("construir")
	_solo(guias, ["obra"])
	_ver("la primera pieza construida", _t.actual == "obra")
	# Las regiones
	var volver: Vector3 = _j.global_position
	for r in ["pantano", "montana", "desierto", "cumbres"]:
		var d: Vector3 = m.terreno.get(r)
		_j.global_position = Vector3(d.x, m.terreno.altura(d.x, d.y) + 1.0, d.y)
		_solo(guias, ["region_lumen", "region_pantano", "region_montana", "region_desierto", "region_cumbres"])
		_ver("región %s" % r, _t.actual == "region_" + r)
	_j.global_position = volver
	# Todas las condiciones se pueden mirar sin fallar
	for id in guias:
		_t._descubierto(Tutorial.datos()[id]["cuando"])
	for id in ids:
		_t._apuntar(id, "visto")
	_t.actual = ""


# La «Guía de supervivencia» y sus opciones
# Los seis vídeos: se ven en la ficha y en la guía, no detienen nada y, si fallan, queda la imagen.
func _videos(p) -> void:
	var con_video: Array = Tutorial.datos().keys().filter(func(id): return Tutorial.datos()[id].has("video"))
	_ver("hay seis vídeos", con_video.size() == 6)
	var g = p.interfaz.guia_menu
	for id in con_video:
		var v: VideoStreamPlayer = _t._video
		_t._mostrar(id)
		await get_tree().create_timer(0.6).timeout
		_t.visible = true
		_t.modulate.a = 1.0
		_t.offset_right = -24.0
		var se_ve: bool = v.visible and v.is_playing() and v.stream_position > 0.2 and v.get_video_texture().get_width() == 640
		await _foto("video_" + id)
		_ver("%s: el vídeo se mueve en su ficha, con su imagen debajo" % id, se_ve and _t._foto.visible and v.size.is_equal_approx(_t._foto.size))
		_t.actual = ""
		_t.visible = false
		await get_tree().process_frame
		var donde := v.stream_position
		await get_tree().create_timer(0.2).timeout
		_ver("%s: con la ficha escondida se para" % id, v.paused and is_equal_approx(v.stream_position, donde))
	_t._mostrar("moverse")
	_ver("una ficha sin vídeo no arrastra el anterior", not _t._video.visible and not _t._video.is_playing())
	# Si el vídeo falta o está estropeado
	Tutorial.carpeta_videos = "user://"
	_t._mostrar("fabricar")
	_ver("si falta el vídeo queda la imagen", not _t._video.visible and _t._foto.visible and _t._foto.texture != null)
	var roto := FileAccess.open("user://fabricar.ogv", FileAccess.WRITE)
	roto.store_string("esto no es un vídeo".repeat(500))
	roto.close()
	Tutorial.carpeta_videos = "user:/"
	_t._mostrar("fabricar")
	_ver("si está estropeado, también", not _t._video.visible and _t._foto.visible)
	DirAccess.remove_absolute("user://fabricar.ogv")
	Tutorial.carpeta_videos = "res://arte/videos"
	_t.actual = ""
	_t.visible = false
	# En la guía del menú, con el juego en pausa
	p.interfaz.mostrar_pausa()
	p.interfaz.abrir_guia("pausa")
	get_tree().paused = true
	for id in con_video:
		_t.vistos[id] = "visto"
		g.elegir(Tutorial.datos()[id]["categoria"])
		g.leer(id)
		await get_tree().create_timer(0.5).timeout
		var v: VideoStreamPlayer = g._detalle.find_children("*", "VideoStreamPlayer", true, false)[0]
		_ver("%s: también en la guía, con el juego en pausa" % id, get_tree().paused and v.visible and v.stream_position > 0.2)
		await _foto("guia_video_" + id)
	p.interfaz.mostrar_juego(_j, p.mundo)
	get_tree().paused = false


func _menu(p, guias: Array) -> void:
	var ui = p.interfaz
	var g = ui.guia_menu
	_t.actual = ""
	for v in ["madera", "lobo", "region_montana"]:
		_t._apuntar(v, "visto")
	for id in guias:
		if not id in ["madera", "lobo", "region_montana"]:
			_t.vistos.erase(id)
	ui.mostrar_pausa()
	ui.abrir_guia("pausa")
	await get_tree().process_frame
	_ver("la guía se abre desde la pausa", ui._pantallas["guia"].visible)
	_ver("tiene las 13 categorías y todas las fichas están en alguna", g._categorias.size() == 13 and Tutorial.datos().values().all(func(d): return g._categorias.has(d["categoria"])))
	var pantalla := get_viewport().get_visible_rect()
	for c in g._categorias:
		g.elegir(c)
		for id in g._fichas.keys():
			g.leer(id)
			await get_tree().process_frame
			await get_tree().process_frame
			if not pantalla.encloses(g.get_global_rect()):
				_ver("%s cabe en la pantalla %s" % [id, g.get_global_rect()], false)
		_ver("%s: hay algo que leer o se explica por qué no" % c, g._detalle.get_child_count() > 0)
	g.elegir("fauna")
	_ver("lo visto se puede volver a leer y lo demás no se destripa", g._fichas.keys() == ["lobo"] and g.ficha == "lobo")
	await _foto("guia_fauna")
	g.elegir("supervivencia")
	await _foto("guia_cuerpo")
	# Sin descubrir nada, todas las fichas a la vez: el caso más lleno
	for id in guias:
		_t.vistos[id] = "visto"
	for c in g._categorias:
		g.elegir(c)
		for id in g._fichas.keys():
			g.leer(id)
			await get_tree().process_frame
			await get_tree().process_frame
			if not pantalla.encloses(g.get_global_rect()):
				_ver("%s cabe en la pantalla %s" % [id, g.get_global_rect()], false)
	g.abrir()
	await _foto("guia_llena")
	# Apagarlas no borra nada, y lo que se descubre mientras queda en la guía sin darse por enseñado
	var antes: int = _t.vistos.size()
	_t.vistos.erase("piedra")
	g._automaticos.pressed.emit()
	_ver("se pueden apagar sin perder el historial", not _t.automaticos and _t.vistos.size() == antes - 1 and g._automaticos.text == "manual.guias_no")
	_t.cargar()
	_ver("y sigue apagado al volver a abrir el juego", not _t.automaticos and _t.vistos.size() == antes - 1)
	ui.mostrar_juego(p.jugador, p.mundo)
	get_tree().paused = false
	_j.inventario.casillas.fill(null)
	_j.inventario.anadir("piedra", 1)
	_t._ya.clear()
	_t._descanso = 0.0
	_j.cuerpo.reiniciar()
	_pasar(10.0)
	_ver("apagadas no sale nada, pero la piedra ya se puede leer", _t.actual == "" and not _t.visible and _t.vistos.get("piedra") == "hallado" and _t.se_puede_leer("piedra"))
	g._automaticos.pressed.emit()
	_pasar(10.0)
	_ver("al encenderlas se enseña lo que quedó pendiente", _t.actual == "piedra")
	# Repetir la introducción
	ui.abrir_guia("pausa")
	g._repetir.pressed.emit()
	_ver("repetir la introducción no toca lo descubierto", not _t.vistos.has("moverse") and _t.vistos.has("madera"))
	ui.mostrar_juego(p.jugador, p.mundo)
	_pasar(6.0)
	_ver("y vuelve a empezar por moverse", _t.actual == "moverse")
	# Borrar el historial
	ui.abrir_guia("pausa")
	g._olvidar.pressed.emit()
	_ver("borrar pide confirmación", _t.vistos.has("madera") and g._olvidar.text == "manual.seguro")
	g.abrir()
	_ver("y si sales sin confirmar, no borra", _t.vistos.has("madera") and g._olvidar.text != "manual.seguro")
	g._olvidar.pressed.emit()
	g._olvidar.pressed.emit()
	_t.cargar()
	_ver("al confirmar se olvida todo", _t.vistos.is_empty())
	ui.mostrar_menu()
	ui.abrir_guia("menu")
	_ver("desde el menú principal también, y Esc vuelve a él", ui._pantallas["guia"].visible and ui.atras() and ui._pantallas["menu"].visible)
	await get_tree().process_frame
	_ver("los botones del menú caben", ui._pantallas["menu"].find_children("*", "Button", true, false).all(func(b): return not b.visible or pantalla.encloses(b.get_global_rect())))
	await _foto("guia_menu")
