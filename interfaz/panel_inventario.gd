extends Control
# La barra rápida, la mochila, los cofres y los avisos. Todo lo que tiene que ver con tus objetos.

const Inventario := preload("res://sistemas/inventario.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Recetas := preload("res://sistemas/recetas.gd")
const Reserva := preload("res://sistemas/reserva.gd")
const Vestidor := preload("res://interfaz/vestidor.gd")
const MenuPiezas := preload("res://interfaz/menu_piezas.gd")

const FONDO := Color("0b1411")
const HUESO := Color("e6e2d3")
const NIEBLA := Color("8fa39b")
const BIO := Color("7fd1b9")
const ASCUA := Color("e8b35a")
const COLUMNAS := 8

var jugador: CharacterBody3D
var cofre = null
var _barra: HBoxContainer
var _barra_casillas: Array = []
var _pantalla: Control
var _rejilla_mochila: GridContainer
var _fila_ropa: HBoxContainer
var _rejilla_cofre: GridContainer
var _bloque_cofre: Control
var _bloque_fab: Control
var _lista_fab: VBoxContainer
var _pestanas: Array = []
var _pestana := 0  # 0 fabricar, 1 personaje, 2 todo (solo con Superdios)
var _reserva: Reserva
var _rejilla_todo: GridContainer
var _vestidor: Vestidor
var _ficha: PanelContainer
var _ficha_texto: RichTextLabel
var _peso: Label
var _ayuda: Label
var _aviso: Label
var _prompt: Label
var _construir: Label
var piezas: MenuPiezas
var _casillas_ui: Array = []
var _bajo_raton = null
var _plazo_aviso := 0.0


# Una casilla: el dibujo del objeto (arte/iconos), su nombre debajo y la cantidad arriba. Se puede arrastrar.
class Casilla extends Panel:
	var inv
	var idx := 0
	var panel
	var _icono: TextureRect
	var _nombre: Label
	var _cantidad: Label
	var marcada := false

	func _init(inventario, indice: int, panel_dueno, tam := 64) -> void:
		inv = inventario
		idx = indice
		panel = panel_dueno
		custom_minimum_size = Vector2(tam, tam)
		_icono = TextureRect.new()
		_icono.set_anchors_preset(Control.PRESET_FULL_RECT)
		_icono.offset_left = 4
		_icono.offset_top = 2
		_icono.offset_right = -4
		_icono.offset_bottom = -tam * 0.33
		_icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_icono)
		_nombre = Label.new()
		_nombre.set_anchors_preset(Control.PRESET_FULL_RECT)
		_nombre.offset_left = 2
		_nombre.offset_right = -2
		_nombre.offset_bottom = -1
		_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_nombre.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_nombre.add_theme_font_size_override("font_size", 11)
		_nombre.add_theme_color_override("font_color", Color("e6e2d3"))
		_nombre.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_nombre.add_theme_constant_override("outline_size", 4)
		_nombre.add_theme_constant_override("line_spacing", -3)
		_nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_nombre.max_lines_visible = 2
		_nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_nombre)
		_cantidad = Label.new()
		_cantidad.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cantidad.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_cantidad.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_cantidad.offset_right = -4
		_cantidad.offset_top = 1
		_cantidad.add_theme_font_size_override("font_size", 14)
		_cantidad.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_cantidad.add_theme_constant_override("outline_size", 5)
		_cantidad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_cantidad)
		mouse_entered.connect(func(): panel.pasar_raton(self))
		mouse_exited.connect(func(): panel.pasar_raton(null))
		actualizar()

	func actualizar() -> void:
		var c = inv.casillas[idx]
		_icono.texture = null if c == null else Objetos.icono(c["id"])
		_nombre.text = "" if c == null else Objetos.nombre(c["id"])
		_cantidad.text = "" if c == null or c["n"] < 2 else str(c["n"])
		_cantidad.modulate = Color.WHITE
		if Objetos.tinte(c) > 0:  # una prenda teñida: un punto de su color
			_cantidad.text = "●"
			_cantidad.modulate = Objetos.TINTES[Objetos.tinte(c)][1].lightened(0.25)
		elif c != null and c.has("d") and Objetos.durabilidad(c["id"]) > 0:
			_cantidad.text = "%d%%" % int(100.0 * c["d"] / Objetos.durabilidad(c["id"]))
		if inv.infinito and c != null and Objetos.tinte(c) == 0:
			_cantidad.text = "∞"
		_nombre.modulate.a = 1.0
		if c == null and not inv.huecos.is_empty():  # un hueco de ropa libre dice qué va ahí
			_nombre.text = tr("hueco." + inv.huecos[idx]).capitalize()
			_nombre.modulate.a = 0.55
		var estilo := StyleBoxFlat.new()
		estilo.bg_color = Color("16231e")
		estilo.set_corner_radius_all(6)
		estilo.set_border_width_all(3 if marcada else 1)
		estilo.border_color = Color("e8b35a") if marcada else Color("2a3b34")
		add_theme_stylebox_override("panel", estilo)

	func _get_drag_data(_pos: Vector2):
		var c = inv.casillas[idx]
		if c == null:
			return null
		var vista := TextureRect.new()
		vista.texture = Objetos.icono(c["id"])
		vista.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vista.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vista.custom_minimum_size = Vector2(56, 56)
		vista.size = Vector2(56, 56)
		set_drag_preview(vista)
		return {"inv": inv, "idx": idx}

	func _can_drop_data(_pos: Vector2, data) -> bool:
		return data is Dictionary and data.has("inv")

	func _drop_data(_pos: Vector2, data) -> void:
		if not inv.admite(data["inv"].casillas[data["idx"]], idx) or not data["inv"].admite(inv.casillas[idx], data["idx"]):
			panel.avisar("mochila.no_va_ahi")
			return
		if not Inventario.mover(data["inv"], data["idx"], inv, idx):
			panel.avisar("mochila.pasarias_peso")

	func _gui_input(e: InputEvent) -> void:
		var clic := e as InputEventMouseButton
		if clic and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT and clic.shift_pressed:
			panel.pasar_al_otro_lado(self)
		elif clic and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT and inv == panel.jugador.equipo and inv.casillas[idx] != null:
			panel.elegir_prenda(idx)
		elif clic and clic.pressed and clic.button_index == MOUSE_BUTTON_RIGHT:
			panel.vestir(self)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_barra = HBoxContainer.new()
	_barra.anchor_left = 0.5
	_barra.anchor_right = 0.5
	_barra.anchor_top = 1.0
	_barra.anchor_bottom = 1.0
	_barra.offset_left = -330
	_barra.offset_right = 330
	_barra.offset_top = -100
	_barra.offset_bottom = -20
	_barra.add_theme_constant_override("separation", 6)
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_barra)

	_prompt = _etiqueta(HUESO, 22)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.anchor_left = 0.0
	_prompt.anchor_right = 1.0
	_prompt.offset_left = 0
	_prompt.offset_right = 0
	_prompt.offset_top = -140
	_prompt.offset_bottom = -104
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_construir = _etiqueta(BIO, 20)
	_construir.anchor_left = 0.0
	_construir.anchor_right = 1.0
	_construir.offset_top = -326
	_construir.offset_bottom = -150
	_construir.anchor_top = 1.0
	_construir.anchor_bottom = 1.0
	_construir.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso = _etiqueta(ASCUA, 24)
	_aviso.anchor_left = 0.0
	_aviso.anchor_right = 1.0
	_aviso.offset_top = 90
	_aviso.offset_bottom = 130
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# La pantalla de la mochila (y del cofre, si hay uno abierto)
	_pantalla = ColorRect.new()
	(_pantalla as ColorRect).color = Color(FONDO, 0.88)
	_pantalla.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pantalla.visible = false
	add_child(_pantalla)
	var margen := MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "top", "right", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 64)
	_pantalla.add_child(margen)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 14)
	margen.add_child(columna)
	var cabecera := HBoxContainer.new()
	columna.add_child(cabecera)
	var titulo := Label.new()
	titulo.text = "mochila.titulo"
	titulo.add_theme_font_size_override("font_size", 44)
	titulo.add_theme_color_override("font_color", HUESO)
	cabecera.add_child(titulo)
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(hueco)
	_peso = Label.new()
	_peso.add_theme_font_size_override("font_size", 24)
	_peso.add_theme_color_override("font_color", ASCUA)
	_peso.size_flags_vertical = Control.SIZE_SHRINK_END
	cabecera.add_child(_peso)

	var cuerpo := HBoxContainer.new()
	cuerpo.add_theme_constant_override("separation", 48)
	columna.add_child(cuerpo)
	_rejilla_mochila = GridContainer.new()
	_rejilla_mochila.columns = COLUMNAS
	_rejilla_mochila.add_theme_constant_override("h_separation", 6)
	_rejilla_mochila.add_theme_constant_override("v_separation", 6)
	var lo_tuyo := VBoxContainer.new()
	lo_tuyo.add_theme_constant_override("separation", 6)
	cuerpo.add_child(lo_tuyo)
	lo_tuyo.add_child(_rejilla_mochila)
	var t_ropa := Label.new()
	t_ropa.text = "mochila.puesto"
	t_ropa.add_theme_font_size_override("font_size", 20)
	t_ropa.add_theme_color_override("font_color", HUESO)
	lo_tuyo.add_child(t_ropa)
	_fila_ropa = HBoxContainer.new()
	_fila_ropa.add_theme_constant_override("separation", 6)
	lo_tuyo.add_child(_fila_ropa)
	_bloque_cofre = VBoxContainer.new()
	cuerpo.add_child(_bloque_cofre)
	var t_cofre := Label.new()
	t_cofre.text = "mochila.cofre"
	t_cofre.add_theme_font_size_override("font_size", 32)
	t_cofre.add_theme_color_override("font_color", HUESO)
	_bloque_cofre.add_child(t_cofre)
	_rejilla_cofre = GridContainer.new()
	_rejilla_cofre.columns = 5
	_rejilla_cofre.add_theme_constant_override("h_separation", 6)
	_rejilla_cofre.add_theme_constant_override("v_separation", 6)
	_bloque_cofre.add_child(_rejilla_cofre)

	_bloque_fab = VBoxContainer.new()
	cuerpo.add_child(_bloque_fab)
	var pestanas := HBoxContainer.new()
	pestanas.add_theme_constant_override("separation", 12)
	_bloque_fab.add_child(pestanas)
	for nombre in ["mochila.fabricar", "mochila.personaje", "mochila.todo"]:
		var b := Button.new()
		b.text = nombre
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(_ver_pestana.bind(_pestanas.size()))
		pestanas.add_child(b)
		_pestanas.append(b)
	var desplazable := ScrollContainer.new()
	desplazable.custom_minimum_size = Vector2(430, 360)
	desplazable.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bloque_fab.add_child(desplazable)
	_lista_fab = VBoxContainer.new()
	_lista_fab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_fab.add_theme_constant_override("separation", 6)
	desplazable.add_child(_lista_fab)
	_vestidor = Vestidor.new()
	_vestidor.custom_minimum_size.x = 430
	_bloque_fab.add_child(_vestidor)
	var zona := ScrollContainer.new()
	zona.custom_minimum_size = Vector2(430, 400)
	zona.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bloque_fab.add_child(zona)
	_rejilla_todo = GridContainer.new()
	_rejilla_todo.columns = 5
	_rejilla_todo.add_theme_constant_override("h_separation", 6)
	_rejilla_todo.add_theme_constant_override("v_separation", 6)
	zona.add_child(_rejilla_todo)
	_pestanas[2].visible = false
	_ver_personaje(false)

	_ayuda = Label.new()
	_ayuda.add_theme_color_override("font_color", NIEBLA)
	_ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ayuda.custom_minimum_size.x = 700
	columna.add_child(_ayuda)

	# La ficha de la prenda que tienes bajo el ratón, comparada con la que llevas
	_ficha = PanelContainer.new()
	_ficha.visible = false
	_ficha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color("0f1a16")
	fondo.border_color = ASCUA
	fondo.set_border_width_all(1)
	fondo.set_corner_radius_all(6)
	fondo.set_content_margin_all(12)
	_ficha.add_theme_stylebox_override("panel", fondo)
	_pantalla.add_child(_ficha)
	_ficha_texto = RichTextLabel.new()
	_ficha_texto.bbcode_enabled = true
	_ficha_texto.fit_content = true
	_ficha_texto.autowrap_mode = TextServer.AUTOWRAP_OFF
	_ficha_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ficha.add_child(_ficha_texto)

	piezas = MenuPiezas.new()
	piezas.elegida.connect(cerrar)
	add_child(piezas)


func _etiqueta(color: Color, tam: int) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func conectar(j: CharacterBody3D) -> void:
	if j == jugador:
		return  # al salir de la pausa se vuelve a llamar con el mismo jugador
	jugador = j
	cerrar()
	for c in _barra.get_children():
		c.queue_free()
	for c in _rejilla_mochila.get_children() + _fila_ropa.get_children():
		c.queue_free()
	_barra_casillas.clear()
	_casillas_ui.clear()
	for i in 8:
		var c := Casilla.new(j.inventario, i, self, 76)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_barra.add_child(c)
		_barra_casillas.append(c)
	for i in Jugador_casillas():
		var c := Casilla.new(j.inventario, i, self, 76)
		_rejilla_mochila.add_child(c)
		_casillas_ui.append(c)
	for i in j.HUECOS.size():
		var c := Casilla.new(j.equipo, i, self, 76)
		_fila_ropa.add_child(c)
		_casillas_ui.append(c)
	j.inventario.cambiado.connect(_refrescar)
	j.mensaje.connect(avisar)
	j.abrir_cofre.connect(func(cf): abrir(cf))
	j.abrir_piezas.connect(abrir_piezas)
	_refrescar()


func Jugador_casillas() -> int:
	return jugador.inventario.casillas.size()


func esta_abierto() -> bool:
	return _pantalla.visible or piezas.visible


func abrir_piezas() -> void:
	piezas.abrir(jugador)
	jugador.ui_abierta = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func abrir(un_cofre = null) -> void:
	if jugador == null:
		return
	cofre = un_cofre
	jugador.cofre_abierto = un_cofre
	for c in _rejilla_cofre.get_children():
		c.queue_free()
	if cofre != null:
		for i in cofre.inventario.casillas.size():
			var c := Casilla.new(cofre.inventario, i, self, 76)
			_rejilla_cofre.add_child(c)
		if not cofre.inventario.cambiado.is_connected(_refrescar):
			cofre.inventario.cambiado.connect(_refrescar)
	_rejilla_cofre.columns = 6 if cofre != null and cofre.tumba else 5
	_bloque_cofre.visible = cofre != null
	_bloque_fab.visible = cofre == null
	var todo: bool = jugador.inventario.infinito
	if todo != _pestanas[2].visible:
		_pestanas[2].visible = todo
		_ver_pestana(2 if todo else 0)
	_ayuda.text = Ajustes.con_teclas(("mochila.ayuda_todo" if todo else "mochila.ayuda") if cofre == null else "mochila.ayuda_cofre")
	_pantalla.visible = true
	_ficha.visible = false
	jugador.ui_abierta = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refrescar()


func cerrar() -> void:
	if cofre != null and cofre.inventario.cambiado.is_connected(_refrescar):
		cofre.inventario.cambiado.disconnect(_refrescar)
	if cofre != null and cofre.tumba and cofre.inventario.casillas.all(func(c): return c == null):
		cofre.queue_free()  # ya recogiste todo: la tumba se va
	cofre = null
	if _pantalla:
		_pantalla.visible = false
		piezas.visible = false
	if jugador:
		jugador.ui_abierta = false
		jugador.cofre_abierto = null
		if is_inside_tree() and not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func pasar_raton(c) -> void:
	_bajo_raton = c
	_refrescar_ficha()


func _ver_personaje(si: bool) -> void:
	_ver_pestana(1 if si else 0)


func _ver_pestana(cual: int) -> void:
	_pestana = cual
	for i in _pestanas.size():
		_pestanas[i].button_pressed = i == cual
		_pestanas[i].modulate.a = 1.0 if i == cual else 0.5
	_lista_fab.get_parent().visible = cual == 0
	_vestidor.visible = cual == 1
	_rejilla_todo.get_parent().visible = cual == 2
	if cual == 2 and _reserva == null:
		_reserva = Reserva.new()
		for i in _reserva.casillas.size():
			_rejilla_todo.add_child(Casilla.new(_reserva, i, self, 76))
	_refrescar()


func _refrescar_ficha() -> void:
	var c = null if _bajo_raton == null else _bajo_raton.inv.casillas[_bajo_raton.idx]
	_ficha.visible = c != null and Objetos.hueco(c["id"]) != ""
	if not _ficha.visible:
		return
	_ficha_texto.text = texto_ficha(c["id"], _bajo_raton.inv == jugador.equipo)
	if Objetos.tinte(c) > 0:
		_ficha_texto.text += "\n" + tr("ropa.tenida") % tr("tinte." + Objetos.TINTES[Objetos.tinte(c)][0])
	_ficha.reset_size()
	# A la derecha de la casilla, o a la izquierda si no cabe, y siempre dentro de la pantalla
	var tam := _ficha.get_combined_minimum_size()
	var sitio: Vector2 = _bajo_raton.global_position + Vector2(_bajo_raton.size.x + 8, 0)
	if sitio.x + tam.x > size.x:
		sitio.x = _bajo_raton.global_position.x - tam.x - 8
	_ficha.global_position = Vector2(sitio.x, clampf(sitio.y, 0.0, maxf(0.0, size.y - tam.y)))


# Lo que hace una prenda y, si no la llevas, lo que ganas (verde) o pierdes (rojo) al cambiarla por la que llevas.
func texto_ficha(id: String, puesta: bool) -> String:
	var hueco := Objetos.hueco(id)
	var otra = jugador.equipo.casillas[jugador.HUECOS.find(hueco)]
	var lineas := PackedStringArray(["[font_size=20]%s[/font_size]" % Objetos.nombre(id), "[color=#8fa39b]%s[/color]" % (tr("ropa.va_en") % tr("hueco." + hueco))])
	for que in Objetos.EFECTOS:
		var suyo := Objetos.efecto(id, que)
		var tuyo := 0.0 if otra == null or puesta else Objetos.efecto(otra["id"], que)
		if suyo == 0.0 and tuyo == 0.0:
			continue
		var linea := "%s  %s" % [tr("efecto." + que), Objetos.con_signo(que, suyo)]
		if not puesta and suyo != tuyo:
			linea += "   [color=%s](%s %s)[/color]" % ["#8fd18a" if suyo > tuyo else "#f0a08c", tr("ropa.mejor" if suyo > tuyo else "ropa.peor"), Objetos.con_signo(que, suyo - tuyo)]
		lineas.append(linea)
	if puesta:
		lineas.append("[color=#e8b35a]%s[/color]" % tr("ropa.la_llevas"))
	else:
		lineas.append("[color=#e8b35a]%s[/color]" % (tr("ropa.ahora_llevas") % (tr("comun.nada") if otra == null else Objetos.en_frase(otra["id"]))))
	return "\n".join(lineas)


func avisar(texto: String) -> void:
	_aviso.text = Ajustes.con_teclas(texto)
	_plazo_aviso = 2.5


# Mayúsculas + clic: de la mochila al cofre, o del cofre a la mochila.
func pasar_al_otro_lado(c) -> void:
	var otro = cofre.inventario if cofre != null else (_reserva if _pestana == 2 else null)
	if otro == null:
		return
	var destino = otro if c.inv == jugador.inventario else jugador.inventario
	var pasadas: int = Inventario.trasladar(c.inv, c.idx, destino)
	if pasadas == 0:
		avisar("mochila.no_cabe")


# Clic en una prenda que llevas: es la que se tiñe.
func elegir_prenda(h: int) -> void:
	_vestidor.elegida = h
	_ver_personaje(true)


# Clic derecho: ponerse una prenda, o quitarse la que llevas.
func vestir(c) -> void:
	var antes: Array = jugador.puestas()
	if c.inv == jugador.equipo:
		jugador.desvestir(c.idx)
	elif c.inv.casillas[c.idx] != null and Objetos.hueco(c.inv.casillas[c.idx]["id"]) != "" and not jugador.vestir(c.inv, c.idx):
		avisar("mochila.no_cambiar")
	if jugador.puestas() != antes and c.inv != _reserva:
		_ver_personaje(true)  # para que veas cómo te queda


func _refrescar() -> void:
	if jugador == null:
		return
	if _vestidor.visible:
		_vestidor.mostrar(jugador)  # antes que las casillas: aquí se decide cuál se tiñe
	for i in _barra_casillas.size():
		_barra_casillas[i].marcada = i == jugador.seleccion
		_barra_casillas[i].actualizar()
	for c in _casillas_ui:
		c.marcada = _vestidor.visible and c.inv == jugador.equipo and c.idx == _vestidor.elegida and cofre == null
		c.actualizar()
	for c in _rejilla_cofre.get_children():
		c.actualizar()
	_refrescar_ficha()
	_refrescar_fabricacion()
	var inv = jugador.inventario
	_peso.text = tr("mochila.peso") % [String.num(inv.peso_total(), 1).replace(".", tr("formato.decimal")), "∞" if inv.infinito else String.num(inv.peso_max, 0)]


# Una fila por cada receta que ya conoces. Las que no puedes hacer ahora salen apagadas y dicen por qué.
func _refrescar_fabricacion() -> void:
	if not _bloque_fab.visible or _pestana != 0:
		return
	for h in _lista_fab.get_children():
		h.queue_free()
	var estaciones: Array = jugador.estaciones_cerca()
	var gratis: bool = jugador.inventario.infinito  # con Superdios salen todas y no piden nada
	if jugador.conocidas.is_empty() and not gratis:
		var vacio := Label.new()
		vacio.text = "mochila.sin_recetas"
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vacio.add_theme_color_override("font_color", NIEBLA)
		_lista_fab.add_child(vacio)
		return
	for id in Recetas.todas():
		if not jugador.conocidas.has(id) and not gratis:
			continue
		var por_que := Recetas.motivo(id, jugador.inventario, estaciones)
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x = 410
		var donde: String = tr("estacion." + Recetas.todas()[id]["estacion"])
		b.text = "%s\n%s%s" % [Objetos.nombre(id), tr("piezas.gratis") if gratis else Recetas.ingredientes_texto(id) + " · " + donde, "" if por_que == "" else "\n" + por_que]
		if Objetos.hueco(id) != "":
			b.text += "\n" + Objetos.efectos_texto(id)
		b.icon = Objetos.icono(id)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 44)
		b.disabled = por_que != ""
		b.pressed.connect(func(): jugador.fabricar(id))
		_lista_fab.add_child(b)


func _process(delta: float) -> void:
	if jugador == null:
		return
	_plazo_aviso -= delta
	_aviso.modulate.a = clampf(_plazo_aviso, 0.0, 1.0)
	if _vestidor.is_visible_in_tree() and Engine.get_process_frames() % 30 == 0:
		_vestidor.mostrar(jugador)  # la hora y el tiempo siguen corriendo
	_barra.visible = not esta_abierto() or true
	_construir.text = "" if esta_abierto() else Ajustes.con_teclas(jugador.texto_construccion())
	if _construir.text != "":
		_construir.add_theme_color_override("font_color", BIO if jugador.motivo_construir() == "" else Color("f0a08c"))
	_prompt.text = "" if esta_abierto() else Ajustes.con_teclas(jugador.objetivo.get("texto", ""))


func _unhandled_input(e: InputEvent) -> void:
	if jugador == null or get_tree().paused or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if Ajustes.es(e, "inventario"):
		if esta_abierto():
			cerrar()
		else:
			abrir()
		get_viewport().set_input_as_handled()
	elif piezas.visible and (Ajustes.es(e, "piezas") or Ajustes.es(e, "construir")):
		cerrar()
		if Ajustes.es(e, "construir") and jugador.construir:
			jugador.alternar_construir()
		get_viewport().set_input_as_handled()
	elif Ajustes.es(e, "tirar"):
		if esta_abierto() and _bajo_raton != null and _bajo_raton.inv == jugador.inventario:
			jugador.tirar(_bajo_raton.idx)
