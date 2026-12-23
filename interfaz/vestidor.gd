extends HBoxContainer
# Tu personaje con lo que lleva puesto (se gira arrastrando) y lo que suma toda esa ropa aquí y ahora.

const Naufrago := preload("res://arte/naufrago.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const HUESO := Color("e6e2d3")
const NIEBLA := Color("8fa39b")
const BIO := Color("7fd1b9")
const AVISO := Color("f0a08c")

var _modelo: Node3D
var _suma: Label
var _ahora: Label
var _tinte: Label
var _jugador
var elegida := 0  # el hueco de la prenda que se tiñe


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	var marco := SubViewportContainer.new()
	marco.custom_minimum_size = Vector2(200, 380)
	marco.stretch = true
	marco.tooltip_text = "ropa.girar"
	marco.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_modelo.rotation.y += e.relative.x * 0.012)
	add_child(marco)
	var vista := SubViewport.new()
	vista.own_world_3d = true
	vista.transparent_bg = true
	vista.msaa_3d = Viewport.MSAA_4X
	marco.add_child(vista)
	var entorno := WorldEnvironment.new()
	entorno.environment = Environment.new()
	entorno.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.environment.ambient_light_color = Color("c8d8d4")
	entorno.environment.ambient_light_energy = 0.5
	vista.add_child(entorno)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-0.6, 0.6, 0)
	luz.light_energy = 1.2
	vista.add_child(luz)
	var camara := Camera3D.new()
	camara.position = Vector3(0, 0.98, 4.6)
	camara.fov = 27.0
	vista.add_child(camara)
	_modelo = Naufrago.crear(Color("3f8f86"))
	_modelo.rotation.y = PI + 0.4  # de cara, un poco ladeado
	vista.add_child(_modelo)

	var datos := VBoxContainer.new()
	datos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	datos.add_theme_constant_override("separation", 8)
	add_child(datos)
	_suma = _texto(datos, HUESO)
	_suma.add_theme_constant_override("line_spacing", 0)
	_ahora = _texto(datos, BIO)
	_tinte = _texto(datos, HUESO)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 3)
	datos.add_child(fila)
	for i in Objetos.TINTES.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(23, 26)
		for estado in ["normal", "hover", "pressed", "focus"]:
			var caja := StyleBoxFlat.new()
			caja.bg_color = Objetos.TINTES[i][1]
			caja.set_corner_radius_all(5)
			caja.set_border_width_all(1 if estado == "normal" else 3)
			caja.border_color = NIEBLA if estado == "normal" else HUESO
			b.add_theme_stylebox_override(estado, caja)
		if i == 0:
			b.text = "×"  # quitar el tinte
		b.pressed.connect(func(): _tenir(i))
		b.mouse_entered.connect(func(): _contar_tinte(i))
		b.focus_entered.connect(func(): _contar_tinte(i))
		b.mouse_exited.connect(func(): _contar_tinte(-1))
		fila.add_child(b)
	visibility_changed.connect(_al_verse)
	_al_verse()


func _notification(que: int) -> void:
	if que == NOTIFICATION_TRANSLATION_CHANGED and _jugador:
		_contar_tinte(-1)


# Con la mochila cerrada no gasta nada.
func _al_verse() -> void:
	_modelo.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED


func _texto(padre: Control, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", 15)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	padre.add_child(l)
	return l


# Qué prenda se tiñe y, con el ratón en un color, lo que cuesta.
func _contar_tinte(i: int) -> void:
	var c = _jugador.equipo.casillas[elegida]
	if c == null:
		_tinte.text = "ropa.ponte"
	elif i < 0:
		_tinte.text = tr("ropa.tenir") % Objetos.en_frase(c["id"])
	elif i == 0:
		_tinte.text = "ropa.quitar_tinte"
	else:
		var t: Array = Objetos.TINTES[i]
		_tinte.text = tr("ropa.tinte_cuesta").format({"tinte": tr("tinte." + t[0]).capitalize(), "n": t[3], "de": Objetos.en_frase(t[2]), "tienes": _jugador.inventario.contar(t[2])})


func _tenir(i: int) -> void:
	var por_que: String = _jugador.tenir(elegida, i)
	if por_que != "":
		_tinte.text = por_que


func mostrar(jugador) -> void:
	if _jugador != jugador or jugador.puestas() != _modelo._ropa or jugador.tintes() != _modelo._tintes:
		_jugador = jugador
		if jugador.equipo.casillas[elegida] == null:  # la primera que lleves
			elegida = maxi(0, jugador.equipo.casillas.find_custom(func(c): return c != null))
		_contar_tinte(-1)
	_modelo.vestir(jugador.puestas(), jugador.tintes())
	var lineas := PackedStringArray([tr("ropa.toda")])
	for que in Objetos.EFECTOS.keys().filter(func(q): return Objetos.sumar(jugador.puestas(), q) != 0.0):
		lineas.append("%s  %s" % [tr("efecto." + que), Objetos.con_signo(que, Objetos.sumar(jugador.puestas(), que))])
	_suma.text = "\n".join(lineas)
	var calor: float = jugador.cuerpo.temperatura_objetivo(jugador.ambiente)
	var como := "ropa.calor_bien"
	if calor < 15.0:
		como = "ropa.calor_hielo"
	elif calor < 35.0:
		como = "ropa.calor_frio"
	elif jugador.ambiente.get("bochorno", 0.0) > 0.0:
		como = "ropa.calor_sed"
	_ahora.text = tr(como) % roundi(calor)
	_ahora.add_theme_color_override("font_color", BIO if como == "ropa.calor_bien" else AVISO)
