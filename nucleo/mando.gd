extends Node
# El mando. Traduce sus botones a las mismas órdenes que dan el teclado y el ratón, así todo lo que se puede hacer
# con ellos se puede hacer con él. Jugando, cada botón es una acción; en los menús, la palanca izquierda mueve el puntero,
# la cruceta salta de un botón a otro y A pulsa. shortcut: los botones no se cambian; hacerlo cuando alguien lo pida.

signal cambio                # se ha cogido o soltado el mando: los avisos enseñan otros botones

const MIO := 77              # el "aparato" de las órdenes que salen de aquí, para no confundirlas con las de verdad
const CODIGOS := 0x700000    # una tecla inventada por acción: no dependen de las que tengas puestas
const LT := 100
const RT := 101
const MUERTA := 0.2          # lo que se mueve una palanca sin querer
const GIRO := 950.0          # píxeles de ratón por segundo con la palanca a tope
const PUNTERO := 900.0
const FLECHAS := {JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}
const NOMBRES := {"avanzar": "L ↑", "retroceder": "L ↓", "izquierda": "L ←", "derecha": "L →", "correr": "L3", "saltar": "A", "agacharse": "B",
	"interactuar": "X", "inventario": "Y", "construir": "mando.cruceta ↑", "piezas": "Y", "girar": "RB", "cambiar": "LB + X", "material": "mando.cruceta ↓",
	"mejorar": "LB + RT", "reparar": "LB + RB", "colocar": "mando.cruceta ↓", "bloquear": "LB", "tirar": "RB", "esquivar": "RB", "lanzar": "LB + RT",
	"troton": "R3", "diario": "LB + Y", "mapa": "Select", "guiar": "LB + Select", "pausa": "Start"}
# Lo que no es una tecla: [con teclado y ratón, con mando].
const GESTOS := {"mirar": ["gesto.raton", "R"], "golpe": ["gesto.clic", "RT"], "fuerte": ["gesto.clic_derecho", "LT"], "rueda": ["gesto.rueda", "← →"],
	"pulsar": ["gesto.clic", "A"], "segundo": ["gesto.clic_derecho", "X"], "acercar": ["gesto.rueda", "gesto.lt_y_rt"], "atras": ["Esc", "B"], "seguir": ["gesto.intro_o_clic", "A"],
	"pasar": ["gesto.mayusculas_clic", "LB"], "entendido": ["tecla.intro", "LB + B"], "con_mirar": ["gesto.el_raton", "gesto.la_palanca"],
	"si_no_gira": ["gesto.si_no_gira", ""], "arrastrar": ["gesto.arrastra", "gesto.sujeta"],
	"la_barra": ["gesto.teclas_barra", "gesto.cruceta_barra"]}
const PLAYSTATION := {"A": "mando.cruz", "B": "mando.circulo", "X": "mando.cuadrado", "Y": "mando.triangulo", "LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2", "Start": "Options", "Select": "Share"}

var activo := false          # si lo último que has tocado es el mando
var jugador = null
var dialogo = null
var atento := true           # la ventana del juego está delante
var _de_sony := false
var _codigos := {}           # acción -> su tecla inventada
var _ejes := {}
var _soltar := {}            # botón pulsado -> lo que hay que soltar con él
var _corriendo := false
var _agachado := false
var _jugaba := false
var _cursor := Vector2.ZERO
var _movido := -1.0          # cuándo se colocó el puntero: el movimiento que llega después es suyo, no tuyo
var _repetir := 0.0
var _rodar := 0.0
var _teclado: CanvasLayer
var _campo: LineEdit


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in get_parent().ACCIONES:
		_codigos[a[0]] = CODIGOS + _codigos.size()
	Input.joy_connection_changed.connect(func(_cual, esta):
		if not esta:
			soltar_todo())


func _notification(que: int) -> void:
	if que == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.get_cmdline_user_args().is_empty():
		atento = false
		soltar_todo()
	elif que == NOTIFICATION_APPLICATION_FOCUS_IN:
		atento = true


func codigo(accion: String) -> int:
	return _codigos[accion]


# Cómo se llama lo que hay que pulsar para "que": una acción o un gesto.
func nombre(que: String) -> String:
	if not GESTOS.has(que):
		return boton(que)
	var n: String = GESTOS[que][int(activo)]
	n = tr(n) if n != "" else ""
	return _de_este_mando(n) if activo and not que.begins_with("con_") else n


# El botón o los botones del mando que hacen una acción.
func boton(accion: String) -> String:
	return "← →" if accion.begins_with("barra_") else _de_este_mando(NOMBRES[accion])


func _de_este_mando(n: String) -> String:
	return " ".join(PackedStringArray(Array(n.split(" ")).map(func(p): return tr(PLAYSTATION.get(p, p) if _de_sony else p))))


func izquierda() -> Vector2:
	return _palanca(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)


# Si la palanca izquierda está empujada hacia donde lleva esa acción.
func empuja(accion: String) -> bool:
	if not activo:
		return false
	var v := izquierda()
	match accion:
		"avanzar": return v.y < -0.4
		"retroceder": return v.y > 0.4
		"izquierda": return v.x < -0.4
		"derecha": return v.x > 0.4
	return false


func _palanca(x: int, y: int) -> Vector2:
	var v := Vector2(_ejes.get(x, 0.0), _ejes.get(y, 0.0))
	return Vector2.ZERO if v.length() < MUERTA else v.limit_length(1.0)


func soltar_todo() -> void:
	_ejes.clear()
	for b in _soltar.keys():
		_boton(b, false)
	if _corriendo:
		_correr(false)
	if _agachado:
		_agachar(false)


func _poner_activo(si: bool) -> void:
	if si != activo:
		activo = si
		if not si:
			soltar_todo()
			cerrar_teclado()
		cambio.emit()


# Con el ratón suelto se maneja el puntero; también mientras habla alguien.
func _jugando() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not get_tree().paused and not (is_instance_valid(dialogo) and dialogo.visible)


func _input(e: InputEvent) -> void:
	if e.device == MIO:
		return
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		if atento:
			_del_mando(e)
	elif e is InputEventMouseMotion:
		if Time.get_ticks_msec() / 1000.0 - _movido < 0.25:
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_cursor = e.position
		if e.relative.length() > 3.0:
			_poner_activo(false)
	elif e is InputEventMouseButton or e is InputEventKey:
		_poner_activo(false)


func _del_mando(e: InputEvent) -> void:
	var boton := e as InputEventJoypadButton
	if boton:
		_reconocer(e.device)
		_boton(boton.button_index, boton.pressed)
		return
	_ejes[e.axis] = e.axis_value
	if absf(e.axis_value) > 0.5:
		_reconocer(e.device)
	if e.axis == JOY_AXIS_TRIGGER_LEFT or e.axis == JOY_AXIS_TRIGGER_RIGHT:
		var gatillo := LT if e.axis == JOY_AXIS_TRIGGER_LEFT else RT
		if e.axis_value > 0.5 or e.axis_value < 0.3:
			_boton(gatillo, e.axis_value > 0.5)


func _reconocer(cual: int) -> void:
	var como := Input.get_joy_name(cual).to_lower()
	_de_sony = "ps3" in como or "ps4" in como or "ps5" in como or "dualshock" in como or "dualsense" in como or "sony" in como
	_poner_activo(true)


func _process(delta: float) -> void:
	if not activo:
		return
	var jugando := _jugando()
	if jugando:
		var r := _palanca(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		if r != Vector2.ZERO:
			_mover(r * r.length() * GIRO * delta, _cursor)
		if _corriendo and izquierda().length() < 0.3:
			_correr(false)
	elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# Sin nada abierto no hace falta el clic que pide el ratón para empezar a mirar.
		if atento and is_instance_valid(jugador) and jugador.is_inside_tree() and not jugador.ui_abierta and not get_tree().paused and not dialogo.visible:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if _jugaba:  # se acaba de abrir algo: el puntero, en medio
			_llevar(get_viewport().get_visible_rect().get_center())
		var l := izquierda()
		if l != Vector2.ZERO:
			_llevar(_cursor + l * l.length() * PUNTERO * delta)
		_rodar -= delta
		var alto := _palanca(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y).y
		if absf(alto) > 0.4 and _rodar <= 0.0:
			_rodar = 0.1
			_toque_raton(MOUSE_BUTTON_WHEEL_DOWN if alto > 0.0 else MOUSE_BUTTON_WHEEL_UP)
		for b in FLECHAS:
			if _soltar.has(b):
				_repetir -= delta
				if _repetir <= 0.0:
					_repetir = 0.12
					_saltar_hacia(FLECHAS[b])
		_escuchar_desplegables()
	_jugaba = jugando


# --- Los botones ---

func _boton(b: int, abajo: bool) -> void:
	if not abajo:
		var pendientes: Array = _soltar.get(b, [])
		_soltar.erase(b)
		for f in pendientes:
			f.call()
	elif not _soltar.has(b):
		_soltar[b] = []
		if _jugando():
			_en_juego(b)
		else:
			_en_menu(b)


func _en_juego(b: int) -> void:
	var lb := b != JOY_BUTTON_LEFT_SHOULDER and _soltar.has(JOY_BUTTON_LEFT_SHOULDER)
	var hay := is_instance_valid(jugador)
	var obra: bool = hay and jugador.construir
	match b:
		RT:
			if lb and obra:
				_toque("mejorar")
			elif lb and hay and jugador._id_en_mano().begins_with("lanza"):
				_toque("lanzar")
			else:
				_mantener_raton(b, MOUSE_BUTTON_LEFT)
		LT: _mantener_raton(b, MOUSE_BUTTON_RIGHT)
		JOY_BUTTON_A: _mantener(b, "saltar")
		JOY_BUTTON_B:
			if lb:
				_toque_intro()
			elif obra:
				_toque("construir")
			elif hay and jugador.volando:
				_mantener(b, "agacharse")
			else:
				_agachar(not _agachado)
		JOY_BUTTON_X:
			if lb and obra:
				_toque("cambiar")
			else:
				_mantener(b, "interactuar")
		JOY_BUTTON_Y: _toque("diario" if lb else ("piezas" if obra else "inventario"))
		JOY_BUTTON_LEFT_SHOULDER:
			if not obra:
				_mantener(b, "bloquear")
		JOY_BUTTON_RIGHT_SHOULDER: _toque("esquivar" if not obra else ("reparar" if lb else "girar"))
		JOY_BUTTON_DPAD_UP: _toque("construir")
		JOY_BUTTON_DPAD_DOWN: _toque("material" if obra else "colocar")
		JOY_BUTTON_DPAD_LEFT: _toque_raton(MOUSE_BUTTON_WHEEL_UP)
		JOY_BUTTON_DPAD_RIGHT: _toque_raton(MOUSE_BUTTON_WHEEL_DOWN)
		JOY_BUTTON_LEFT_STICK: _correr(true)
		JOY_BUTTON_RIGHT_STICK: _toque("troton")
		JOY_BUTTON_BACK: _toque("guiar" if lb else "mapa")
		JOY_BUTTON_START: _toque("pausa")


func _en_menu(b: int) -> void:
	match b:
		JOY_BUTTON_A:
			_mantener_raton(b, MOUSE_BUTTON_LEFT)
			var debajo := get_viewport().gui_get_hovered_control()
			if debajo is LineEdit:
				_abrir_teclado.call_deferred(debajo)
		JOY_BUTTON_X: _toque_raton(MOUSE_BUTTON_RIGHT)
		JOY_BUTTON_Y: _toque("inventario")
		JOY_BUTTON_B, JOY_BUTTON_START:
			if _teclado:
				cerrar_teclado()
			else:
				_tecla(KEY_ESCAPE, true)
				_tecla(KEY_ESCAPE, false)
		JOY_BUTTON_LEFT_SHOULDER: _toque_raton(MOUSE_BUTTON_LEFT, true)
		JOY_BUTTON_RIGHT_SHOULDER: _toque("tirar")
		JOY_BUTTON_BACK: _toque("mapa")
		RT: _toque_raton(MOUSE_BUTTON_WHEEL_UP)
		LT: _toque_raton(MOUSE_BUTTON_WHEEL_DOWN)
		_:
			if FLECHAS.has(b):
				_repetir = 0.4
				_saltar_hacia(FLECHAS[b])


func _agachar(si: bool) -> void:
	_agachado = si
	_tecla(codigo("agacharse"), si)


func _correr(si: bool) -> void:
	_corriendo = si
	_tecla(codigo("correr"), si)


# --- Las órdenes ---

func _tecla(k: int, abajo: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k as Key
	if k < CODIGOS:
		e.keycode = k as Key  # Esc e Intro son teclas de verdad: también las entienden los desplegables
	e.pressed = abajo
	_mandar(e)


func _toque(accion: String) -> void:
	_tecla(codigo(accion), true)
	_tecla(codigo(accion), false)


func _toque_intro() -> void:
	_tecla(KEY_ENTER, true)
	_tecla(KEY_ENTER, false)


func _mantener(b: int, accion: String) -> void:
	_tecla(codigo(accion), true)
	_soltar[b].append(_tecla.bind(codigo(accion), false))


func _pulsar_raton(cual: int, abajo: bool, mayusculas := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = cual as MouseButton
	e.pressed = abajo
	e.shift_pressed = mayusculas
	e.position = _cursor
	e.global_position = _cursor
	e.button_mask = (1 << (cual - 1)) as MouseButtonMask if abajo else 0 as MouseButtonMask
	_mandar(e)


func _toque_raton(cual: int, mayusculas := false) -> void:
	_pulsar_raton(cual, true, mayusculas)
	_pulsar_raton(cual, false, mayusculas)


func _mantener_raton(b: int, cual: int) -> void:
	_pulsar_raton(cual, true)
	_soltar[b].append(_pulsar_raton.bind(cual, false))


func _mover(cuanto: Vector2, donde: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = donde
	e.global_position = donde
	e.relative = cuanto
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if _soltar.has(JOY_BUTTON_A) and not _jugando() else 0 as MouseButtonMask
	_mandar(e)


func _mandar(e: InputEvent) -> void:
	e.device = MIO
	Input.parse_input_event(e.xformed_by(get_viewport().get_final_transform()) if e is InputEventMouse else e)


func _llevar(donde: Vector2) -> void:
	var pantalla := get_viewport().get_visible_rect()
	donde = donde.clamp(pantalla.position, pantalla.end - Vector2.ONE)
	var cuanto := donde - _cursor
	_cursor = donde
	_mover(cuanto, donde)
	if DisplayServer.get_name() != "headless":
		_movido = Time.get_ticks_msec() / 1000.0
		get_viewport().warp_mouse(donde)


# Un desplegable abierto se queda con todo lo que se pulsa: hay que escucharlo a él. La cruceta ya la entiende.
func _escuchar_desplegables() -> void:
	for v in get_viewport().get_embedded_subwindows():
		if v is PopupMenu and not v.window_input.is_connected(_en_desplegable.bind(v)):
			v.window_input.connect(_en_desplegable.bind(v))


func _en_desplegable(e: InputEvent, lista: PopupMenu) -> void:
	if e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_A and lista.get_focused_item() >= 0:
			var i := lista.get_focused_item()
			lista.hide()
			lista.index_pressed.emit(i)
			lista.id_pressed.emit(lista.get_item_id(i))
		elif e.button_index == JOY_BUTTON_B:
			lista.hide()
	elif e is InputEventJoypadButton or e is InputEventJoypadMotion:
		_del_mando(e)


# --- La cruceta en los menús ---

func _saltar_hacia(dir: Vector2) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	var debajo := get_viewport().gui_get_hovered_control()
	if debajo is Slider and dir.x != 0.0:
		debajo.value += dir.x * maxf(debajo.step, (debajo.max_value - debajo.min_value) / 20.0)
		return
	var mejor: Control = null
	var menos := INF
	for c: Control in _pulsables():
		var r := c.get_global_rect()
		if r.has_point(_cursor):
			continue
		var cerca := _cursor.clamp(r.position, r.end)
		var lejos := (cerca - _cursor).dot(dir)
		if lejos <= 0.0:  # tiene que empezar más allá: lo que ocupa toda la fila de abajo no está "a la derecha"
			continue
		var torcido := absf((cerca - _cursor).dot(dir.orthogonal()))
		if lejos + torcido * 3.0 < menos:
			menos = lejos + torcido * 3.0
			mejor = c
	if mejor == null:
		return
	var padre := mejor.get_parent()
	while padre is Control:
		if padre is ScrollContainer:
			padre.ensure_control_visible(mejor)
			await get_tree().process_frame
			break
		padre = padre.get_parent()
	if is_instance_valid(mejor):
		_llevar(mejor.get_global_rect().get_center())


# Lo que se puede pulsar ahora, en el orden en que se dibuja: algo que tapa toda la pantalla quita lo de debajo.
func _pulsables() -> Array:
	var todos := []
	_reunir(_teclado if _teclado else get_tree().root, get_viewport().get_visible_rect(), todos)
	return todos


func _reunir(n: Node, pantalla: Rect2, todos: Array) -> void:
	for h in n.get_children():
		if h is Node3D or h is Viewport or (h is CanvasItem or h is CanvasLayer) and not h.visible:
			continue
		var c := h as Control
		if c and c.mouse_filter == Control.MOUSE_FILTER_STOP:
			if c.get_global_rect().grow(1.0).encloses(pantalla):
				todos.clear()
			elif c is BaseButton and not c.disabled or c is Slider or c is LineEdit or c.has_method("_get_drag_data"):
				todos.append(c)
		_reunir(h, pantalla, todos)


# --- Escribir ---

func _abrir_teclado(campo: LineEdit) -> void:
	cerrar_teclado()
	_campo = campo
	_teclado = CanvasLayer.new()
	_teclado.layer = 120
	add_child(_teclado)
	var fondo := ColorRect.new()
	fondo.color = Color(0.03, 0.06, 0.05, 0.92)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_teclado.add_child(fondo)
	var con_tema: Node = campo
	while con_tema is Control and con_tema.theme == null:
		con_tema = con_tema.get_parent()
	if con_tema is Control:
		fondo.theme = con_tema.theme
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 14)
	centro.add_child(caja)
	var puesto := Label.new()
	puesto.text = campo.text
	puesto.custom_minimum_size.y = 40
	puesto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	puesto.add_theme_font_size_override("font_size", 28)
	caja.add_child(puesto)
	var rejilla := GridContainer.new()
	rejilla.columns = 10
	caja.add_child(rejilla)
	for letra in "1234567890qwertyuiopasdfghjklñzxcvbnm.:-":
		_letra(rejilla, letra, func(): _escribir(letra), puesto, 58)
	var abajo := HBoxContainer.new()
	abajo.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.add_child(abajo)
	_letra(abajo, "tecla.espacio", func(): _escribir(" "), puesto, 180)
	_letra(abajo, "mando.borrar", func(): _campo.text = _campo.text.left(-1), puesto, 180)
	_letra(abajo, "mando.listo", cerrar_teclado, puesto, 180)


func _letra(padre: Control, texto: String, al_pulsar: Callable, puesto: Label, ancho: int) -> void:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(ancho, 54)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		if is_instance_valid(_campo):
			al_pulsar.call()
			if is_instance_valid(_campo):
				puesto.text = _campo.text)
	padre.add_child(b)


func _escribir(letra: String) -> void:
	if _campo.max_length == 0 or _campo.text.length() < _campo.max_length:
		_campo.text += letra


func cerrar_teclado() -> void:
	if _teclado:
		_teclado.queue_free()
		_teclado = null
	_campo = null
