extends Control
# La caja de diálogo, abajo. Mientras está abierta el juego se detiene. Intro, E, Espacio o clic pasan de frase.

const Texto := preload("res://nucleo/texto.gd")

var lineas: Array = []     # [quién, frase]: identificadores de idiomas/ (la frase, como en Texto.frase)
var al_cerrar: Callable
var pausa := true          # en red no: el mundo sigue para los demás
var _quien: Label
var _que: Label
var _ayuda: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var fondo := PanelContainer.new()
	fondo.anchor_left = 0.5
	fondo.anchor_right = 0.5
	fondo.anchor_top = 1.0
	fondo.anchor_bottom = 1.0
	fondo.offset_left = -420
	fondo.offset_right = 420
	fondo.offset_top = -290
	fondo.offset_bottom = -110
	fondo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.043, 0.08, 0.067, 0.94)
	estilo.border_color = Color("7fd1b9")
	estilo.border_width_left = 4
	estilo.set_content_margin_all(22)
	fondo.add_theme_stylebox_override("panel", estilo)
	add_child(fondo)
	var caja := VBoxContainer.new()
	fondo.add_child(caja)
	_quien = _etiqueta(caja, Color("e8b35a"), 22)
	_que = _etiqueta(caja, Color("e6e2d3"), 22)
	_que.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_que.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ayuda = _etiqueta(caja, Color("8fa39b"), 14)
	Ajustes.mando.dialogo = self


func _etiqueta(padre: Control, color: Color, tam: int) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", tam)
	padre.add_child(l)
	return l


func mostrar(nuevas: Array) -> void:
	lineas.append_array(nuevas)
	if not lineas.is_empty():
		visible = true
		if pausa:
			get_tree().paused = true
		Texto.en("", _pintar)  # puede haberlo provocado un invitado que juega en otro idioma


func _pintar() -> void:
	_quien.text = lineas[0][0]
	_ayuda.text = Ajustes.con_teclas("dialogo.ayuda")
	_que.text = Ajustes.con_teclas(Texto.frase(lineas[0][1]))


func siguiente() -> void:
	lineas.pop_front()
	if lineas.is_empty():
		cerrar()
	else:
		_pintar()


func cerrar() -> void:
	if not visible:
		return
	lineas.clear()
	visible = false
	if pausa:
		get_tree().paused = false
	if al_cerrar:
		al_cerrar.call()


func _input(e: InputEvent) -> void:
	if not visible:
		return
	var tecla := e as InputEventKey
	var clic := e as InputEventMouseButton
	if tecla and tecla.pressed and not tecla.echo and tecla.physical_keycode == KEY_ESCAPE:
		cerrar()
	elif (tecla and tecla.pressed and not tecla.echo and (tecla.physical_keycode in [KEY_ENTER, KEY_KP_ENTER] or Ajustes.es(tecla, "interactuar") or Ajustes.es(tecla, "saltar"))) \
			or (clic and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT):
		siguiente()
	if tecla or clic:
		get_viewport().set_input_as_handled()
