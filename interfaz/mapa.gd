extends Control
# El minimapa de la esquina y el mapa grande. El norte está arriba y el mar abajo.
# Solo se pinta lo explorado (lo recuerda el mundo); el resto es niebla.

const Mundo := preload("res://mundo/mundo.gd")
const Cofre := preload("res://entidades/cofre.gd")
const Cama := preload("res://entidades/cama.gd")
const Estacion := preload("res://entidades/estacion.gd")
# Qué se pinta por cada clase de marca: [nombre en la leyenda, color].
const TIPOS := {
	"objetivo": Color("e8b35a"), "campamento": Color("e07a30"),
	"refugio": Color("b090ff"), "cofre": Color("b08050"),
	"ruina": Color("9fb8ff"), "cueva": Color("8a7ad0"),
	"recurso": Color("5fe0d0"), "peligro": Color("e0503c"),
	"especial": Color("f0e6c0"), "tumba": Color("ff6a55"),
}
# Las que puedes poner tú (llevan forma de banderín).
const MIAS := {"punto": Color("f2efe2"), "base": Color("4a8cff"),
	"botin": Color("ffd34d"), "cuidado": Color("ff6a55")}
const NIEBLA_MAPA := Color("101a17")
const HUESO := Color("e6e2d3")
const BIO := Color("7fd1b9")
const LADO_MINI := 170.0
const CELDAS_MINI := 40.0  # cuántas celdas de 4 m caben de lado en el minimapa

var jugador: Node3D
var mundo: Node3D
var abierto := false
var zoom := 2.0
var imagen: Image
var mini := Control.new()
var grande := Control.new()
var guia  # la flecha guía: aquí se dibuja su camino
var tipo_marca := "punto"
var lista: Array = []  # lo que se ve ahora: [tipo, posición (x, z), nombre]
var _textura: ImageTexture
var _caja_marcas := VBoxContainer.new()
var _nombre := LineEdit.new()
var _ayuda := Label.new()
var _rotulos := []  # vuelven a escribir los botones de tus marcas, por si ha cambiado el idioma
var _plazo := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini.anchor_top = 1.0
	mini.anchor_bottom = 1.0
	mini.offset_left = 20
	mini.offset_right = 20 + LADO_MINI
	mini.offset_top = -20 - LADO_MINI
	mini.offset_bottom = -20
	mini.clip_contents = true
	mini.modulate.a = 0.85
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini.draw.connect(_pintar_mini)
	add_child(mini)
	grande.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grande.visible = false
	grande.draw.connect(_pintar_grande)
	grande.gui_input.connect(_raton)
	add_child(grande)
	grande.add_child(_caja_marcas)
	_caja_marcas.add_theme_constant_override("separation", 6)
	var titulo := Label.new()
	titulo.text = "mapa.tus_marcas"
	_caja_marcas.add_child(titulo)
	var grupo := ButtonGroup.new()
	for t in MIAS:
		var b := Button.new()
		var muestra := Image.create(14, 14, false, Image.FORMAT_RGB8)
		muestra.fill(MIAS[t])
		b.icon = ImageTexture.create_from_image(muestra)
		var rotular := func(puesta: bool): b.text = ("• %s •" if puesta else "%s") % tr("mapa.mia_" + t)
		b.toggled.connect(rotular)
		_rotulos.append(func(): rotular.call(b.button_pressed))
		rotular.call(t == tipo_marca)
		b.toggle_mode = true
		b.button_group = grupo
		b.button_pressed = t == tipo_marca
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): tipo_marca = t)
		_caja_marcas.add_child(b)
	_nombre.placeholder_text = "mapa.nombre"
	_nombre.max_length = 24
	_caja_marcas.add_child(_nombre)
	var ayuda := _ayuda
	ayuda.add_theme_font_size_override("font_size", 15)
	ayuda.add_theme_color_override("font_color", Color("8fa39b"))
	_caja_marcas.add_child(ayuda)


func conectar(j: Node3D, m: Node3D) -> void:
	jugador = j
	if m == mundo:
		return
	mundo = m
	cerrar()
	imagen = Image.create(Mundo.MAPA, Mundo.MAPA, false, Image.FORMAT_RGB8)
	imagen.fill(NIEBLA_MAPA)
	for i in mundo.explorado.size():
		if mundo.explorado[i]:
			_pintar_celda(i)
	_textura = ImageTexture.create_from_image(imagen)


func alternar() -> void:
	if abierto:
		cerrar()
		return
	if not is_instance_valid(jugador):
		return
	abierto = true
	grande.visible = true
	_ayuda.text = Ajustes.con_teclas("mapa.ayuda_marcas")
	_nombre.clear()
	for r in _rotulos:
		r.call()
	lista = lugares()
	jugador.ui_abierta = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func cerrar(soltar := true) -> void:
	if not abierto:
		return
	abierto = false
	grande.visible = false
	if soltar and is_instance_valid(jugador):
		jugador.ui_abierta = false
		if not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	mini.visible = Ajustes.minimapa and not abierto and not (is_instance_valid(jugador) and jugador.ui_abierta)
	if not is_visible_in_tree() or not is_instance_valid(jugador) or not is_instance_valid(mundo):
		return
	_plazo -= delta
	if _plazo <= 0.0:
		_plazo = 0.2
		explorar()
		lista = lugares()
	mini.queue_redraw()
	if abierto:
		grande.queue_redraw()


func explorar() -> void:
	var nuevas: PackedInt32Array = mundo.explorar(jugador.global_position)
	for i in nuevas:
		_pintar_celda(i)
	if not nuevas.is_empty():
		_textura.update(imagen)


func _pintar_celda(i: int) -> void:
	var t = mundo.terreno
	var x := (i % Mundo.MAPA + 0.5) * Mundo.CELDA_MAPA
	var z := (i / Mundo.MAPA + 0.5) * Mundo.CELDA_MAPA
	var h: float = t.altura(x, z)
	var c: Color
	if h < t.NIVEL_MAR:
		c = Color("3f7f96").lerp(Color("1d3f57"), clampf(-h / 6.0, 0.0, 1.0))
	else:
		if t.en_cumbres(x, z) and h > 14.0:
			c = Color("e8eef2")
		elif t.en_desierto(x, z):
			c = Color("cfa86a")
		elif t.en_pantano(x, z):
			c = Color("56603f")
		elif h < 0.9:
			c = Color("d2bd87")
		elif h > 26.0:
			c = Color("8d8a82")
		else:
			c = Color("7f9c55").lerp(Color("3f6238"), t.densidad_bosque(x, z))
		# Un poco de sombra en las laderas, para que se vean los cerros.
		c = c.lightened(clampf((h - t.altura(x - 6.0, z - 6.0)) * 0.05, 0.0, 0.25))
		c = c.darkened(clampf((t.altura(x - 6.0, z - 6.0) - h) * 0.05, 0.0, 0.3))
	imagen.set_pixel(i % Mundo.MAPA, i / Mundo.MAPA, c)


# Los sitios que ya has pisado (o junto a los que has pasado), lo que te pide la historia y tus marcas.
func lugares() -> Array:
	var r: Array = []
	var h = mundo.historia
	var sitios := {}  # clave -> [tipo, posición, identificador de su nombre]
	var l: Dictionary = h.lugares
	sitios["consola"] = ["campamento", l["consola"], "sitio.consola"]
	sitios["imani"] = ["campamento", l["imani"], "sitio.imani"]
	sitios["sable"] = ["campamento", l["sable"], "sitio.sable"]
	sitios["teo"] = ["campamento", l["teo"], "sitio.teo"]
	sitios["reunion"] = ["campamento", l["reunion"], "sitio.reunion"]
	sitios["ruina"] = ["ruina", l["ruina"], "sitio.ruina"]
	sitios["nodo"] = ["ruina", l["nodo"], "sitio.nodo"]
	sitios["nodo2"] = ["ruina", l["nodo2"], "sitio.nodo2"]
	sitios["nodo3"] = ["ruina", l["nodo3"], "sitio.nodo3"]
	for i in [1, 2, 3]:
		sitios["estela_%d" % i] = ["ruina", l["estela_%d" % i], "sitio.estela"]
		sitios["voz_%d" % i] = ["especial", h.extras["voz_%d" % i], "sitio.voz"]
		sitios["diario_%d" % i] = ["especial", h.extras["diario_%d" % i], "sitio.diario"]
		if not h.misiones.hechos.has("pieza_%d" % i):
			sitios["pieza_%d" % i] = ["especial", l["pieza_%d" % i], "sitio.pieza"]
	sitios["cumbre"] = ["cueva", l["cumbre"], "sitio.cumbre"]
	var t = mundo.terreno
	sitios["vetas"] = ["recurso", t.montana + Vector3(0, -t.montana.z + 45.0, 0), "sitio.vetas"]
	sitios["pantano"] = ["peligro", Vector3(t.pantano.x, t.pantano.y - 30.0, 0), "sitio.pantano"]
	sitios["guarida"] = ["peligro", mundo.fauna.guarida, "sitio.guarida"]
	for k in sitios:
		var p: Vector3 = sitios[k][1]
		# "vetas" y "pantano" salen de datos del terreno, que guardan (x, z) en las dos primeras cifras.
		var xz := Vector2(p.x, p.y) if k in ["vetas", "pantano"] else Vector2(p.x, p.z)
		if mundo.visto(xz.x, xz.y):
			r.append([sitios[k][0], xz, sitios[k][2]])
	for n in mundo.get_children():
		var tipo := ""
		var nombre := ""
		if n is Cofre:
			tipo = "tumba" if n.tumba else "cofre"
			nombre = "sitio.tumba" if n.tumba else "mapa.cofre"
		elif n is Cama:
			tipo = "refugio"
			nombre = "objeto.cama"
		elif n is Estacion:
			tipo = "campamento"
			nombre = "objeto.hoguera" if n.tipo == "hoguera" else "objeto.mesa_trabajo"
		if tipo != "" and n.position.y < 150.0 and mundo.visto(n.position.x, n.position.z):
			r.append([tipo, Vector2(n.position.x, n.position.z), nombre])
	for m in mundo.marcas:
		r.append([m["tipo"], Vector2(m["x"], m["z"]), m["nombre"]])
	var d = h.destino()
	if d != null and d.y < 150.0 and not h.destino_es_tumba():  # lo cuenta la historia: sale aunque no hayas estado
		r.append(["objetivo", Vector2(d.x, d.z), "mapa.objetivo"])
	return r


# El camino de la flecha guía, llevado a la pantalla con "convertir". Vacío si está apagada.
func _camino_guia(convertir: Callable) -> PackedVector2Array:
	var r := PackedVector2Array()
	if Ajustes.guia and guia:
		for p in guia.ruta:
			r.append(convertir.call(p))
	return r


func _icono(lienzo: Control, p: Vector2, tipo: String, r: float) -> void:
	var color: Color = TIPOS[tipo] if TIPOS.has(tipo) else MIAS.get(tipo, MIAS["punto"])
	var forma: Array
	match tipo:
		"campamento": forma = [Vector2(0, -1.2), Vector2(1.2, 1), Vector2(-1.2, 1)]
		"refugio": forma = [Vector2(0, -1.2), Vector2(1.1, -0.2), Vector2(1.1, 1), Vector2(-1.1, 1), Vector2(-1.1, -0.2)]
		"cofre": forma = [Vector2(-1.1, -0.7), Vector2(1.1, -0.7), Vector2(1.1, 0.8), Vector2(-1.1, 0.8)]
		"ruina": forma = [Vector2(-1.1, -1.1), Vector2(1.1, -1.1), Vector2(1.1, 1.1), Vector2(0.4, 1.1), Vector2(0.4, -0.3), Vector2(-0.4, -0.3), Vector2(-0.4, 1.1), Vector2(-1.1, 1.1)]
		"cueva": forma = [Vector2(-1.2, 1), Vector2(-0.9, -0.4), Vector2(0, -1.1), Vector2(0.9, -0.4), Vector2(1.2, 1)]
		"recurso": forma = [Vector2(0, -1.3), Vector2(1, 0), Vector2(0, 1.3), Vector2(-1, 0)]
		"peligro": forma = [Vector2(-1.2, -1), Vector2(1.2, -1), Vector2(0, 1.2)]
		"especial": forma = [Vector2(0, -1), Vector2(0.7, -0.7), Vector2(1, 0), Vector2(0.7, 0.7), Vector2(0, 1), Vector2(-0.7, 0.7), Vector2(-1, 0), Vector2(-0.7, -0.7)]
		"objetivo": forma = [Vector2(0, -1.7), Vector2(0.45, -0.45), Vector2(1.7, 0), Vector2(0.45, 0.45), Vector2(0, 1.7), Vector2(-0.45, 0.45), Vector2(-1.7, 0), Vector2(-0.45, -0.45)]
		_: forma = [Vector2(-0.2, -1.6), Vector2(1.3, -1.0), Vector2(0.2, -0.3), Vector2(0.2, 0.4), Vector2(-0.2, 0.4)]  # banderín
	var puntos := PackedVector2Array(forma.map(func(v): return p + v * r))
	lienzo.draw_colored_polygon(puntos, color)
	puntos.append(puntos[0])
	lienzo.draw_polyline(puntos, NIEBLA_MAPA, 1.5, true)


# La flecha mira hacia donde mira el cuerpo; el abanico, hacia donde mira la cámara.
func _marca(lienzo: Control, centro: Vector2) -> void:
	var camara := Vector2.UP.rotated(-jugador.mirada().x)
	lienzo.draw_colored_polygon(PackedVector2Array([centro, centro + camara.rotated(-0.5) * 34.0, centro + camara.rotated(0.5) * 34.0]), Color(HUESO, 0.22))
	var cuerpo := Vector2.UP.rotated(-jugador.rumbo())
	var punta := PackedVector2Array([centro + cuerpo * 10.0, centro + cuerpo.rotated(2.5) * 8.0, centro - cuerpo * 3.0, centro + cuerpo.rotated(-2.5) * 8.0])
	lienzo.draw_colored_polygon(punta, HUESO)
	punta.append(punta[0])
	lienzo.draw_polyline(punta, NIEBLA_MAPA, 1.5, true)


func _celda_del_jugador() -> Vector2:
	return Vector2(jugador.global_position.x, jugador.global_position.z) / Mundo.CELDA_MAPA


func _pintar_mini() -> void:
	if _textura == null or not is_instance_valid(jugador):
		return
	var todo := Rect2(Vector2.ZERO, mini.size)
	mini.draw_rect(todo, NIEBLA_MAPA)
	# Lo que cae fuera del mundo se queda en niebla.
	var vista := Rect2(_celda_del_jugador() - Vector2.ONE * CELDAS_MINI / 2.0, Vector2.ONE * CELDAS_MINI)
	var dentro := vista.intersection(Rect2(0, 0, Mundo.MAPA, Mundo.MAPA))
	var escala := mini.size.x / CELDAS_MINI
	if dentro.has_area():
		mini.draw_texture_rect_region(_textura, Rect2((dentro.position - vista.position) * escala, dentro.size * escala), dentro)
	var senda := _camino_guia(func(p): return (p / Mundo.CELDA_MAPA - vista.position) * escala)
	if senda.size() > 1:
		mini.draw_polyline(senda, Color("4fe3c8"), 2.0, true)
	for s in lista:
		var p: Vector2 = (s[1] / Mundo.CELDA_MAPA - vista.position) * escala
		if s[0] == "objetivo":  # si queda lejos, se asoma por el borde hacia donde está
			p = p.clamp(Vector2.ONE * 9.0, mini.size - Vector2.ONE * 9.0)
		if todo.has_point(p):
			_icono(mini, p, s[0], 5.0)
	_marca(mini, mini.size / 2.0)
	mini.draw_rect(todo.grow(-1.0), Color(BIO, 0.8), false, 2.0)


func _pintar_grande() -> void:
	if _textura == null or not is_instance_valid(jugador):
		return
	grande.draw_rect(Rect2(Vector2.ZERO, grande.size), Color(0.03, 0.06, 0.05, 0.93))
	var marco := _marco()
	var lado := marco.size.x
	var celdas := Mundo.MAPA / zoom
	var centro := _celda_del_jugador()
	var origen := _origen()
	_caja_marcas.position = Vector2(marco.end.x + 20.0, marco.position.y + 40.0)  # por debajo de la hora y del objetivo
	_caja_marcas.size.x = minf(200.0, grande.size.x - marco.end.x - 30.0)
	grande.draw_texture_rect_region(_textura, marco, Rect2(origen, Vector2.ONE * celdas))
	grande.draw_rect(marco, BIO, false, 2.0)
	var letra := get_theme_default_font()
	var raton := grande.get_local_mouse_position()
	var rotulo := ""
	var senda := _camino_guia(_en_pantalla)
	for i in senda.size() - 1:
		if marco.has_point(senda[i]) and marco.has_point(senda[i + 1]):
			grande.draw_line(senda[i], senda[i + 1], Color("4fe3c8"), 2.5, true)
	for s in lista:
		var p := _en_pantalla(s[1])
		if marco.has_point(p):
			_icono(grande, p, s[0], 7.0)
			if p.distance_to(raton) < 12.0:
				var metros := roundi(s[1].distance_to(centro * Mundo.CELDA_MAPA))
				var clase: String = "mapa." + s[0] if TIPOS.has(s[0]) else "mapa.tu_marca"
				rotulo = "%s · %d m" % [tr(s[2] if s[2] != "" else clase), metros]
	_marca(grande, marco.position + (centro - origen) * lado / celdas)
	var y := marco.position.y + 76.0
	var x := marco.position.x - 190.0
	for t in TIPOS:
		_icono(grande, Vector2(x, y), t, 7.0)
		grande.draw_string(letra, Vector2(x + 18.0, y + 6.0), tr("mapa." + t), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HUESO)
		y += 30.0
	if rotulo != "":
		var ancho := letra.get_string_size(rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var donde := raton + Vector2(14, -28)
		grande.draw_rect(Rect2(donde - Vector2(8, 4), Vector2(ancho + 16.0, 28)), NIEBLA_MAPA)
		grande.draw_string(letra, donde + Vector2(0, 16), rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, HUESO)
	grande.draw_string(letra, Vector2(0, marco.position.y - 16), tr("mapa.titulo"), HORIZONTAL_ALIGNMENT_CENTER, grande.size.x, 30, HUESO)
	grande.draw_string(letra, Vector2(0, marco.end.y + 30), Ajustes.con_teclas("mapa.teclas"),
		HORIZONTAL_ALIGNMENT_CENTER, grande.size.x, 18, Color("8fa39b"))


# El cuadro del mapa en la pantalla: deja sitio a los lados para la leyenda y tus marcas.
func _marco() -> Rect2:
	var lado := minf(grande.size.y - 130.0, grande.size.x - 440.0)
	return Rect2((grande.size - Vector2.ONE * lado) / 2.0 + Vector2(0, 10), Vector2.ONE * lado)


func _origen() -> Vector2:
	var celdas := Mundo.MAPA / zoom
	return (_celda_del_jugador() - Vector2.ONE * celdas / 2.0).clamp(Vector2.ZERO, Vector2.ONE * (Mundo.MAPA - celdas))


func _en_pantalla(xz: Vector2) -> Vector2:
	var marco := _marco()
	return marco.position + (xz / Mundo.CELDA_MAPA - _origen()) * marco.size.x * zoom / Mundo.MAPA


func _del_mapa(p: Vector2) -> Vector2:
	var marco := _marco()
	return ((p - marco.position) * (Mundo.MAPA / zoom) / marco.size.x + _origen()) * Mundo.CELDA_MAPA


func poner_marca(p: Vector2) -> void:
	if not _marco().has_point(p) or mundo.marcas.size() >= Mundo.MAX_MARCAS:
		return
	var xz := _del_mapa(p)
	mundo.marcas.append({"x": xz.x, "z": xz.y, "tipo": tipo_marca, "nombre": _nombre.text.strip_edges()})
	_nombre.clear()
	_nombre.release_focus()
	lista = lugares()


func quitar_marca(p: Vector2) -> void:
	for i in range(mundo.marcas.size() - 1, -1, -1):
		if _en_pantalla(Vector2(mundo.marcas[i]["x"], mundo.marcas[i]["z"])).distance_to(p) < 14.0:
			mundo.marcas.remove_at(i)
			break
	lista = lugares()


func _raton(e: InputEvent) -> void:
	var clic := e as InputEventMouseButton
	if clic == null or not clic.pressed or not is_instance_valid(jugador):
		return
	match clic.button_index:
		MOUSE_BUTTON_WHEEL_UP: zoom = minf(zoom * 1.5, 6.0)
		MOUSE_BUTTON_WHEEL_DOWN: zoom = maxf(zoom / 1.5, 1.0)
		MOUSE_BUTTON_LEFT: poner_marca(clic.position)
		MOUSE_BUTTON_RIGHT: quitar_marca(clic.position)
	grande.accept_event()
