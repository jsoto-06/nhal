extends Node
# Graba las seis escenas de los tutoriales con el juego de verdad y deja sus imágenes en --salida=<carpeta>/<escena>/0000.jpg...
# Con ventana de 1280x720 y --fixed-fps 24. Luego, para cada escena:
#   ffmpeg -framerate 24 -i <escena>/%04d.jpg -c:v libtheora -q:v 6 arte/videos/<escena>.ogv
# En inglés, con --idioma=en, van a arte/videos/en/ y, si se lee algo en ella, su imagen de reserva a arte/guias/en/. "pared" no tiene texto.
# En los vídeos no sale ninguna tecla: cada jugador tiene las suyas, y ya las dice la ficha.

const ESCENAS := ["fabricar", "pared", "talar", "domar", "vestir", "cocinar"]
const Trozo := preload("res://mundo/trozo.gd")
const FPS := 24.0
const TODO := Rect2(0, 0, 1280, 720)
const LISTA := Rect2(552, 126, 656, 369)     # el final de la mochila y las recetas
const PERSONAJE := Rect2(462, 126, 790, 444)  # el final de la mochila y el personaje

var p
var m
var j
var cam := Camera3D.new()
var prado := Vector3.ZERO
var _salida := ""
var _escena := ""
var _n := 0
var _corte := TODO
var _flecha := Polygon2D.new()
var _rotulo := Label.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	# Lo que hagas con el ratón o el teclado mientras graba no debe colarse en el vídeo.
	get_window().unfocusable = true
	get_window().mouse_passthrough = true
	get_viewport().gui_disable_input = true
	var solo: Array = ESCENAS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--solo="):
			solo = Array(a.trim_prefix("--solo=").split(","))
		elif a.begins_with("--salida="):
			_salida = a.trim_prefix("--salida=")
	preload("res://nucleo/guardado.gd").ruta = "user://pruebas_videos.sav"
	p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	p.interfaz.dialogo.cerrar()
	m = p.mundo
	j = p.jugador
	for n in [p, j, p.interfaz, p.interfaz.panel]:
		n.set_process_unhandled_input(false)
		n.set_process_input(false)
	m.fauna.automatica = false
	m.clima_automatico = false
	Reloj.escala = 0.0
	Reloj.hora = 9.5
	cam.fov = 45.0
	cam.far = 600.0
	add_child(cam)
	var capa := CanvasLayer.new()
	capa.layer = 100
	add_child(capa)
	_flecha.polygon = PackedVector2Array([Vector2(0, 0), Vector2(0, 34), Vector2(8, 27), Vector2(14, 40), Vector2(20, 37), Vector2(14, 25), Vector2(25, 25)])
	_flecha.color = Color("ffffff")
	var borde := Line2D.new()
	borde.points = _flecha.polygon
	borde.closed = true
	borde.width = 2.5
	borde.default_color = Color("0b1411")
	_flecha.add_child(borde)
	capa.add_child(_flecha)
	_rotulo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rotulo.offset_bottom = -40.0
	_rotulo.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo.add_theme_font_size_override("font_size", 52)
	_rotulo.add_theme_color_override("font_color", Color("e6e2d3"))
	_rotulo.add_theme_color_override("font_outline_color", Color("0b1411"))
	_rotulo.add_theme_constant_override("outline_size", 14)
	capa.add_child(_rotulo)
	prado = _prado()
	for e in solo:
		_empezar(e)
		await call("_" + e)
		print("VIDEO %s: %d imágenes" % [e, _n])
	get_tree().quit()


# A 24 imágenes por segundo se nota que la herramienta va una por detrás de la mano: se vuelve a poner en su sitio.
func _process(_delta: float) -> void:
	if j and j._modelo:
		j._modelo._process(0.0)


# Un sitio llano y despejado cerca del principio.
func _prado() -> Vector3:
	var ini: Vector3 = m.terreno.punto_inicial()
	m.generar_sincrono(ini, 3)
	for i in 700:
		var q := ini + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (30.0 + i * 0.15)
		var h: float = m.terreno.altura(q.x, q.z)
		if h > 3.0 and absf(h - m.terreno.altura(q.x + 6.0, q.z)) < 0.3 and absf(h - m.terreno.altura(q.x, q.z + 6.0)) < 0.3 and m.empujar_fuera(q, 9.5) == Vector3.ZERO:
			return _suelo(q)
	print("VIDEO MAL: no hay prado")
	return ini


func _suelo(q: Vector3) -> Vector3:
	return Vector3(q.x, m.terreno.altura(q.x, q.z), q.z)


func _empezar(e: String) -> void:
	_escena = e
	_n = 0
	_corte = TODO
	DirAccess.make_dir_recursive_absolute(_salida.path_join(e))
	p.interfaz.visible = false
	_flecha.visible = false
	_rotulo.text = ""
	j.inventario.casillas.fill(null)
	j.equipo.casillas.fill(null)
	j.seleccion = 0
	j.usar_entrada_forzada = true
	j.entrada_forzada = Vector2.ZERO
	j.cuerpo.dios = e == "pared"  # para no tener que juntar la madera
	for n in m.get_children():
		if n.get_script() == preload("res://sistemas/truco_dios.gd"):
			n.process_mode = Node.PROCESS_MODE_DISABLED
			n._cartel.visible = false
	cam.make_current()


# Pone al jugador en un sitio, mirando a otro.
func _poner(donde: Vector3, hacia: Vector3) -> void:
	j.global_position = _suelo(donde) + Vector3.UP * 0.05
	m.generar_sincrono(donde, 2)
	_girar(hacia)


func _girar(hacia: Vector3) -> void:
	var v: Vector3 = hacia - j.global_position
	j.mirar(atan2(-v.x, -v.z), -0.2)
	j._modelo.rotation.y = atan2(-v.x, -v.z)


func _mirar_desde(donde: Vector3, a: Vector3) -> void:
	cam.global_position = Vector3(donde.x, maxf(donde.y, _suelo(donde).y + 0.5), donde.z)
	cam.look_at(a)


# Deja pasar tiempo sin grabar (cargar terreno, colocar animaciones).
func _esperar(segundos: float) -> void:
	for i in ceili(segundos * FPS):
		_callar()
		await get_tree().process_frame


# MERA comenta lo que haces por primera vez, y eso para el juego.
func _callar() -> void:
	if p.interfaz.dialogo.visible:
		p.interfaz.dialogo.cerrar()
	get_tree().paused = false


# Graba "segundos"; "hacer" recibe por dónde va, de 0 a 1.
func _grabar(segundos: float, hacer := Callable()) -> void:
	var total := ceili(segundos * FPS)
	for i in total:
		if hacer.is_valid():
			hacer.call(smoothstep(0.0, 1.0, (i + 1.0) / total))
		_callar()
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im = im.get_region(Rect2i(_corte))
		im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		im.save_jpg(_salida.path_join("%s/%04d.jpg" % [_escena, _n]), 0.93)
		_n += 1
		await get_tree().process_frame


func _raton(a: Vector2, segundos := 0.7) -> void:
	var de := _flecha.position
	await _grabar(segundos, func(u): _flecha.position = de.lerp(a, u))


func _clic() -> void:
	await _grabar(0.12, func(u): _flecha.scale = Vector2.ONE * lerpf(1.0, 0.75, u))
	await _grabar(0.12, func(u): _flecha.scale = Vector2.ONE * lerpf(0.75, 1.0, u))


func _llenar(cosas: Dictionary) -> void:
	for i in cosas:
		j.inventario.casillas[i] = {"id": cosas[i][0], "n": cosas[i][1]}
	j.inventario.cambiado.emit()


# La mochila abierta, con el ratón esperando.
func _mochila(corte: Rect2) -> void:
	_corte = corte
	p.interfaz.visible = true
	p.interfaz.panel.abrir()
	p.interfaz.panel._ver_personaje(false)
	_flecha.visible = true
	_flecha.position = Vector2(1010, 440)


func _receta(id: String) -> Button:
	for h in p.interfaz.panel._lista_fab.get_children():
		if h is Button and not h.is_queued_for_deletion() and h.text.begins_with(tr("objeto." + id)):
			return h
	return null


# --- Las escenas ---

func _fabricar() -> void:
	j.conocidas = {"cuerda": true, "hacha_piedra": true, "pico_piedra": true}
	_poner(prado, prado + Vector3.FORWARD)
	_llenar({0: ["madera", 4], 1: ["baya", 6], 2: ["seta", 3], 3: ["cuerda", 2], 4: ["hueso", 2], 5: ["cuero", 2], 6: ["piedra", 2], 7: ["rama", 1], 15: ["fibra", 3]})
	_mochila(LISTA)
	await _esperar(1.0)
	await _grabar(0.8)
	var b := _receta("hacha_piedra")
	await _raton(b.get_global_rect().position + Vector2(230, b.size.y * 0.55), 0.9)
	await _grabar(0.4)
	await _clic()
	b.pressed.emit()
	await _grabar(0.6)
	await _raton(p.interfaz.panel._casillas_ui[6].get_global_rect().get_center() + Vector2(6, 6), 0.8)
	await _grabar(1.6)
	p.interfaz.panel.cerrar()


func _pared() -> void:
	_llenar({0: ["martillo", 1], 1: ["madera", 60]})
	_poner(prado + Vector3(0.4, 0, 4.4), prado)
	_mirar_desde(prado + Vector3(5.6, 4.2, 6.6), prado + Vector3(0, 1.0, -0.2))
	j.construir = true
	j.material_actual = "madera"
	j.elegir_pieza(j.PIEZAS.find("cimiento"))
	await _esperar(1.0)
	await _grabar(1.1, func(u): _fantasma(prado + Vector3(1.6 * (1.0 - u), 0, 1.2 * (1.0 - u))))
	await _pieza()
	for lado in [Vector3(0, 1.3, -1.5), Vector3(-1.5, 1.3, 0), Vector3(1.5, 1.3, 0)]:
		j.elegir_pieza(j.PIEZAS.find("pared"))
		await _grabar(0.75, func(_u): _fantasma(prado + lado))
		await _pieza()
	j.construir = false
	m.edificio.ocultar_fantasma()
	m.edificio.quitar_avisos()
	await _grabar(1.4)
	for k in m.edificio.logica.piezas.keys():
		m.edificio.quitar(k)


func _fantasma(donde: Vector3) -> void:
	j.actualizar_fantasma(donde)
	m.edificio.quitar_avisos()  # el velo rojo de lo que se quitaría confunde en un vídeo tan corto


func _pieza() -> void:
	j._modelo.golpear()
	await _grabar(0.2)
	if not j.construir_colocar():
		print("VIDEO MAL: ", j.motivo_construir())
	await _grabar(0.35)


func _talar() -> void:
	j.inventario.anadir("hacha_piedra", 1)
	var mejor := Vector3.ZERO
	var dir := Vector3.ZERO
	for t in m.trozos.values():  # un árbol mediano de copa redonda, que deja ver el tronco, con sitio alrededor
		var r: PackedFloat32Array = t.recolectables
		for b in range(0, r.size(), Trozo.PASO):
			if int(r[b]) != Trozo.T_ARBOL or r[b + 8] != 1.0 or r[b + 4] < 1.05 or r[b + 4] > 1.5 or r[b + 2] < 3.0:
				continue
			for k in 12:
				var d := Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0))
				var q := Vector3(r[b + 1], r[b + 2], r[b + 3]) - d * 1.5
				var lejos := q + d.cross(Vector3.UP) * 4.4
				if mejor == Vector3.ZERO and m.empujar_fuera(lejos, 3.0) == Vector3.ZERO and m.empujar_fuera(q, 0.6) == Vector3.ZERO and absf(_suelo(lejos).y - r[b + 2]) < 0.5 \
						and m.buscar(_suelo(q), d, 2.2).get("tipo", -1) == Trozo.T_ARBOL:
					mejor = q
					dir = d
	if mejor == Vector3.ZERO:
		print("VIDEO MAL: no hay árbol")
		return
	_poner(mejor, mejor + dir)
	var lado := dir.cross(Vector3.UP)  # a su derecha, donde lleva el hacha
	_mirar_desde(_suelo(mejor) + lado * 4.2 - dir * 0.9 + Vector3(0, 1.5, 0), _suelo(mejor) + dir * 0.8 + Vector3(0, 1.25, 0))
	await _esperar(1.0)
	await _grabar(0.7)
	for i in 8:
		j._modelo.golpear()
		j._golpe = 0.2
		await _grabar(0.25)
		var msg: String = j.interactuar()
		await _grabar(0.45)
		if j.inventario.contar("madera") > 0:
			_rotulo.text = "+%d %s" % [j.inventario.contar("madera"), tr("objeto.madera")]
			print("  ", msg)
			break
	await _grabar(1.4)


func _domar() -> void:
	_llenar({0: ["baya", 9]})
	var a = m.fauna.crear("troton", prado, false)
	_poner(prado + Vector3(5.2, 0, 0.3), prado)
	await get_tree().process_frame
	a.set_physics_process(false)
	a.global_position = _suelo(prado)
	a.rotation.y = -PI / 2.0  # la cabeza hacia ti
	_mirar_desde(prado + Vector3(3.2, 1.9, 6.2), prado + Vector3(1.4, 0.9, 0))
	j.usar_entrada_forzada = false
	j.agachado = true
	await _esperar(1.0)
	await _grabar(0.4)
	var de: Vector3 = j.global_position
	await _grabar(1.9, func(u): j.global_position = _suelo(de.lerp(prado + Vector3(2.0, 0, 0.1), u)) + Vector3.UP * 0.05)
	for i in 3:
		await _grabar(0.45)
		a._espera_comida = 0.0
		var msg: String = a.tratar(j)
		_rotulo.text = tr("fauna.domado_carga").get_slice("!", 0) + "!" if a.domado else msg
		await _grabar(0.75)
	await _grabar(0.8)
	_rotulo.text = ""
	j.agachado = false
	j.usar_entrada_forzada = true
	a.set_physics_process(true)
	j.mirar(-PI / 2.0 - 0.35, -0.2)
	j.entrada_forzada = Vector2(0, -1)
	var c0 := cam.global_position
	await _grabar(1.8, func(u): cam.global_position = c0 + Vector3(6.5 * u, 0.4 * u, 1.5 * u))
	j.entrada_forzada = Vector2.ZERO
	m.fauna.retirar(a)


func _vestir() -> void:
	_poner(prado, prado + Vector3.FORWARD)
	_llenar({0: ["piedra", 3], 5: ["capucha_piel", 1], 6: ["chaleco_piel", 1], 7: ["pantalon_piel", 1], 13: ["guantes_piel", 1], 14: ["botas_piel", 1], 15: ["mochila_cuero", 1]})
	_mochila(PERSONAJE)
	p.interfaz.panel._ver_personaje(true)
	await _esperar(1.0)
	await _grabar(0.6)
	for i in [6, 7, 14, 13, 5, 15]:
		var c = p.interfaz.panel._casillas_ui[i]
		await _raton(c.get_global_rect().get_center() + Vector2(4, 4), 0.55)
		await _clic()
		p.interfaz.panel.vestir(c)
		await _grabar(0.45)
	await _raton(Vector2(1010, 540), 0.5)
	await _grabar(1.6)
	p.interfaz.panel.cerrar()


func _cocinar() -> void:
	Reloj.hora = 19.3
	_llenar({0: ["hueso", 2], 1: ["savia_fosil", 1], 2: ["cristal", 3], 3: ["hueso", 4], 4: ["cristal", 1], 5: ["savia_fosil", 2], 6: ["carne_cruda", 1]})
	j.conocidas = {"carne_asada": true, "seta_asada": true, "compota": true, "lanza_hueso": true}
	var fuego := _suelo(prado + Vector3(0, 0, -9))
	var hoguera = m.colocar("hoguera", fuego)
	_poner(fuego + Vector3(4.6, 0, 1.0), fuego)
	_mirar_desde(fuego + Vector3(2.6, 1.9, 5.0), fuego + Vector3(0.9, 0.8, 0))
	await _esperar(1.5)
	await _grabar(0.3)
	j.entrada_forzada = Vector2(0, -1)
	for i in 60:
		if Vector2(j.global_position.x - fuego.x, j.global_position.z - fuego.z).length() < 1.7:
			break
		await _grabar(1.0 / FPS)
	j.entrada_forzada = Vector2.ZERO
	await _grabar(0.9)
	_mochila(LISTA)
	await _grabar(0.8)
	var b := _receta("carne_asada")
	await _raton(b.get_global_rect().position + Vector2(230, b.size.y * 0.55), 0.8)
	await _clic()
	b.pressed.emit()
	await _grabar(0.5)
	await _raton(p.interfaz.panel._casillas_ui[6].get_global_rect().get_center() + Vector2(6, 6), 0.7)
	await _grabar(1.6)
	p.interfaz.panel.cerrar()
	hoguera.queue_free()
	Reloj.hora = 9.5
