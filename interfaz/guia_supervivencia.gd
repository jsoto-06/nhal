extends VBoxContainer
# La «Guía de supervivencia»: todos los tutoriales (datos/tutoriales.json) por categorías, para volver a leerlos,
# y lo que se puede hacer con ellos: apagarlos, repetir la introducción u olvidar el historial.
# Se abre desde el menú y desde la pausa. Lo que no se ha descubierto solo se cuenta, sin decir qué es.

signal cerrar

const Tutorial := preload("res://interfaz/tutorial.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Texto := preload("res://nucleo/texto.gd")
const CATEGORIAS := ["controles", "supervivencia", "recoleccion", "inventario", "fabricacion", "construccion", "fauna", "domesticacion", "vestimenta",
	"combate", "regiones", "criaturas", "tejedores"]
const BARRAS := {"salud": Color("d8604a"), "hambre": Color("b8863a"), "sed": Color("4aa0d0"), "calor": Color("e07a30"), "sueno": Color("8a7ad0"), "aguante": Color("e8b35a")}
const LISTA := Color("1b2a25")
const ELEGIDO := Color("2f5a4d")

var tutorial
var categoria := "controles"
var ficha := ""
var _categorias := {}
var _fichas := {}
var _lista: VBoxContainer
var _detalle: VBoxContainer
var _automaticos: Button
var _repetir: Button
var _olvidar: Button
var _volver: Button


func _init(t, titulo: Font) -> void:
	tutorial = t
	custom_minimum_size = Vector2(1160, 0)
	add_theme_constant_override("separation", 12)
	var cabeza := _texto(self, "menu.guia", Tutorial.HUESO, 38)
	cabeza.add_theme_font_override("font", titulo)
	var cuerpo := HBoxContainer.new()
	cuerpo.custom_minimum_size.y = 500
	cuerpo.add_theme_constant_override("separation", 20)
	add_child(cuerpo)
	var izquierda := VBoxContainer.new()
	izquierda.custom_minimum_size.x = 290
	izquierda.add_theme_constant_override("separation", 5)
	cuerpo.add_child(izquierda)
	for c in CATEGORIAS:
		_categorias[c] = _fila(izquierda, "", elegir.bind(c))
	var rollo := ScrollContainer.new()
	rollo.custom_minimum_size.x = 300
	rollo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rollo.follow_focus = true
	cuerpo.add_child(rollo)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 5)
	rollo.add_child(_lista)
	var marco := PanelContainer.new()
	marco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marco.add_theme_stylebox_override("panel", _fondo(Color("14231d"), 22))
	cuerpo.add_child(marco)
	_detalle = VBoxContainer.new()
	_detalle.add_theme_constant_override("separation", 14)
	marco.add_child(_detalle)
	var abajo := HBoxContainer.new()
	abajo.add_theme_constant_override("separation", 12)
	add_child(abajo)
	_automaticos = _boton(abajo, _alternar)
	_repetir = _boton(abajo, _pedir_introduccion)
	_olvidar = _boton(abajo, _pulsar_olvidar)
	_volver = _boton(abajo, func(): cerrar.emit())
	_volver.text = "comun.volver"


func abrir() -> void:
	_repetir.text = "manual.repetir"
	_olvidar.text = "manual.borrar"
	_textos()
	elegir(categoria)


func enfocar() -> void:
	_categorias[categoria].grab_focus()


func _textos() -> void:
	_automaticos.text = "manual.guias_si" if tutorial.automaticos else "manual.guias_no"
	for c in CATEGORIAS:
		var suyas := _de(c)
		_categorias[c].text = "%s  %d/%d" % [tr("categoria." + c), suyas.filter(tutorial.se_puede_leer).size(), suyas.size()]


func _de(c: String) -> Array:
	return Tutorial.datos().keys().filter(func(id): return Tutorial.datos()[id]["categoria"] == c)


func elegir(c: String) -> void:
	categoria = c
	for otra in _categorias:
		_marcar(_categorias[otra], otra == c)
	_vaciar(_lista)
	_fichas.clear()
	var leibles := _de(c).filter(tutorial.se_puede_leer)
	for id in leibles:
		_fichas[id] = _fila(_lista, "tutorial." + id, leer.bind(id))
	var faltan := _de(c).size() - leibles.size()
	if faltan > 0:
		_texto(_lista, Texto.varios("manual.quedan", faltan), Tutorial.NIEBLA, 16)
	leer(leibles[0] if not leibles.is_empty() else "")


func leer(id: String) -> void:
	ficha = id
	for otra in _fichas:
		_marcar(_fichas[otra], otra == id)
	_vaciar(_detalle)
	if id == "":
		_texto(_detalle, "manual.nada", Tutorial.NIEBLA, 19)
		return
	var d: Dictionary = Tutorial.datos()[id]
	if d.has("foto"):
		var foto := _imagen(Tutorial.foto_de(d), Vector2(0, 190))
		foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if d.has("video"):
			foto.custom_minimum_size = Vector2(480, 270)
			foto.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			Tutorial.poner_video(Tutorial.crear_video(foto), d["video"])
	elif Objetos.icono(d.get("icono", "")) != null:
		_imagen(Objetos.icono(d["icono"]), Vector2(110, 110)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_texto(_detalle, "tutorial." + id, Tutorial.ASCUA, 28)
	_texto(_detalle, tutorial.texto_de(id), Tutorial.HUESO, 19)
	if d.get("barras", false):
		for barra in BARRAS:
			var linea := HBoxContainer.new()
			linea.add_theme_constant_override("separation", 12)
			_detalle.add_child(linea)
			var color := ColorRect.new()
			color.color = BARRAS[barra]
			color.custom_minimum_size = Vector2(46, 11)
			color.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			linea.add_child(color)
			_texto(linea, "barra." + barra, Tutorial.HUESO, 16).autowrap_mode = TextServer.AUTOWRAP_OFF
			_texto(linea, "barra_info." + barra, Tutorial.NIEBLA, 16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var teclas := HFlowContainer.new()
	teclas.add_theme_constant_override("h_separation", 14)
	_detalle.add_child(teclas)
	for t in d.get("teclas", []):
		Tutorial.dibujar_tecla(teclas, t[0], t[1], 1.3)


# --- Opciones ---

func _alternar() -> void:
	tutorial.poner_automaticos(not tutorial.automaticos)
	_textos()


func _pedir_introduccion() -> void:
	tutorial.repetir_introduccion()
	_repetir.text = "manual.repetira"
	_textos()


# Olvidar no tiene vuelta atrás: hay que pulsar dos veces.
func _pulsar_olvidar() -> void:
	if _olvidar.text != "manual.seguro":
		_olvidar.text = "manual.seguro"
		return
	tutorial.olvidar()
	_olvidar.text = "manual.borrado"
	_textos()
	elegir(categoria)


# --- Piezas de la pantalla ---

func _vaciar(caja: Control) -> void:
	for h in caja.get_children():
		caja.remove_child(h)
		h.queue_free()


func _texto(padre: Control, texto: String, color: Color, tam: int) -> Label:
	var l := Label.new()
	l.text = texto
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", tam)
	padre.add_child(l)
	return l


func _imagen(t: Texture2D, tam: Vector2) -> TextureRect:
	var i := TextureRect.new()
	i.texture = t
	i.custom_minimum_size = tam
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detalle.add_child(i)
	return i


func _boton(padre: Control, accion: Callable) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(accion)
	padre.add_child(b)
	return b


func _fila(padre: Control, texto: String, accion: Callable) -> Button:
	var b := _boton(padre, accion)
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size", 17)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Tutorial.HUESO)
	_marcar(b, false)
	return b


func _marcar(b: Button, elegida: bool) -> void:
	b.add_theme_stylebox_override("normal", _fondo(ELEGIDO if elegida else LISTA))
	b.add_theme_stylebox_override("hover", _fondo((ELEGIDO if elegida else LISTA).lightened(0.1)))
	b.add_theme_stylebox_override("pressed", _fondo(ELEGIDO))


func _fondo(color: Color, margen := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(6)
	s.set_content_margin_all(margen)
	s.content_margin_left = maxi(margen, 12)
	return s
