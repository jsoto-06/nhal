extends CanvasLayer
# Menú de inicio, opciones, pausa y lo que se ve encima del juego (aguante, hora, clima, imágenes por segundo).
# Solo hay botones que hacen algo de verdad.

signal nueva_partida
signal continuar
signal cargar
signal guardar
signal unirse(direccion: String)
signal abrir_red
signal al_menu
signal salir

const FONDO := Color("0b1411")
const HUESO := Color("e6e2d3")
const NIEBLA := Color("8fa39b")
const BIO := Color("7fd1b9")
const ASCUA := Color("e8b35a")
# La ayuda, página a página: título, teclas que se dibujan y explicación. Al añadir una mecánica, se añade aquí su página.
# Cada tecla es [acción de Ajustes o texto fijo, para qué sirve]; "barras" dibuja los indicadores del juego.
var serif := SystemFont.new()
var _raiz: Control
var _pantallas := {}
var _hud: Control
var _barra: ProgressBar
var _relleno: StyleBoxFlat
var _relleno_agotado: StyleBoxFlat
var _hora: Label
var _barras := {}
var _estados: Label
var _jefe: Label
var _sueno: ColorRect
var _muerte: ColorRect
var _texto_muerte: Label
var _fps: Label
var _bajo_agua: ColorRect
var _pista: Label
var _volver_a := "menu"
const Guardado := preload("res://nucleo/guardado.gd")
const Dialogo := preload("res://interfaz/dialogo.gd")
const PanelInventario := preload("res://interfaz/panel_inventario.gd")
const Mapa := preload("res://interfaz/mapa.gd")
const Guia := preload("res://interfaz/guia.gd")
var guia
var _btn_guia: Button
var _chk_sonido: Button
var mapa
var _abajo: VBoxContainer
var _chk_mini: Button

var panel
var dialogo
var _objetivo: Label
var _btn_cargar: Button
var _btn_nueva: Button
var _seguro_nueva := false  # ya ha pulsado una vez y se le ha avisado
var _btn_guardar: Button
var _btn_red: Button
var _direccion: LineEdit
var _error_red: Label
var _info_red: Label
var _red_info := []        # lo que dice _info_red: [identificador, lo que va dentro]
var _jugador: Node3D
var _mundo: Node3D
var _sens: HSlider
# Solo se enseñan los canales en los que ya suena algo: cada etapa del sonido añade los suyos.
const CON_SONIDO := ["Master", "Ambiente", "Efectos", "Criaturas", "Interfaz"]
var hay_musica := false    # la música provisional solo está en tu ordenador
var _volumenes := {}       # canal -> deslizador
var _idioma: OptionButton
var _calidad: OptionButton
var _chk_fps: Button
const SEGUNDOS_PARA_CONFIRMAR := 15.0
var _modo: OptionButton
var _resolucion: OptionButton
var _pantalla_antes := []  # [modo, resolución] que se recupera si no confirmas
var _cuenta := 0.0
var _texto_cuenta: Label
const Tutorial := preload("res://interfaz/tutorial.gd")
var tutorial
const GuiaSupervivencia := preload("res://interfaz/guia_supervivencia.gd")
var guia_menu
const Creditos := preload("res://interfaz/creditos.gd")
var _creditos
var _volver_guia := "pausa"
var _botones_mando := {}  # acción -> letrero con su botón del mando
var _botones_tecla := {}    # acción -> botón
var _capturando := ""       # la acción que espera una tecla
var _aviso_teclas: Label
var _volver_controles := "pausa"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	serif.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "serif"])
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.theme = _tema()
	add_child(_raiz)
	_construir_hud()

	var caja := _pantalla("menu", 0.0)
	caja.add_theme_constant_override("separation", 9)
	_titulo(caja, "Nhal", 96)
	_texto(caja, "menu.lema")
	_hueco(caja)
	_btn_cargar = _boton(caja, "menu.continuar_partida", func(): cargar.emit())
	_btn_nueva = _boton(caja, "menu.nueva_partida", _pulsar_nueva)
	_boton(caja, "menu.unirse", mostrar_unirse)
	_boton(caja, "menu.guia", func(): abrir_guia("menu"))
	_boton(caja, "menu.configuracion", func(): _abrir_opciones("menu"))
	_boton(caja, "menu.creditos", _abrir_creditos)
	_boton(caja, "menu.salir", func(): salir.emit())

	caja = _pantalla("unirse", 0.0)
	_titulo(caja, "unirse.titulo", 64)
	_texto(caja, "unirse.ayuda")
	_direccion = LineEdit.new()
	_direccion.placeholder_text = "192.168.1.20"
	_direccion.custom_minimum_size.x = 320
	_direccion.text_submitted.connect(func(t: String): unirse.emit(t))
	caja.add_child(_direccion)
	_error_red = _texto(caja, "")
	_boton(caja, "unirse.entrar", func(): unirse.emit(_direccion.text))
	_boton(caja, "comun.volver", mostrar_menu)

	caja = _pantalla("cargando", 0.0)
	_hueco(caja)
	_titulo(caja, "menu.cargando", 48)

	caja = _pantalla("pausa", 0.75, true)
	_titulo(caja, "pausa.titulo", 48).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boton(caja, "pausa.continuar", func(): continuar.emit())
	_btn_guardar = _boton(caja, "pausa.guardar", func(): guardar.emit())
	_boton(caja, "menu.guia", func(): abrir_guia("pausa"))
	_btn_guia = _boton(caja, "", alternar_guia)
	_boton(caja, "menu.configuracion", func(): _abrir_opciones("pausa"))
	_boton(caja, "pausa.controles", func(): _abrir_controles("pausa"))
	_btn_red = _boton(caja, "pausa.abrir_red", func(): abrir_red.emit())
	_info_red = _texto(caja, "")
	_info_red.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_red.add_theme_font_size_override("font_size", 16)
	_boton(caja, "pausa.al_menu", func(): al_menu.emit())
	_boton(caja, "pausa.salir", func(): salir.emit())

	guia_menu = GuiaSupervivencia.new(tutorial, serif)
	guia_menu.cerrar.connect(_cerrar_guia)
	_pantalla("guia", 0.96, true).add_child(guia_menu)
	_construir_controles()

	caja = _pantalla("creditos", 0.96, true)
	_titulo(caja, "menu.creditos", 48)
	_creditos = Creditos.new(serif)
	caja.add_child(_creditos)
	_boton(caja, "comun.volver", mostrar_menu)

	caja = _pantalla("opciones", 0.85, true)
	caja.custom_minimum_size.x = 540
	_titulo(caja, "menu.configuracion", 48)
	_idioma = OptionButton.new()
	for i in Ajustes.IDIOMAS:
		_idioma.add_item(i[1])
	_idioma.item_selected.connect(func(i: int): Ajustes.poner_idioma(Ajustes.IDIOMAS[i][0]); Ajustes.guardar())
	_opcion(caja, "opciones.idioma", _idioma)
	_sens = HSlider.new()
	_sens.min_value = 1.0
	_sens.max_value = 10.0
	_sens.step = 0.5
	_sens.value_changed.connect(func(v: float): Ajustes.sensibilidad = v)
	_sens.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_opcion(caja, "opciones.sensibilidad", _sens)
	_calidad = OptionButton.new()
	for n in ["opciones.baja", "opciones.media", "opciones.alta"]:
		_calidad.add_item(n)
	_calidad.tooltip_text = "opciones.calidad_ayuda"
	_calidad.item_selected.connect(func(i: int): Ajustes.calidad = i; Ajustes.aplicar())
	_opcion(caja, "opciones.calidad", _calidad)
	var interruptores := HBoxContainer.new()
	interruptores.add_theme_constant_override("separation", 10)
	caja.add_child(interruptores)
	_chk_fps = Button.new()
	_chk_fps.toggle_mode = true
	_chk_fps.toggled.connect(func(v: bool): Ajustes.mostrar_fps = v; _texto_fps())
	_chk_mini = Button.new()
	_chk_mini.toggle_mode = true
	_chk_mini.toggled.connect(func(v: bool): Ajustes.minimapa = v; _texto_fps())
	for b in [_chk_fps, _chk_mini]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 17)
		interruptores.add_child(b)
	_modo = OptionButton.new()
	for n in ["opciones.ventana", "opciones.sin_bordes", "opciones.completa"]:
		_modo.add_item(n)
	_opcion(caja, "opciones.modo", _modo)
	_resolucion = OptionButton.new()
	_opcion(caja, "opciones.resolucion", _resolucion)
	_boton(caja, "opciones.aplicar", _aplicar_pantalla)
	var otros := HBoxContainer.new()
	otros.add_theme_constant_override("separation", 10)
	caja.add_child(otros)
	_boton(otros, "opciones.sonido", func(): _mostrar("sonido")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton(otros, "pausa.controles", func(): _abrir_controles("opciones")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton(caja, "comun.volver", _cerrar_opciones)

	caja = _pantalla("sonido", 0.85, true)
	_titulo(caja, "opciones.sonido", 48)
	for c in Ajustes.CANALES:
		if c[0] in CON_SONIDO or (c[0] == "Música" and hay_musica):
			_deslizador_volumen(caja, c[0])
	_chk_sonido = Button.new()
	_chk_sonido.toggle_mode = true
	_chk_sonido.toggled.connect(func(v: bool): Ajustes.sonido_guia = v; _texto_fps())
	caja.add_child(_chk_sonido)
	_boton(caja, "comun.volver", _cerrar_sonido)

	caja = _pantalla("confirmar", 0.92, true)
	_titulo(caja, "opciones.se_ve_bien", 48).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto_cuenta = _texto(caja, "")
	_texto_cuenta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Primero el de volver: con la pantalla mal, un Enter a ciegas la recupera.
	_boton(caja, "opciones.deshacer", _deshacer_pantalla)
	_boton(caja, "opciones.mantener", _confirmar_pantalla)

	mostrar_menu()


func _deslizador_volumen(caja: Control, canal: String) -> void:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	caja.add_child(fila)
	_texto(fila, "sonido." + canal).custom_minimum_size.x = 240
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(v: float): Ajustes.poner_volumen(canal, v))
	s.drag_ended.connect(func(_cambiado: bool): guia._pitido.play())  # para oír cómo queda
	fila.add_child(s)
	_volumenes[canal] = s


# Empezar de cero pisa la partida guardada: hay que pulsar dos veces.
func _pulsar_nueva() -> void:
	if Guardado.existe() and not _seguro_nueva:
		_seguro_nueva = true
		_btn_nueva.text = "menu.nueva_seguro"
	else:
		nueva_partida.emit()


func mostrar_unirse(error := "") -> void:
	_error_red.text = error
	_hud.visible = false
	_mostrar("unirse")


func red_abierta(direcciones: Array, error := "") -> void:
	_btn_red.visible = error != ""
	_info_red.visible = true
	if error != "":
		_red_info = [error]
	elif direcciones.is_empty():
		_red_info = ["pausa.red_sin_direccion"]
	else:
		_red_info = ["pausa.red_abierta", direcciones]
	_texto_red()


func _texto_red() -> void:
	_info_red.text = "" if _red_info.is_empty() else (tr(_red_info[0]) if _red_info.size() == 1 else tr(_red_info[0]) % tr("comun.o").join(PackedStringArray(_red_info[1])))


func aviso_guardado(texto: String) -> void:
	_btn_guardar.text = texto
	panel.avisar(texto)


# Esc dentro de un submenú vuelve al anterior. Falso si no había ninguno abierto.
func atras() -> bool:
	if _pantallas["confirmar"].visible:
		_deshacer_pantalla()
	elif _pantallas["sonido"].visible:
		_cerrar_sonido()
	elif _pantallas["opciones"].visible:
		_cerrar_opciones()
	elif _pantallas["guia"].visible:
		_cerrar_guia()
	elif _pantallas["controles"].visible:
		_cerrar_controles()
	elif _pantallas["unirse"].visible or _pantallas["creditos"].visible:
		mostrar_menu()
	else:
		return false
	return true


func mostrar_menu() -> void:
	_btn_cargar.visible = Guardado.existe()
	_seguro_nueva = false
	_btn_nueva.text = "menu.nueva_partida"
	_hud.visible = false
	_mostrar("menu")


func mostrar_cargando() -> void:
	_hud.visible = false
	_mostrar("cargando")


func mostrar_juego(jugador: Node3D, mundo: Node3D) -> void:
	if jugador != _jugador:  # partida nueva: la red empieza cerrada
		_btn_red.visible = true
		_red_info = []
		_texto_red()
		_info_red.visible = false
	_jugador = jugador
	_mundo = mundo
	panel.conectar(jugador)
	mapa.conectar(jugador, mundo)
	guia.conectar(jugador, mundo)
	tutorial.conectar(jugador)
	if not mundo.historia.dialogo.is_connected(_hablar):
		mundo.historia.dialogo.connect(_hablar)
		dialogo.cerrar()
	_hud.visible = true
	_pista.visible = true
	_mostrar("")


func _hablar(lineas: Array) -> void:
	panel.cerrar()
	dialogo.mostrar(lineas)


# Para que la E o el clic que cierra el diálogo no haga nada más.
func _fin_dialogo() -> void:
	if is_instance_valid(_jugador):
		_jugador.descansar_entrada()


func mostrar_pausa() -> void:
	_btn_guardar.text = "pausa.guardar"
	var visita: bool = _jugador != null and _jugador.invitado
	_btn_guardar.visible = not visita
	if visita:
		_btn_red.visible = false
		_info_red.visible = true
		_red_info = ["pausa.visita"]
		_texto_red()
	_mostrar("pausa")


func _abrir_opciones(desde: String) -> void:
	_volver_a = desde
	_idioma.select(Ajustes.IDIOMAS.find_custom(func(i): return i[0] == Ajustes.idioma))
	_sens.set_value_no_signal(Ajustes.sensibilidad)
	_calidad.select(Ajustes.calidad)
	_chk_fps.set_pressed_no_signal(Ajustes.mostrar_fps)
	_chk_mini.set_pressed_no_signal(Ajustes.minimapa)
	_chk_sonido.set_pressed_no_signal(Ajustes.sonido_guia)
	for canal in _volumenes:
		_volumenes[canal].set_value_no_signal(Ajustes.volumen[canal])
	_texto_fps()
	_rellenar_pantalla()
	_mostrar("opciones")


func _rellenar_pantalla() -> void:
	_modo.select(Ajustes.modo_pantalla)
	_resolucion.clear()
	var lista := Ajustes.resoluciones()
	var actual: Vector2i = Ajustes.resolucion
	if actual == Vector2i.ZERO:
		actual = DisplayServer.window_get_size()
	for r in lista:
		_resolucion.add_item("%d × %d" % [r.x, r.y])
		_resolucion.set_item_metadata(_resolucion.item_count - 1, r)
	_resolucion.select(maxi(0, lista.find(actual)))


func _aplicar_pantalla() -> void:
	_pantalla_antes = [Ajustes.modo_pantalla, Ajustes.resolucion]
	Ajustes.modo_pantalla = _modo.selected
	Ajustes.resolucion = _resolucion.get_selected_metadata()
	Ajustes.aplicar_pantalla()
	_cuenta = SEGUNDOS_PARA_CONFIRMAR
	_mostrar("confirmar")


func _confirmar_pantalla() -> void:
	Ajustes.guardar()
	_rellenar_pantalla()
	_mostrar("opciones")


func _deshacer_pantalla() -> void:
	Ajustes.modo_pantalla = _pantalla_antes[0]
	Ajustes.resolucion = _pantalla_antes[1]
	Ajustes.aplicar_pantalla()
	_rellenar_pantalla()
	_mostrar("opciones")


func alternar_guia() -> void:
	Ajustes.guia = not Ajustes.guia
	Ajustes.guardar()
	_texto_guia()


func _si_no(v: bool) -> String:
	return tr("comun.si" if v else "comun.no")


# Lo fijo se traduce solo; aquí, lo que lleva algo dentro.
func _notification(que: int) -> void:
	if que == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_texto_fps()
		_texto_guia()
		_texto_red()


func _texto_guia() -> void:
	_btn_guia.text = tr("pausa.guiar") % _si_no(Ajustes.guia)


func _texto_fps() -> void:
	_chk_fps.text = tr("opciones.contador") % _si_no(Ajustes.mostrar_fps)
	_chk_mini.text = tr("opciones.minimapa") % _si_no(Ajustes.minimapa)
	_chk_sonido.text = tr("sonido.pitido") % _si_no(Ajustes.sonido_guia)


func _cerrar_sonido() -> void:
	Ajustes.guardar()
	_mostrar("opciones")


func _cerrar_opciones() -> void:
	Ajustes.guardar()
	_mostrar(_volver_a)


func _process(delta: float) -> void:
	if _pantallas["confirmar"].visible:
		_cuenta -= delta
		_texto_cuenta.text = tr_n("opciones.cuenta", "opciones.cuenta", maxi(0, ceili(_cuenta))) % maxi(0, ceili(_cuenta))
		if _cuenta <= 0.0:
			_deshacer_pantalla()
	_fps.visible = Ajustes.mostrar_fps
	# Con el minimapa, las barras suben para dejarle la esquina.
	var sube := 190.0 if Ajustes.minimapa else 0.0
	_abajo.offset_top = -168 - sube
	_abajo.offset_bottom = -16 - sube
	_estados.offset_top = -340 - sube
	_estados.offset_bottom = -178 - sube
	if mapa.abierto and (panel.esta_abierto() or dialogo.visible or (_jugador != null and _jugador.aviso_muerte > 0.0)):
		mapa.cerrar(not panel.esta_abierto())
	if not _hud.visible or _jugador == null or _mundo == null:
		return
	_fps.text = tr("opciones.fps") % Engine.get_frames_per_second()
	_barra.value = _jugador.aguante
	var cuerpo = _jugador.cuerpo
	for n in _barras:
		_barras[n].value = cuerpo.get(n)
	_estados.text = "\n".join(cuerpo.estados())
	_sueno.color.a = 0.0 if cuerpo.sueno >= 20.0 else 0.25 + 0.2 * sin(Time.get_ticks_msec() / 700.0)
	_muerte.visible = _jugador.aviso_muerte > 0.0
	_muerte.modulate.a = clampf(_jugador.aviso_muerte, 0.0, 1.0)
	_texto_muerte.text = _jugador.texto_muerte
	if _muerte.visible and panel.esta_abierto():
		panel.cerrar()
	_barra.add_theme_stylebox_override("fill", _relleno_agotado if _jugador.cansado else _relleno)
	_hora.text = "%s   %s" % [Reloj.texto_hora(), _mundo.texto_clima()]
	_hora.text += "\n" + _mundo.fauna.texto_viento()
	_jefe.text = _mundo.fauna.texto_jefe()
	_objetivo.text = "" if panel.esta_abierto() else Ajustes.con_teclas(_mundo.historia.texto_objetivo())
	# Con el mapa abierto va en la columna de su izquierda, por encima de los dibujos: si no, lo pisa.
	_objetivo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if mapa.abierto else TextServer.AUTOWRAP_OFF
	_objetivo.position.y = 14.0 if mapa.abierto else 52.0
	_objetivo.size = Vector2(mapa._marco().position.x - 40.0 if mapa.abierto else 0.0, 0.0)
	_bajo_agua.visible = _jugador.camara.global_position.y < 0.0
	_pista.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused and not panel.esta_abierto() and not mapa.abierto


# --- Piezas ---

func _construir_hud() -> void:
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_hud)

	_bajo_agua = ColorRect.new()
	_bajo_agua.color = Color(0.05, 0.25, 0.35, 0.45)
	_bajo_agua.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bajo_agua.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_bajo_agua)

	_sueno = ColorRect.new()
	_sueno.color = Color(0, 0, 0, 0)
	_sueno.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sueno.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_sueno)

	var abajo := VBoxContainer.new()
	abajo.anchor_top = 1.0
	abajo.anchor_bottom = 1.0
	abajo.offset_left = 24
	abajo.offset_top = -168
	abajo.offset_right = 320
	abajo.offset_bottom = -16
	abajo.alignment = BoxContainer.ALIGNMENT_END
	abajo.add_theme_constant_override("separation", 0)
	abajo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(abajo)
	_abajo = abajo
	_barras = {}
	for par in [["salud", Color("d8604a")], ["hambre", Color("b8863a")], ["sed", Color("4aa0d0")], ["calor", Color("e07a30")], ["sueno", Color("8a7ad0")]]:
		_barras[par[0]] = _fila_barra(abajo, "barra." + par[0], _caja(par[1], 4, 0))
	_barra = _fila_barra(abajo, "barra.aguante", _caja(ASCUA, 4, 0))
	_relleno = _caja(ASCUA, 4, 0)
	_relleno_agotado = _caja(Color("a85a4a"), 4, 0)

	_estados = _texto(_hud, "", ASCUA, false)
	_estados.anchor_top = 1.0
	_estados.anchor_bottom = 1.0
	_estados.offset_left = 24
	_estados.offset_top = -340
	_estados.offset_bottom = -178
	_estados.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_estados.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_estados.add_theme_constant_override("outline_size", 6)

	_hora = _texto(_hud, "", HUESO, false)
	_hora.anchor_left = 1.0
	_hora.anchor_right = 1.0
	_hora.offset_left = -440
	_hora.offset_right = -24
	_hora.offset_top = 20
	_hora.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hora.add_theme_font_size_override("font_size", 24)
	_hora.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_hora.add_theme_constant_override("outline_size", 6)

	_fps = _texto(_hud, "", NIEBLA, false)
	_fps.offset_left = 24
	_fps.offset_top = 20

	panel = PanelInventario.new()
	_hud.add_child(panel)

	guia = Guia.new()
	_hud.add_child(guia)

	mapa = Mapa.new()
	_hud.add_child(mapa)
	mapa.guia = guia

	tutorial = Tutorial.new()
	tutorial.interfaz = self
	_hud.add_child(tutorial)

	_jefe = _texto(_hud, "", HUESO, false)
	_jefe.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_jefe.offset_top = 134
	_jefe.offset_bottom = 168
	_jefe.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_jefe.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_jefe.add_theme_constant_override("outline_size", 6)

	_objetivo = _texto(_hud, "", HUESO, false)
	_objetivo.offset_left = 24
	_objetivo.offset_top = 52
	_objetivo.add_theme_font_size_override("font_size", 18)
	_objetivo.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_objetivo.add_theme_constant_override("outline_size", 6)

	dialogo = Dialogo.new()
	dialogo.al_cerrar = _fin_dialogo
	_raiz.add_child(dialogo)

	_muerte = ColorRect.new()
	_muerte.color = Color(0.02, 0.02, 0.02, 0.92)
	_muerte.set_anchors_preset(Control.PRESET_FULL_RECT)
	_muerte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_muerte.visible = false
	_hud.add_child(_muerte)
	_texto_muerte = _texto(_muerte, "", HUESO, false)
	_texto_muerte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_texto_muerte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto_muerte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_texto_muerte.add_theme_font_size_override("font_size", 30)

	_pista = _texto(_hud, "pantalla.clic_para_mirar", NIEBLA, false)
	_pista.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_pista.offset_top = -90
	_pista.offset_bottom = -60
	_pista.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pista.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_pista.add_theme_constant_override("outline_size", 6)


func _fila_barra(padre: Control, nombre: String, relleno: StyleBox) -> ProgressBar:
	var fila := HBoxContainer.new()
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(fila)
	var l := _texto(fila, nombre, HUESO, false)
	l.custom_minimum_size.x = 76
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.max_value = 100.0
	barra.custom_minimum_size = Vector2(190, 9)
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_theme_stylebox_override("background", _caja(Color("1b2a25"), 4, 0))
	barra.add_theme_stylebox_override("fill", relleno)
	fila.add_child(barra)
	return barra


func _tema() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	t.set_color("font_color", "Label", HUESO)
	t.set_stylebox("normal", "Button", _caja(BIO))
	t.set_stylebox("hover", "Button", _caja(BIO.lightened(0.15)))
	t.set_stylebox("pressed", "Button", _caja(BIO.darkened(0.2)))
	var foco := StyleBoxFlat.new()
	foco.draw_center = false
	foco.set_border_width_all(3)
	foco.border_color = HUESO
	foco.set_corner_radius_all(12)
	foco.set_expand_margin_all(4)
	t.set_stylebox("focus", "Button", foco)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", FONDO)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "OptionButton", HUESO)  # fondo oscuro: el texto, claro también con el foco
	t.set_stylebox("normal", "OptionButton", _caja(Color("1b2a25")))
	t.set_stylebox("hover", "OptionButton", _caja(Color("26382f")))
	t.set_stylebox("focus", "OptionButton", foco)
	return t


func _caja(color: Color, radio := 10, relleno := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radio)
	s.content_margin_left = 18 * relleno
	s.content_margin_right = 18 * relleno
	s.content_margin_top = 9 * relleno
	s.content_margin_bottom = 9 * relleno
	return s


func _construir_controles() -> void:
	var caja := _pantalla("controles", 0.92, true)
	caja.custom_minimum_size.x = 760
	_titulo(caja, "pausa.controles", 48)
	_texto(caja, "controles.ayuda").add_theme_font_size_override("font_size", 16)
	var zona := ScrollContainer.new()
	zona.custom_minimum_size.y = 370
	zona.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	zona.follow_focus = true
	caja.add_child(zona)
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 4)
	zona.add_child(lista)
	for a in Ajustes.ACCIONES:
		var fila := HBoxContainer.new()
		lista.add_child(fila)
		var nombre := _texto(fila, "accion." + a[0], HUESO, false)
		nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nombre.add_theme_font_size_override("font_size", 18)
		var b := _boton(fila, "", _capturar.bind(a[0]))
		b.custom_minimum_size.x = 300
		b.add_theme_font_size_override("font_size", 17)
		_botones_tecla[a[0]] = b
		var del_mando := _texto(fila, "", NIEBLA, false)
		_botones_mando[a[0]] = del_mando
		del_mando.custom_minimum_size.x = 130
		del_mando.add_theme_font_size_override("font_size", 16)
		del_mando.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso_teclas = _texto(caja, "", ASCUA)
	_aviso_teclas.add_theme_font_size_override("font_size", 16)
	_boton(caja, "controles.restaurar", _restaurar_teclas)
	_boton(caja, "comun.volver", _cerrar_controles)


func _abrir_controles(desde: String) -> void:
	_volver_controles = desde
	_aviso_teclas.text = ""
	_pintar_teclas()
	_mostrar("controles")


func _cerrar_controles() -> void:
	_capturando = ""
	if _volver_controles == "opciones":
		_abrir_opciones(_volver_a)
	else:
		_mostrar(_volver_controles)


func _pintar_teclas() -> void:
	for accion in _botones_mando:
		_botones_mando[accion].text = Ajustes.mando.boton(accion)
	for accion in _botones_tecla:
		var nombres: Array = Ajustes.teclas[accion].map(func(k): return Ajustes.nombre_de(k))
		_botones_tecla[accion].text = tr("controles.pulsa") if accion == _capturando else (tr("controles.sin_tecla") if nombres.is_empty() else tr("comun.o_lista").join(PackedStringArray(nombres)))


func _capturar(accion: String) -> void:
	_capturando = accion
	_aviso_teclas.text = "controles.esperando"
	_pintar_teclas()


func _input(e: InputEvent) -> void:
	if _capturando == "" or not (e is InputEventKey) or not e.pressed or e.echo or (e.device == Ajustes.mando.MIO and e.physical_keycode != KEY_ESCAPE):
		return
	get_viewport().set_input_as_handled()
	var k: int = e.physical_keycode
	if k == KEY_ESCAPE:
		_aviso_teclas.text = ""
	elif k in Ajustes.FIJAS:
		_aviso_teclas.text = tr("controles.reservada") % Ajustes.nombre_de(k)
		return
	else:
		var otras := Ajustes.asignar(_capturando, k)
		_aviso_teclas.text = "" if otras.is_empty() else tr("controles.conflicto").format({"tecla_usada": Ajustes.nombre_de(k), "acciones": tr("controles.entre_acciones").join(PackedStringArray(otras))})
		Ajustes.guardar()
	_capturando = ""
	_pintar_teclas()


func _restaurar_teclas() -> void:
	_capturando = ""
	Ajustes.restaurar_teclas()
	Ajustes.guardar()
	_aviso_teclas.text = "controles.restaurados"
	_pintar_teclas()


func _abrir_creditos() -> void:
	_creditos.escribir(get("hay_musica") == true)
	_mostrar("creditos")
	_creditos.grab_focus.call_deferred()  # así se lee con las flechas o la cruceta; se sale con Esc o B


func abrir_guia(desde: String) -> void:
	_volver_guia = desde
	guia_menu.abrir()
	_mostrar("guia")
	guia_menu.enfocar.call_deferred()  # después del primer botón, que lo enfoca _mostrar


func _cerrar_guia() -> void:
	_mostrar(_volver_guia)


# Una pantalla: fondo a toda la ventana y una columna, a la izquierda o centrada. "opacidad" 0 usa un degradado opaco.
func _pantalla(nombre: String, opacidad: float, centrada := false) -> VBoxContainer:
	var fondo: Control
	if opacidad <= 0.0:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color("14231d"), FONDO])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill_from = Vector2(0.2, 0.0)
		tex.fill_to = Vector2(0.8, 1.0)
		var imagen := TextureRect.new()
		imagen.texture = tex
		imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagen.stretch_mode = TextureRect.STRETCH_SCALE
		fondo = imagen
	else:
		var color := ColorRect.new()
		color.color = Color(FONDO, opacidad)
		fondo = color
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	_raiz.add_child(fondo)
	var margen: Container = CenterContainer.new() if centrada else MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	if not centrada:
		for lado in ["left", "top", "right", "bottom"]:
			margen.add_theme_constant_override("margin_" + lado, 64)
	fondo.add_child(margen)
	var caja := VBoxContainer.new()
	caja.custom_minimum_size.x = 440 if centrada else 520
	caja.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	caja.add_theme_constant_override("separation", 10 if centrada else 14)
	margen.add_child(caja)
	_pantallas[nombre] = fondo
	return caja


func _mostrar(nombre: String) -> void:
	for n in _pantallas:
		_pantallas[n].visible = n == nombre
	if nombre == "pausa":
		_texto_guia()
	if nombre != "" and nombre != "unirse":  # el primer botón, listo para flechas y Enter
		var botones: Array = _pantallas[nombre].find_children("*", "Button", true, false)
		for b in botones:
			if b.visible:
				b.grab_focus.call_deferred()
				break


func _titulo(caja: Control, texto: String, tam: int) -> Label:
	var l := _texto(caja, texto, HUESO)
	l.add_theme_font_override("font", serif)
	l.add_theme_font_size_override("font_size", tam)
	return l


func _texto(caja: Control, texto: String, color := NIEBLA, ajustar := true) -> Label:
	var l := Label.new()
	l.text = texto
	if ajustar:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_child(l)
	return l


# Una fila de la configuración: su nombre a la izquierda y con qué se cambia a la derecha.
func _opcion(caja: Control, nombre: String, control: Control) -> void:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	caja.add_child(fila)
	_texto(fila, nombre).custom_minimum_size.x = 225
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(control)


func _hueco(caja: Control) -> void:
	var h := Control.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	caja.add_child(h)


func _boton(caja: Control, texto: String, accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.pressed.connect(accion)
	caja.add_child(b)
	return b
