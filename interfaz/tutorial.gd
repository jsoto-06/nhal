extends PanelContainer
# Los tutoriales: una ficha pequeña a la derecha, de una en una, que no detiene el juego. Los textos están en
# datos/tutoriales.json, en el orden en que se enseñan; aquí se decide cuándo toca cada uno y cuándo se da por aprendido.
# Lo aprendido se guarda en este ordenador, aparte de la partida: cada jugador tiene lo suyo, también de visita.

const Objetos := preload("res://sistemas/objetos.gd")
const Recetas := preload("res://sistemas/recetas.gd")
const HUESO := Color("e6e2d3")
const NIEBLA := Color("8fa39b")
const BIO := Color("7fd1b9")
const ASCUA := Color("e8b35a")
const ENTRE_FICHAS := 5.0    # segundos de descanso entre una y otra de la introducción
const ENTRE_GUIAS := 25.0     # y entre las de los descubrimientos, que pueden llegar muchos juntos
const LECTURA := 16.0        # lo que dura en pantalla la guía de un descubrimiento
const A_LA_VISTA := 24.0     # a esta distancia se reconoce a un animal
const PACIENCIA := 40.0      # si no haces lo que pide, se da por leída y se quita
const CALMA := 8.0           # segundos sin daño para volver a enseñar nada
const MINIMO := 2.0          # lo que tiene que verse al menos para contar como vista
const AMENAZAS := ["embestir", "aviso", "alerta", "perseguir", "abierta", "concha", "pelear"]
# Lo que, si ya lo has hecho por tu cuenta, no hace falta explicar
const SE_NOTA := ["recoger", "mochila", "fabricar", "construir"]

static var ruta := "user://tutoriales.cfg" if OS.get_cmdline_user_args().is_empty() else "user://tutoriales_pruebas.cfg"
static var activos := OS.get_cmdline_user_args().is_empty()  # en las pruebas no se cruzan; la suya los enciende
static var _datos := {}
static var carpeta_videos := "res://arte/videos"

var interfaz                 # para saber si hay algo abierto
var jugador
var vistos := {}             # id -> "visto" (se enseñó), "sabido" (lo hiciste antes) o "hallado" (descubierto con las fichas apagadas)
var automaticos := true      # si las fichas salen solas en pantalla
var actual := ""
var _visible_t := 0.0        # segundos que se ha visto la de ahora
var _descanso := 2.0
var _jugado := 0.0
var _salud := 100.0
var _sin_dano := CALMA
var _cosas := 0
var _seleccion := 0
var _mirada := Vector2.ZERO
var _hechos := {}            # lo que ha hecho el jugador en esta partida (jugador.hace)
var _avistados := {}         # especies vistas: su guía puede esperar a que pase el peligro
var _ya := {}                # lo que ya conocía esta partida al cargarla: no se le explica ahora, pero sí en otra nueva
var _tapas := {}             # acción -> su recuadro, para encenderlo al usarla
var _usadas := {}
var _plazo := 0.0
var _foto: TextureRect
var _video: VideoStreamPlayer
var _icono: TextureRect
var _titulo: Label
var _texto: Label
var _teclas: HBoxContainer
var _entendido: Label


static func datos() -> Dictionary:
	if _datos.is_empty():
		_datos = JSON.parse_string(FileAccess.get_file_as_string("res://datos/tutoriales.json"))
	return _datos


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	custom_minimum_size.x = 350
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.043, 0.08, 0.067, 0.9)
	estilo.border_color = BIO
	estilo.border_width_left = 4
	estilo.set_corner_radius_all(6)
	estilo.set_content_margin_all(16)
	add_theme_stylebox_override("panel", estilo)
	var caja := VBoxContainer.new()
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_theme_constant_override("separation", 10)
	add_child(caja)
	_foto = TextureRect.new()
	_foto.custom_minimum_size = Vector2(318, 119)
	_foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_child(_foto)
	_video = crear_video(_foto)
	var cabecera := HBoxContainer.new()
	cabecera.add_theme_constant_override("separation", 12)
	caja.add_child(cabecera)
	_icono = TextureRect.new()
	_icono.custom_minimum_size = Vector2(52, 52)
	_icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cabecera.add_child(_icono)
	_titulo = _etiqueta(cabecera, ASCUA, 22)
	_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_titulo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_texto = _etiqueta(caja, HUESO, 17)
	_teclas = HBoxContainer.new()
	_teclas.add_theme_constant_override("separation", 8)
	caja.add_child(_teclas)
	_entendido = _etiqueta(caja, NIEBLA, 13)
	Ajustes.mando.cambio.connect(func(): if actual != "": _escribir_ficha(actual))
	visible = false
	cargar()


static func _etiqueta(padre: Control, color: Color, tam: int) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", tam)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(l)
	return l


# --- La memoria ---

func cargar() -> void:
	vistos.clear()
	var cfg := ConfigFile.new()
	if cfg.load(ruta) == OK and cfg.has_section("tutoriales"):
		for id in cfg.get_section_keys("tutoriales"):
			vistos[id] = str(cfg.get_value("tutoriales", id))
	automaticos = bool(cfg.get_value("opciones", "automaticos", true))


func _apuntar(id: String, como: String) -> void:
	vistos[id] = como
	guardar()


func guardar() -> void:
	var cfg := ConfigFile.new()
	for v in vistos:
		cfg.set_value("tutoriales", v, vistos[v])
	cfg.set_value("opciones", "automaticos", automaticos)
	cfg.save(ruta)


# Lo que falta por enseñar: ni visto ni sabido. Lo hallado con las fichas apagadas sigue pendiente.
func _pendiente(id: String) -> bool:
	return vistos.get(id, "hallado") == "hallado"


# En la guía del menú: la introducción siempre; lo demás, cuando se descubre.
func se_puede_leer(id: String) -> bool:
	return not datos()[id].has("cuando") or vistos.has(id) or _ya.has(id)


func poner_automaticos(si: bool) -> void:
	automaticos = si
	if not si:
		_quitar()
	guardar()


# Vuelve a enseñar la introducción desde el principio, sin tocar lo descubierto.
func repetir_introduccion() -> void:
	for id in datos():
		if not datos()[id].has("cuando"):
			vistos.erase(id)
	automaticos = true
	_empezar()
	guardar()


# Como si fuera la primera vez que juegas.
func olvidar() -> void:
	vistos.clear()
	_ya.clear()
	_empezar()
	guardar()


func _quitar() -> void:
	actual = ""
	visible = false


func _empezar() -> void:
	_quitar()
	_descanso = 2.0
	_jugado = 0.0
	_hechos.clear()
	_avistados.clear()


# --- Cuándo ---

func conectar(j) -> void:
	if j == jugador:
		return
	jugador = j
	j.hace.connect(func(que): _hechos[que] = true)
	_empezar()
	_ya.clear()
	for id in datos():
		for cosa in datos()[id].get("cuando", {}).get("cosa", []):
			if _tiene(cosa) or j.conocidas.keys().any(func(r): return Recetas.todas().has(r) and cosa in Recetas.todas()[r]["desbloqueo"]):
				_ya[id] = true
	_cosas = _contar_cosas()
	_salud = j.cuerpo.salud
	_sin_dano = CALMA


func _contar_cosas() -> int:
	var n := 0
	for c in jugador.inventario.casillas:
		n += 0 if c == null else int(c["n"])
	return n


# "*ropa" vale por cualquier prenda.
func _tiene(cosa: String) -> bool:
	return jugador.inventario.casillas.any(func(c): return c != null and (c["id"] == cosa or (cosa == "*ropa" and Objetos.hueco(c["id"]) != "")))


func _avistar() -> void:
	for a in jugador.mundo.fauna.animales:
		if not is_instance_valid(a) or not a.visible or a.domado or _avistados.has(a.especie):
			continue
		if a.global_position.distance_to(jugador.global_position) < A_LA_VISTA and jugador.camara.is_position_in_frustum(a.global_position + Vector3.UP * 0.5):
			_avistados[a.especie] = true


# Si se cumple lo que pide un descubrimiento ("cuando" en tutoriales.json).
func _descubierto(cuando: Dictionary) -> bool:
	var que: String = cuando.keys()[0]
	var v = cuando[que]
	var p: Vector3 = jugador.global_position
	match que:
		"cosa":
			return v.any(_tiene)
		"animal":
			return v.any(func(e): return _avistados.has(e))
		"mal":
			return v.any(func(m): return jugador.cuerpo.males.has(m))
		"cerca":
			return v in jugador.estaciones_cerca()
		"region":
			if jugador.mundo.historia.en_corazon(p):
				return false
			var otra: bool = ["pantano", "desierto", "montana", "cumbres"].any(func(r): return jugador.mundo.terreno.call("en_" + r, p.x, p.z))
			if v == "lumen":
				return not otra and not jugador.mundo._rec["vestido"].en_costa(p.x, p.z)
			return jugador.mundo.terreno.call("en_" + v, p.x, p.z)
		"domar":
			return jugador.mundo.fauna.animales.any(func(a): return a.especie == v and not a.domado and a.visible and a.global_position.distance_to(p) < A_LA_VISTA and a.info["domar"]["comidas"].keys().any(_tiene))
		"estado":
			return _estado(v)
	return false


func _estado(cual: String) -> bool:
	var c = jugador.cuerpo
	match cual:
		"tumba":
			return jugador.mundo.tumba_mas_cercana() != null
		"dano":
			return c.salud < 75.0
		"hambre":
			return c.hambre < 40.0
		"sed":
			return c.sed < 40.0
		"frio":
			return c.calor < 40.0
		"sofoco":
			return c.sofocado
		"arena":
			return c.arena > 0.05
		"insectos":
			return c.insectos
		"sueno":
			return c.sueno < 30.0
		"peso":
			return jugador.inventario.peso_total() > jugador.inventario.peso_max * 0.9
		"noche":
			return not Reloj.es_de_dia()
		"lluvia":
			return jugador.mundo.intensidad_lluvia > 0.3
		"domado":
			return jugador.mundo.fauna.animales.any(func(a): return a.domado and a.dueno == jugador.quien_soy() and a.global_position.distance_to(jugador.global_position) < A_LA_VISTA)
		"obra":
			return _hechos.has("construir")
	return false


# Si algo viene a cuento ahora.
func _toca(id: String) -> bool:
	if datos()[id].has("cuando"):
		return not _ya.has(id) and _descubierto(datos()[id]["cuando"])
	match id:
		"moverse", "correr":
			return true
		"recoger":
			return not jugador.objetivo.is_empty()
		"mochila", "barra":
			return _contar_cosas() > 0
		"cuerpo":
			return _jugado > 45.0
		"fabricar":
			var cerca: Array = jugador.estaciones_cerca()
			return jugador.conocidas.keys().any(func(r): return Recetas.todas().has(r) and Recetas.motivo(r, jugador.inventario, cerca) == "")
		"construir":
			return jugador.inventario.casillas.any(func(c): return c != null and c["id"].begins_with("martillo"))
		"guardar":
			return _jugado > 180.0
	return false


# Si ya se ha hecho lo que explica.
func _hecho(id: String) -> bool:
	match id:
		"moverse", "correr":
			return not _tapas.is_empty() and _usadas.size() == _tapas.size()
		"recoger":
			return _contar_cosas() > _cosas
		"mochila":
			return interfaz.panel.esta_abierto()
		"barra":
			return jugador.seleccion != _seleccion
		"fabricar":
			return _hechos.has("fabricar")
		"construir":
			return jugador.construir
	return false


# Ni en peligro, ni leyendo, ni con algo abierto.
func ocupado() -> bool:
	if jugador.ui_abierta or interfaz.panel.esta_abierto() or interfaz.dialogo.visible or interfaz.mapa.abierto or jugador.aviso_muerte > 0.0:
		return true
	if _sin_dano < CALMA or jugador.nadando:
		return true
	return jugador.mundo.fauna.animales.any(func(a): return a.visible and not a.domado and a.estado in AMENAZAS and a.global_position.distance_to(jugador.global_position) < 40.0)


func _process(delta: float) -> void:
	if not activos or get_tree().paused or not is_instance_valid(jugador) or not interfaz._hud.visible:
		visible = false
		return
	_jugado += delta
	_sin_dano = 0.0 if jugador.cuerpo.salud < _salud - 0.5 else _sin_dano + delta
	_salud = jugador.cuerpo.salud
	if actual != "":
		_mirar_teclas()
		if _hecho(actual):  # antes de mirar si está ocupado: abrir la mochila es justo lo que pedía
			_terminar()
			return
	_plazo -= delta
	if _plazo <= 0.0:
		_plazo = 0.25
		_avistar()
		if actual != "" and not visible and _visible_t < MINIMO and not _toca(actual):
			actual = ""  # ya no viene a cuento y no se ha llegado a ver: otra vez será
		visible = actual != "" and not ocupado()
	if actual == "":
		_descanso -= delta
		if _plazo == 0.25:
			_buscar()
		return
	if visible:
		_visible_t += delta
		reset_size()  # el alto se sabe cuando el texto ya se ha partido en líneas
		modulate.a = minf(1.0, modulate.a + delta * 3.0)
		offset_right = lerpf(offset_right, -24.0, minf(1.0, delta * 8.0))
		offset_left = offset_right - custom_minimum_size.x
		if _visible_t > datos()[actual].get("segundos", LECTURA if datos()[actual].has("cuando") else PACIENCIA):
			_terminar()
	else:
		modulate.a = 0.0


# La siguiente de la lista que venga a cuento. Lo que ya sabes hacer no se explica.
func _buscar() -> void:
	for id in SE_NOTA:
		if _pendiente(id) and _hecho(id):
			_apuntar(id, "sabido")
	_cosas = _contar_cosas()
	if not automaticos:  # no se enseña, pero queda en la guía del menú
		for id in datos():
			if not vistos.has(id) and _toca(id):
				_apuntar(id, "hallado")
		return
	if _descanso > 0.0 or ocupado():
		return
	for id in datos():
		if _pendiente(id) and _toca(id):
			_mostrar(id)
			return


func texto_de(id: String) -> String:
	var d: Dictionary = datos()[id]
	return Ajustes.con_teclas(("tutorial_visita." if is_instance_valid(jugador) and jugador.invitado and d.has("visita") else "tutorial_texto.") + id)


func _mostrar(id: String) -> void:
	actual = id
	_visible_t = 0.0
	_seleccion = jugador.seleccion
	_mirada = jugador.mirada()
	_usadas.clear()
	var d: Dictionary = datos()[id]
	_titulo.text = "tutorial." + id
	_foto.texture = foto_de(d)
	_foto.visible = _foto.texture != null
	_foto.custom_minimum_size.y = 179.0 if d.has("video") else 119.0
	poner_video(_video, d.get("video", ""))
	_icono.texture = Objetos.icono(d.get("icono", ""))
	_icono.visible = _icono.texture != null and not d.has("video")  # con el vídeo encima sobra, y la ficha no llega a la barra
	_escribir_ficha(id)
	modulate.a = 0.0
	offset_top = 130.0
	offset_right = 40.0  # entra deslizándose desde el borde
	reset_size()
	visible = true


func _notification(que: int) -> void:
	if que == NOTIFICATION_TRANSLATION_CHANGED and actual != "":
		_escribir_ficha(actual)


# Lo que nombra botones: se vuelve a escribir si cambias de teclado a mando con la ficha puesta.
func _escribir_ficha(id: String) -> void:
	_texto.text = texto_de(id)
	_entendido.text = Ajustes.con_teclas("tutorial.entendido")
	_tapas.clear()
	for h in _teclas.get_children():
		_teclas.remove_child(h)
		h.queue_free()
	for t in datos()[id].get("teclas", []):
		_tapas[t[0]] = dibujar_tecla(_teclas, t[0], t[1])
		if _usadas.has(t[0]):
			_pintar_tapa(_tapas[t[0]], true)


# Los vídeos enseñan pantallas con texto: si hay uno grabado en tu idioma (carpeta/en/...), ese; si no, el de siempre.
static func _en_tu_idioma(carpeta: String, archivo: String) -> String:
	var idioma := TranslationServer.get_locale().left(2)
	for i in ["es"] if idioma == "es" else [idioma, "en"]:  # sin versión propia, la inglesa, como los textos
		var suyo := "%s/%s/%s" % [carpeta, i, archivo]
		if ResourceLoader.exists(suyo):
			return suyo
	return "%s/%s" % [carpeta, archivo]


static func foto_de(d: Dictionary) -> Texture2D:
	return load(_en_tu_idioma("res://arte/guias", d["foto"] + ".jpg")) if d.has("foto") else null


# El vídeo va encima de su imagen: si falta o no se puede ver, queda la imagen. Escondido no gasta.
static func crear_video(foto: TextureRect) -> VideoStreamPlayer:
	var v := VideoStreamPlayer.new()
	v.expand = true
	v.loop = true
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.process_mode = Node.PROCESS_MODE_ALWAYS  # la guía del menú se lee con el juego en pausa
	v.visibility_changed.connect(func(): v.paused = not v.is_visible_in_tree())
	foto.add_child(v)
	return v


static func poner_video(v: VideoStreamPlayer, nombre: String) -> void:
	v.stop()
	var archivo := _en_tu_idioma(carpeta_videos, nombre + ".ogv")
	v.stream = load(archivo) if ResourceLoader.exists(archivo) else null
	if v.stream:
		v.play()
	var imagen := v.get_video_texture()
	v.visible = v.is_playing() and imagen != null and imagen.get_width() > 0


# Una tecla dibujada, con lo que hace debajo. Devuelve su recuadro. La usa también la guía del menú.
static func dibujar_tecla(padre: Control, accion: String, para: String, escala := 1.0) -> PanelContainer:
	var grupo := VBoxContainer.new()
	grupo.add_theme_constant_override("separation", 2)
	padre.add_child(grupo)
	var tapa := PanelContainer.new()
	tapa.custom_minimum_size = Vector2(38, 38) * escala
	tapa.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grupo.add_child(tapa)
	var letra := _etiqueta(tapa, HUESO, int(15 * escala))
	letra.autowrap_mode = TextServer.AUTOWRAP_OFF
	letra.text = Ajustes.tecla(accion)
	letra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var debajo := _etiqueta(grupo, NIEBLA, int(12 * escala))
	debajo.autowrap_mode = TextServer.AUTOWRAP_OFF
	debajo.text = "para." + para
	debajo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pintar_tapa(tapa, false)
	return tapa


static func _pintar_tapa(tapa: PanelContainer, usada: bool) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("2f5a4d") if usada else Color("1b2a25")
	s.border_color = BIO if usada else NIEBLA
	s.set_border_width_all(2)
	s.set_corner_radius_all(7)
	s.content_margin_left = 8
	s.content_margin_right = 8
	tapa.add_theme_stylebox_override("panel", s)


# Las teclas de la ficha se encienden según las usas.
func _mirar_teclas() -> void:
	if not visible:
		return
	for accion in _tapas:
		if _usadas.has(accion):
			continue
		if jugador.mirada().distance_to(_mirada) > 0.15 if accion == "mirar" else Ajustes.teclas.has(accion) and (Ajustes.teclas[accion].is_empty() or Ajustes.pulsada(accion)):
			_usadas[accion] = true
			_pintar_tapa(_tapas[accion], true)


# Solo cuenta como vista si de verdad se ha visto; si no, es que ya lo sabías.
func _terminar() -> void:
	_cerrar("visto" if _visible_t >= MINIMO else "sabido")


func _cerrar(como: String) -> void:
	_apuntar(actual, como)
	_descanso = ENTRE_GUIAS if datos()[actual].has("cuando") else ENTRE_FICHAS
	actual = ""
	visible = false


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and actual != "" and e.pressed and not e.echo and e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_cerrar("visto")
		get_viewport().set_input_as_handled()
