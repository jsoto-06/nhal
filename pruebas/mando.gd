extends Node
# El juego entero con un mando de mentira: sus botones entran por donde entrarían los de uno de verdad.
# Necesita ventana (sin ella no se puede capturar el ratón):
#   godot --path . --resolution 1280x720 res://pruebas/mando.tscn -- --foto [--salida=<carpeta>]

const Guardado := preload("res://nucleo/guardado.gd")
const Tutorial := preload("res://interfaz/tutorial.gd")
var _mal := 0
var _j
var _p
var _ui


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


func _boton(b: int, abajo: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b as JoyButton
	e.pressed = abajo
	Input.parse_input_event(e)


func _eje(cual: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = cual as JoyAxis
	e.axis_value = v
	Input.parse_input_event(e)


func _cuadros(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func _dar(b: int) -> void:
	_boton(b, true)
	await _cuadros()
	_boton(b, false)
	await _cuadros()


func _gatillo(cual: int) -> void:
	_eje(cual, 1.0)
	await _cuadros()
	_eje(cual, 0.0)
	await _cuadros()


# Con LB sujeto.
func _con_lb(que: Callable) -> void:
	_boton(JOY_BUTTON_LEFT_SHOULDER, true)
	await _cuadros()
	await que.call()
	_boton(JOY_BUTTON_LEFT_SHOULDER, false)
	await _cuadros()


# Lleva el puntero con la cruceta hasta "c". Falso si no se llega.
func _ir_a(c: Control) -> bool:
	for i in 60:
		await _cuadros(2)
		var r := c.get_global_rect()
		var en: Vector2 = Ajustes.mando._cursor
		if r.has_point(en) and get_viewport().gui_get_hovered_control() == c:
			return true
		var d := r.get_center() - en
		var alto := (en.y < r.position.y or en.y > r.end.y) != (i % 8 == 7)
		var b := (JOY_BUTTON_DPAD_DOWN if d.y > 0.0 else JOY_BUTTON_DPAD_UP) if alto else (JOY_BUTTON_DPAD_RIGHT if d.x > 0.0 else JOY_BUTTON_DPAD_LEFT)
		await _dar(b)
		if en == Ajustes.mando._cursor:  # por ahí no hay más: se prueba por el otro lado
			await _dar((JOY_BUTTON_DPAD_RIGHT if d.x > 0.0 else JOY_BUTTON_DPAD_LEFT) if alto else (JOY_BUTTON_DPAD_DOWN if d.y > 0.0 else JOY_BUTTON_DPAD_UP))
	return false


func _boton_de(padre: Node, texto: String) -> Button:
	for b in padre.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and tr(b.text).begins_with(texto):
			return b
	return null


func _pulsar(padre: Node, texto: String) -> bool:
	var b := _boton_de(padre, texto)
	if b == null or not await _ir_a(b):
		print("    no se llega a ", texto, " ", b, " ", b.get_global_rect() if b else "", " desde ", Ajustes.mando._cursor, " sobre ", get_viewport().gui_get_hovered_control())
		await _foto("fallo")
		return false
	await _dar(JOY_BUTTON_A)
	return true


func _foto(nombre: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			await _cuadros(30)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.substr(9) + "/mando_%s.png" % nombre)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().unfocusable = true  # ni molesta ni la molestan
	Guardado.ruta = "user://pruebas_mando.sav"
	Guardado.borrar()
	_p = load("res://principal.tscn").instantiate()
	add_child(_p)
	await _cuadros(10)
	_ui = _p.interfaz
	Ajustes.mando._movido = INF  # el ratón de verdad no cuenta en la prueba
	var antes: String = Ajustes.tecla("interactuar")
	await _dar(JOY_BUTTON_DPAD_DOWN)
	_ver("al tocar el mando los avisos hablan de sus botones", antes == "E" and Ajustes.tecla("interactuar") == "X")
	_ver("todas las acciones tienen botón", Ajustes.ACCIONES.all(func(a): return Ajustes.tecla(a[0]) != ""))
	await _menus()
	await _pulsar(_ui, "Nueva partida")
	for i in 1200:
		await get_tree().process_frame
		if _p.jugador != null and _ui._hud.visible:
			break
	_j = _p.jugador
	_ver("se empieza una partida solo con el mando", _j != null)
	if _j == null:
		get_tree().quit(1)
		return
	await _cuadros(20)
	for i in 30:
		if not _ui.dialogo.visible:
			break
		await _dar(JOY_BUTTON_A)
	_ver("A pasa las frases de MERA", not _ui.dialogo.visible and not get_tree().paused)
	await get_tree().create_timer(0.6).timeout
	_ver("y el juego queda listo para mirar", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	_p.mundo.fauna.automatica = false
	_a_un_llano()
	await _cuadros(30)
	await _andar()
	await _mochila()
	await _obra()
	await _lo_demas()
	Guardado.borrar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("MANDO: %s" % ("todo bien" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit()


func _menus() -> void:
	await _pulsar(_ui, "Configuración")
	_ver("se entra en Configuración", _ui._pantallas["opciones"].visible)
	var antes: float = Ajustes.sensibilidad
	var llega: bool = await _ir_a(_ui._sens)
	await _dar(JOY_BUTTON_DPAD_RIGHT)
	_ver("una barra se mueve con la cruceta", llega and Ajustes.sensibilidad > antes)
	await _dar(JOY_BUTTON_DPAD_LEFT)
	var calidad: int = _ui._calidad.selected
	await _ir_a(_ui._calidad)
	await _dar(JOY_BUTTON_A)
	await _cuadros(10)
	await _dar(JOY_BUTTON_DPAD_DOWN)
	while _ui._calidad.get_popup().get_focused_item() == calidad:
		await _dar(JOY_BUTTON_DPAD_DOWN)
	await _dar(JOY_BUTTON_A)
	await _cuadros(10)
	_ver("un desplegable se elige (%d, %d)" % [calidad, _ui._calidad.selected], _ui._calidad.selected != calidad)
	Ajustes.calidad = calidad
	Ajustes.aplicar()
	await _pulsar(_ui, "Controles")
	_ver("los controles enseñan los del mando", _ui._pantallas["controles"].visible)
	await _foto("controles")
	await _dar(JOY_BUTTON_B)
	await _dar(JOY_BUTTON_B)
	_ver("B vuelve atrás", _ui._pantallas["menu"].visible)
	await _pulsar(_ui, "Créditos")
	for i in 4:
		await _dar(JOY_BUTTON_DPAD_DOWN)
	await _cuadros(20)
	_ver("los créditos se leen con la cruceta", _ui._pantallas["creditos"].visible and _ui._creditos.get_v_scroll_bar().value > 0.0)
	await _dar(JOY_BUTTON_B)
	_ver("y se sale con B", _ui._pantallas["menu"].visible)
	await _pulsar(_ui, "Unirse")
	_ver("se llega a unirse a un amigo", _ui._pantallas["unirse"].visible)
	_ui._direccion.text = ""
	await _ir_a(_ui._direccion)
	await _dar(JOY_BUTTON_A)
	await _cuadros(5)
	for letra in ["1", "9", "."]:
		await _pulsar(Ajustes.mando, letra)
	await _foto("teclado")
	await _pulsar(Ajustes.mando, "Listo")
	_ver("se escribe la dirección con el teclado de pantalla (%s)" % _ui._direccion.text, _ui._direccion.text == "19." and Ajustes.mando._teclado == null)
	await _dar(JOY_BUTTON_B)


# El mundo de una partida nueva es distinto cada vez: la prueba busca un sitio seco, llano y despejado.
func _a_un_llano() -> void:
	var m = _p.mundo
	var ini: Vector3 = _j.global_position
	m.generar_sincrono(ini, 3)
	for i in 900:
		var q := ini + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (20.0 + i * 0.15)
		var h: float = m.terreno.altura(q.x, q.z)
		if h > 2.0 and absf(h - m.terreno.altura(q.x + 6.0, q.z)) < 0.5 and absf(h - m.terreno.altura(q.x, q.z + 6.0)) < 0.5 and m.empujar_fuera(q, 7.0) == Vector3.ZERO:
			_j.global_position = Vector3(q.x, h + 0.1, q.z)
			return
	print("    no hay ningún llano cerca")


func _andar() -> void:
	var de: Vector3 = _j.global_position
	_eje(JOY_AXIS_LEFT_Y, -1.0)
	await get_tree().create_timer(1.0).timeout
	var andado := _j.global_position.distance_to(de) as float
	await _dar(JOY_BUTTON_LEFT_STICK)
	de = _j.global_position
	await get_tree().create_timer(1.0).timeout
	var corrido := _j.global_position.distance_to(de) as float
	_eje(JOY_AXIS_LEFT_Y, 0.0)
	await _cuadros(5)
	_ver("la palanca izquierda anda y con L3 corre (%.1f y %.1f m)" % [andado, corrido], andado > 1.5 and corrido > andado * 1.2)
	_ver("al soltarla deja de correr", not Ajustes.pulsada("correr"))
	var yaw: float = _j.mirada().x
	_eje(JOY_AXIS_RIGHT_X, 1.0)
	await get_tree().create_timer(0.4).timeout
	_eje(JOY_AXIS_RIGHT_X, 0.0)
	await _cuadros(5)
	var girado: float = absf(_j.mirada().x - yaw)
	_ver("la derecha gira la vista (%.2f)" % girado, girado > 0.4 and girado < 2.5)
	await _dar(JOY_BUTTON_B)
	await get_tree().create_timer(0.2).timeout
	_ver("B agacha y se queda", _j.agachado)
	await _dar(JOY_BUTTON_B)
	await get_tree().create_timer(0.2).timeout
	_ver("y otra vez levanta", not _j.agachado)
	_boton(JOY_BUTTON_A, true)
	var salto := false
	for i in 40:
		await get_tree().physics_frame
		salto = salto or _j.velocity.y > 2.0
	_boton(JOY_BUTTON_A, false)
	_ver("A salta", salto)
	await get_tree().create_timer(1.0).timeout
	_boton(JOY_BUTTON_LEFT_SHOULDER, true)
	await get_tree().create_timer(0.2).timeout
	_ver("LB bloquea mientras se aprieta", _j.bloqueando)
	_boton(JOY_BUTTON_LEFT_SHOULDER, false)
	await get_tree().create_timer(0.2).timeout
	_ver("y al soltarlo deja de hacerlo", not _j.bloqueando)
	_j.aguante = 100.0
	await _dar(JOY_BUTTON_RIGHT_SHOULDER)
	_ver("RB esquiva", _j.esquivando > 0.0)
	await get_tree().create_timer(1.0).timeout
	var elegida: int = _j.seleccion
	await _dar(JOY_BUTTON_DPAD_RIGHT)
	_ver("la cruceta cambia lo que llevas en la mano", _j.seleccion == posmod(elegida + 1, 8))
	_j.seleccion = 0
	var golpes: int = _j._modelo.golpes
	_j.aguante = 100.0
	await _gatillo(JOY_AXIS_TRIGGER_RIGHT)
	_ver("RT golpea", _j._modelo.golpes == golpes + 1)
	await get_tree().create_timer(1.0).timeout
	_j.inventario.casillas.fill(null)
	_j.inventario.anadir("baya", 3)
	_j.cuerpo.hambre = 40.0
	await _gatillo(JOY_AXIS_TRIGGER_LEFT)
	_ver("LT come lo que llevas en la mano", _j.inventario.contar("baya") == 2 and _j.cuerpo.hambre > 40.0)


func _casilla(i: int) -> Control:
	return _ui.panel._casillas_ui[i]


func _mochila() -> void:
	_j.inventario.casillas.fill(null)
	_j.inventario.casillas[8] = {"id": "madera", "n": 5}
	_j.inventario.anadir("rama", 1)
	_j.inventario.anadir("piedra", 2)
	_j.inventario.anadir("fibra", 3)
	_j.inventario.casillas[9] = {"id": "chaleco_piel", "n": 1}
	_j.inventario.cambiado.emit()
	await _dar(JOY_BUTTON_Y)
	_ver("Y abre la mochila", _ui.panel.esta_abierto())
	_ver("y su ayuda habla del mando", "Sujeta A" in _ui.panel._ayuda.text and not "clic" in _ui.panel._ayuda.text.to_lower())
	await _ir_a(_casilla(8))
	_boton(JOY_BUTTON_A, true)
	await _cuadros()
	await _dar(JOY_BUTTON_DPAD_DOWN)
	await _foto("mochila")
	_boton(JOY_BUTTON_A, false)
	await _cuadros(5)
	_ver("con A sujeto se arrastra de una casilla a otra", _j.inventario.casillas[8] == null and _j.inventario.contar("madera") == 5)
	await _ir_a(_casilla(9))
	await _dar(JOY_BUTTON_X)
	_ver("X se pone la ropa", _j.equipo.casillas.any(func(c): return c != null and c["id"] == "chaleco_piel"))
	await _pulsar(_ui.panel, "Fabricar")
	_ver("se fabrica un hacha", await _pulsar(_ui.panel._lista_fab, "Hacha de piedra") and _j.inventario.contar("hacha_piedra") == 1)
	var donde: int = range(_j.inventario.casillas.size()).filter(func(i): return _j.inventario.casillas[i] != null and _j.inventario.casillas[i]["id"] == "madera")[0]
	await _ir_a(_casilla(donde))
	await _dar(JOY_BUTTON_RIGHT_SHOULDER)
	_ver("RB tira lo que se señala", _j.inventario.contar("madera") < 5)
	await _dar(JOY_BUTTON_B)
	_ver("B la cierra y se sigue jugando", not _ui.panel.esta_abierto() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	await get_tree().create_timer(0.3).timeout
	# Recoger lo que se acaba de tirar
	var tenia: int = _j.inventario.contar("madera")
	_boton(JOY_BUTTON_X, true)
	for i in 20:
		await get_tree().create_timer(0.1).timeout
		if _j.inventario.contar("madera") > tenia:
			break
	_boton(JOY_BUTTON_X, false)
	await _cuadros()
	_ver("X recoge del suelo", _j.inventario.contar("madera") > tenia)
	# Un cofre
	var cofre = _p.mundo.colocar("cofre", _j.global_position + _j._frente() * 1.6)
	await _cuadros(5)
	_ui.panel.abrir(cofre)
	await _cuadros(5)
	donde = range(_j.inventario.casillas.size()).filter(func(i): return _j.inventario.casillas[i] != null and _j.inventario.casillas[i]["id"] == "madera")[0]
	await _ir_a(_casilla(donde))
	await _dar(JOY_BUTTON_LEFT_SHOULDER)
	_ver("LB la pasa al cofre", cofre.inventario.contar("madera") > 0)
	await _dar(JOY_BUTTON_B)
	cofre.queue_free()


func _obra() -> void:
	_j.inventario.casillas.fill(null)
	_j.inventario.casillas[0] = {"id": "martillo", "n": 1, "d": 100}
	_j.inventario.casillas[1] = {"id": "madera", "n": 90}
	_j.inventario.cambiado.emit()
	_j.seleccion = 0
	_j.mirar(_j.mirada().x, -0.5)
	await _cuadros(5)
	await _dar(JOY_BUTTON_DPAD_UP)
	_ver("la cruceta arriba activa la construcción y enseña las piezas", _j.construir and _ui.panel.piezas.visible)
	await _foto("piezas")
	await _ir_a(_ui.panel.piezas.botones["cimiento"])
	await _dar(JOY_BUTTON_A)
	_ver("A elige el cimiento", _j.tipo_actual() == "cimiento" and not _ui.panel.piezas.visible)
	await get_tree().create_timer(0.3).timeout
	await _foto("construir")
	_ver("los avisos de la obra son los del mando", "RT: colocar" in _ui.panel._construir.text)
	var habia: int = _p.mundo.edificio.logica.piezas.size()
	await _gatillo(JOY_AXIS_TRIGGER_RIGHT)
	await get_tree().create_timer(0.3).timeout
	_ver("RT coloca (%s)" % _j.motivo_construir(), _p.mundo.edificio.logica.piezas.size() == habia + 1)
	await _arreglos()
	_j.elegir_pieza(_j.PIEZAS.find("pared"))
	var giro: int = _j.giro_pieza
	await _dar(JOY_BUTTON_RIGHT_SHOULDER)
	_ver("RB gira", _j.giro_pieza != giro)
	var material: String = _j.material_actual
	await _dar(JOY_BUTTON_DPAD_DOWN)
	_ver("la cruceta abajo cambia el material", _j.material_actual != material)
	var pieza: String = _j.tipo_actual()
	await _dar(JOY_BUTTON_DPAD_RIGHT)
	_ver("y a los lados, la pieza", _j.tipo_actual() != pieza)
	_j.elegir_pieza(_j.PIEZAS.find("cimiento"))
	await get_tree().create_timer(0.2).timeout
	await _gatillo(JOY_AXIS_TRIGGER_LEFT)
	await get_tree().create_timer(0.3).timeout
	_ver("LT la quita", _p.mundo.edificio.logica.piezas.size() == habia)
	await _dar(JOY_BUTTON_B)
	_ver("B deja de construir", not _j.construir and not _j.agachado)


# Lo que se hace con LB sujeto sobre una pieza puesta.
func _arreglos() -> void:
	var piezas: Dictionary = _p.mundo.edificio.logica.piezas
	if piezas.is_empty():
		return
	var k = piezas.keys()[-1]
	var entera: float = piezas[k]["hp"]
	piezas[k]["hp"] = entera * 0.3
	await _con_lb(_dar.bind(JOY_BUTTON_RIGHT_SHOULDER))
	_ver("LB + RB repara", is_equal_approx(piezas[k]["hp"], entera))
	var dicho := []
	var oir := func(m): dicho.append(m)
	_j.mensaje.connect(oir)
	_j.elegir_pieza(_j.PIEZAS.find("pared"))
	await _con_lb(_dar.bind(JOY_BUTTON_X))
	_ver("LB + X pide cambiar la pieza (%s)" % [dicho], dicho.any(func(m): return m.to_lower().begins_with("no se puede cambiar cimiento")))
	_j.inventario.casillas[5] = {"id": "piedra", "n": 10}  # directa: con tanta madera no le cabe más peso
	_j.material_actual = "piedra"
	await _con_lb(_gatillo.bind(JOY_AXIS_TRIGGER_RIGHT))
	_ver("LB + RT la mejora a piedra (%s)" % [dicho], piezas[k]["material"] == "piedra")
	_j.mensaje.disconnect(oir)
	_j.material_actual = "madera"


func _lo_demas() -> void:
	await get_tree().create_timer(0.3).timeout
	var troton = _p.mundo.fauna.crear("troton", _j.global_position + _j._frente() * 5.0)
	troton.domesticar()
	var seguia: bool = troton.sigue
	await _dar(JOY_BUTTON_RIGHT_STICK)
	_ver("R3 le da la orden a tu animal", troton.sigue != seguia)
	_p.mundo.fauna.retirar(troton)
	_j.inventario.casillas[0] = {"id": "hoguera", "n": 1}
	_j.inventario.cambiado.emit()
	await _dar(JOY_BUTTON_DPAD_DOWN)
	_ver("la cruceta abajo coloca lo que llevas en la mano", _j.inventario.contar("hoguera") == 0 and "hoguera" in _j.estaciones_cerca())
	await _dar(JOY_BUTTON_BACK)
	_ver("Select abre el mapa", _ui.mapa.abierto)
	var marcas: int = _p.mundo.marcas.size()
	await _dar(JOY_BUTTON_A)
	_ver("A pone una marca", _p.mundo.marcas.size() == marcas + 1)
	var zoom: float = _ui.mapa.zoom
	await _gatillo(JOY_AXIS_TRIGGER_RIGHT)
	_ver("RT acerca", _ui.mapa.zoom > zoom)
	await _gatillo(JOY_AXIS_TRIGGER_LEFT)
	await _foto("mapa")
	await _dar(JOY_BUTTON_X)
	_ver("X la quita", _p.mundo.marcas.size() == marcas)
	await _dar(JOY_BUTTON_B)
	_ver("B lo cierra", not _ui.mapa.abierto)
	var guia: bool = Ajustes.guia
	await _con_lb(_dar.bind(JOY_BUTTON_BACK))
	_ver("LB + Select enciende la flecha guía", Ajustes.guia != guia)
	Ajustes.guia = guia
	await _con_lb(_dar.bind(JOY_BUTTON_Y))
	_ver("LB + Y abre el diario", _ui.dialogo.visible)
	await _dar(JOY_BUTTON_B)
	_ver("y B lo cierra", not _ui.dialogo.visible)
	_j.inventario.casillas[0] = {"id": "lanza", "n": 1, "d": 50}
	_j.inventario.cambiado.emit()
	_j.aguante = 100.0
	await get_tree().create_timer(1.3).timeout
	await _con_lb(_gatillo.bind(JOY_AXIS_TRIGGER_RIGHT))
	_ver("LB + RT lanza la lanza", _j.inventario.contar("lanza") == 0)
	# La ficha de los tutoriales
	Tutorial.activos = true
	var t = _ui.tutorial
	t._mostrar("moverse")
	await _cuadros(5)
	_ver("la ficha enseña la palanca", "palanca derecha" in t._texto.text and "LB + B" in t._entendido.text and t.size.x <= 352.0)
	t._visible_t = 3.0
	await _foto("ficha")
	await _con_lb(_dar.bind(JOY_BUTTON_B))
	_ver("LB + B la da por entendida, sin agacharse", t.vistos.get("moverse") == "visto" and not _j.agachado)
	for id in Tutorial.datos():
		t._mostrar(id)
		for i in 3:
			t.visible = true
			t.reset_size()
			await get_tree().process_frame
		if t.size.x > 352.0 or t.size.y > 480.0 or "{" in t._texto.text:
			_ver("%s cabe con los botones del mando %s" % [id, t.size], false)
	t._mostrar("hacha")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_F12
	e.pressed = true
	Input.parse_input_event(e)
	await _cuadros()
	_ver("al volver al teclado la ficha cambia sola", not Ajustes.mando.activo and t._tapas.has("golpe") and t._entendido.text.begins_with("Intro"))
	t._quitar()
	Tutorial.activos = false
	await _dar(JOY_BUTTON_START)
	_ver("Start pone la pausa", get_tree().paused and _ui._pantallas["pausa"].visible)
	await _pulsar(_ui, "Guía de supervivencia")
	await _pulsar(_ui.guia_menu, "Vestimenta")
	_ver("la guía se maneja", _ui._pantallas["guia"].visible and _ui.guia_menu.categoria == "vestimenta")
	await _foto("guia")
	await _dar(JOY_BUTTON_B)
	await _dar(JOY_BUTTON_START)
	_ver("y otra vez sigue la partida", not get_tree().paused)
	# Soltar todo si se desconecta
	_eje(JOY_AXIS_LEFT_Y, -1.0)
	_boton(JOY_BUTTON_LEFT_SHOULDER, true)
	await _cuadros()
	Input.joy_connection_changed.emit(0, false)
	await _cuadros()
	_ver("si se desconecta, no se queda nada pulsado", Ajustes.direccion() == Vector2.ZERO and not Ajustes.pulsada("bloquear"))
