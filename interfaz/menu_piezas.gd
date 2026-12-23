extends ColorRect
# El menú para elegir qué construir: piezas por grupos, con su dibujo (arte/iconos/piezas) y lo que cuestan.
# Lo abre y lo cierra panel_inventario.gd; las piezas y sus grupos salen de datos/piezas.json.

signal elegida

const Construccion := preload("res://sistemas/construccion.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Recetas := preload("res://sistemas/recetas.gd")
const CasaModerna := preload("res://sistemas/casa_moderna.gd")
const HUESO := Color("e6e2d3")
const NIEBLA := Color("8fa39b")
const ASCUA := Color("e8b35a")
const FALTA := Color("f0a08c")
const BIO := Color("7fd1b9")

var jugador
var botones := {}  # tipo -> botón
var _materiales: HBoxContainer
var _grupos: VBoxContainer
var _info: Label
var _teclas: Label


static func dibujo(tipo: String, mat: String) -> Texture2D:
	if Construccion.clase_de(tipo) == "objeto":
		return Objetos.icono(tipo)
	var valen := Construccion.materiales_de(tipo)
	var ruta := "res://arte/iconos/piezas/%s_%s.png" % [tipo, mat if mat in valen else valen[0]]
	return load(ruta) if ResourceLoader.exists(ruta) else null


func _ready() -> void:
	color = Color("0b1411", 0.92)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var margen := MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "top", "right", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 36)
	add_child(margen)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 12)
	margen.add_child(caja)
	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 24)
	caja.add_child(arriba)
	_letrero(arriba, "piezas.titulo", HUESO, 44)
	_materiales = HBoxContainer.new()
	_materiales.add_theme_constant_override("separation", 8)
	_materiales.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arriba.add_child(_materiales)
	var zona := ScrollContainer.new()
	zona.size_flags_vertical = Control.SIZE_EXPAND_FILL
	zona.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	zona.follow_focus = true
	caja.add_child(zona)
	_grupos = VBoxContainer.new()
	_grupos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grupos.add_theme_constant_override("separation", 6)
	zona.add_child(_grupos)
	_info = _letrero(caja, "", HUESO, 20)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_teclas = _letrero(caja, "", NIEBLA, 16)
	_teclas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _letrero(padre: Control, texto: String, tinta: Color, tam: int) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_color_override("font_color", tinta)
	l.add_theme_font_size_override("font_size", tam)
	padre.add_child(l)
	return l


# Oscuro, como las casillas de la mochila, para que resalte el dibujo; lo elegido lleva el borde claro.
func _vestir(b: Button, elegido: bool) -> void:
	for estado in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var e := StyleBoxFlat.new()
		e.bg_color = Color("24382f") if estado.begins_with("hover") else Color("16231e")
		e.draw_center = estado != "focus"
		e.set_corner_radius_all(6)
		e.set_border_width_all(3 if elegido or estado == "focus" else 1)
		e.border_color = HUESO if estado == "focus" else (ASCUA if elegido else Color("2a3b34"))
		e.set_content_margin_all(8)
		b.add_theme_stylebox_override(estado, e)
	for estado in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(estado, HUESO)


func abrir(j) -> void:
	jugador = j
	_teclas.text = Ajustes.con_teclas("piezas.teclas")
	visible = true
	_rellenar()


func _rellenar() -> void:
	for h in _materiales.get_children() + _grupos.get_children():
		h.queue_free()
	botones.clear()
	var mat: String = jugador.material_actual
	var gratis: bool = jugador.construye_gratis()
	for m in jugador.MATERIALES:
		var nombre: String = tr("material_menu." + m)
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = m == mat
		b.text = tr("piezas.material_gratis") % nombre if gratis else tr("piezas.material_tienes").format({"material": nombre, "n": jugador.inventario.contar(Construccion.material(m)["item"])})
		b.pressed.connect(func():
			jugador.material_actual = m
			_rellenar())
		_vestir(b, m == mat)
		var no: String = jugador.motivo_material(m)
		if no != "":
			b.modulate.a = 0.55
			b.mouse_entered.connect(func(): _info.text = no)
			b.focus_entered.connect(func(): _info.text = no)
		_materiales.add_child(b)
	if gratis:  # solo con Superdios
		var casa := Button.new()
		casa.text = "piezas.casa_moderna"
		casa.pressed.connect(func():
			elegida.emit()
			CasaModerna.pedir(jugador))
		_vestir(casa, false)
		_materiales.add_child(casa)
	var filas := {}
	for i in jugador.PIEZAS.size():
		var tipo: String = jugador.PIEZAS[i]
		var datos: Dictionary = Construccion.datos()["piezas"][tipo]
		var grupo: String = datos["grupo"]
		if not filas.has(grupo):
			_letrero(_grupos, "grupo." + grupo, BIO, 18)
			filas[grupo] = HFlowContainer.new()
			_grupos.add_child(filas[grupo])
		var cuesta := Construccion.precio(tipo, mat)
		var precio := ", ".join(PackedStringArray(cuesta.keys().map(func(id): return "%d %s" % [cuesta[id], Objetos.en_frase(id)])))
		var no: String = jugador.motivo_pieza(tipo, mat)
		var falta: String = no if no != "" else jugador.falta_de(cuesta)
		if datos["clase"] == "objeto":
			var llevas: int = jugador.inventario.contar(tipo)
			precio = tr("piezas.llevas") % llevas if llevas > 0 else Recetas.ingredientes_texto(tipo)
			falta = jugador.motivo_objeto(tipo)
		if gratis:
			precio = tr("piezas.gratis")
		var sin_descubrir: bool = not jugador.conoce_pieza(tipo)
		if sin_descubrir:
			precio = tr("piezas.por_descubrir")
		var b := Button.new()
		b.custom_minimum_size = Vector2(176, 122)
		b.text = Construccion.nombre(tipo) + "\n" + precio
		b.icon = dibujo(tipo, mat)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_size_override("font_size", 15)
		_vestir(b, tipo == jugador.tipo_actual())
		if falta != "":  # se puede elegir igual, para ver dónde iría
			for estado in ["font_color", "font_hover_color", "font_focus_color"]:
				b.add_theme_color_override(estado, FALTA)
		if sin_descubrir:
			b.self_modulate.a = 0.6
			b.add_theme_color_override("icon_normal_color", Color(0, 0, 0, 0.8))  # solo la silueta
			for estado in ["icon_hover_color", "icon_focus_color", "icon_pressed_color"]:
				b.add_theme_color_override(estado, Color(0, 0, 0, 0.8))
		var texto: String = tr("pieza_info." + tipo) + "  " + falta
		b.mouse_entered.connect(func(): _info.text = texto)
		b.focus_entered.connect(func(): _info.text = texto)
		b.pressed.connect(func():
			if sin_descubrir:
				return
			jugador.elegir_pieza(i)
			elegida.emit())
		filas[grupo].add_child(b)
		botones[tipo] = b
	botones[jugador.tipo_actual()].grab_focus.call_deferred()
