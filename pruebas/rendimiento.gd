extends Node
# Cuánto cuesta cada sitio del juego: imagen, procesador, gráfica, dibujos, luces, memoria y tirones. Uno por ejecución, para que no se estorben:
#   godot --path . --resolution 1920x1080 res://pruebas/rendimiento.tscn -- --sitio=casa_grande [--calidad=2] [--causas] [--costes] [--foto=RUTA.png]
# Sitios: casa_pequena, casa_grande, casa_grande_fuera, exterior, bosque, animales, varios, partida (con --partida=COPIA: se lee y no se escribe).
# También explorar (corre 25 s hacia el norte) y construir (martillo en mano; con --partida, en esa obra).
# --fauna: con los animales que despiertan solos. --mira=0.6: la vista quieta en ese punto de la vuelta. --segundos=9. --red: espera a un --sitio=invitado.
# --tapa=0 o 1: dibujar o no lo que tapan las paredes. --igual: comprueba que eso no esconde nada que se tenga que ver.

const Guardado := preload("res://nucleo/guardado.gd")
const Casa := preload("res://sistemas/casa_moderna.gd")
const Avatar := preload("res://entidades/avatar.gd")
const Construccion := preload("res://sistemas/construccion.gd")
const Tipo := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE

var p
var m
var j
var e
var op := {"sitio": "exterior", "calidad": "2"}
var gira := true
var mueve := Callable()  # en los sitios donde no basta con girar la vista: recibe los segundos que lleva
var segundos := 5.0
var _empieza := 0
var _empieza_paso := 0
var _paso := 0.0   # lo que tarda el último paso de física de esa imagen, si lo hay
var _guion := 0.0  # lo que tardan los _process de una imagen; el contador de Godot solo da el peor de cada segundo


func _ready() -> void:
	if "--sitio=invitado" in OS.get_cmdline_user_args():
		await _de_visita()
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Guardado.ruta = "user://pruebas_rendimiento.sav"
	seed(1)
	for a in OS.get_cmdline_user_args():
		var par: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		op[par[0]] = par[1] if par.size() > 1 else ""
	Ajustes.calidad = int(op["calidad"])
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	var datos := {}
	if op.has("partida"):
		var propia: String = Guardado.ruta
		Guardado.ruta = op["partida"]
		datos = Guardado.leer()
		Guardado.ruta = propia
	var t := Time.get_ticks_usec()
	await p.empezar_partida(datos.get("semilla", 12345), datos)
	print("%s CARGA %.0f ms" % [op["sitio"], (Time.get_ticks_usec() - t) / 1000.0])
	Ajustes.aplicar()
	m = p.mundo
	j = p.jugador
	e = m.edificio
	p.interfaz.dialogo.cerrar()
	p._sin_guardar = -INF
	m.clima_automatico = false
	m.intensidad_lluvia = 0.0
	m.lluvia_objetivo = 0.0
	m.fauna.automatica = false
	j.usar_entrada_forzada = true
	Reloj.escala = 0.0
	Reloj.hora = float(op.get("hora", "11"))
	get_tree().physics_frame.connect(func(): _empieza_paso = Time.get_ticks_usec())
	get_tree().process_frame.connect(func():
		_empieza = Time.get_ticks_usec()
		_paso = (_empieza - _empieza_paso) / 1000.0 if _empieza_paso else 0.0
		_empieza_paso = 0)
	RenderingServer.frame_pre_draw.connect(func(): _guion = (Time.get_ticks_usec() - _empieza) / 1000.0)
	await call("_" + op["sitio"])
	m.fauna.automatica = op.has("fauna")  # la que despierta sola alrededor
	await _asentar()
	if op.has("fauna"):
		await get_tree().create_timer(6.0).timeout
	segundos = float(op.get("segundos", segundos))
	if op.has("tapa"):  # --tapa=0 o --tapa=1: no dibujar lo que tapan las paredes
		get_viewport().use_occlusion_culling = op["tapa"] == "1"
	if op.has("mira"):  # la vista fija, en esa parte de la vuelta (de 0 a 1)
		gira = false
		j.mirar(j.mirada().x + TAU * float(op["mira"]), -0.1)
		await get_tree().create_timer(0.5).timeout
	if op.has("foto"):
		get_viewport().get_texture().get_image().save_png(op["foto"])
	if op.has("red"):  # con "--red": espera a que entre otro juego lanzado con "--sitio=invitado"
		p._abrir_red(true)
		while p.red.avatares.is_empty():
			await get_tree().process_frame
		await get_tree().create_timer(4.0).timeout
	if op.has("igual"):
		await _igual()
		get_tree().quit()
		return
	await _medir(op["sitio"], segundos)
	if op.has("causas"):
		await _causas()
	if op.has("costes"):
		_costes()
	get_tree().quit()


func _asentar() -> void:
	m.generar_sincrono(j.global_position, m.radio)
	await get_tree().create_timer(3.0).timeout
	while m.hay_trabajo_pendiente():
		await get_tree().process_frame


# --- Los sitios ---

func _ir(pos: Vector3, hacia: Vector3) -> void:
	m.generar_sincrono(pos, 2)
	j.global_position = pos
	j.velocity = Vector3.ZERO
	j.mirar(atan2(pos.x - hacia.x, pos.z - hacia.z), -0.1)


func _levantar(cerca: Vector3) -> Vector3:
	var s := Casa.buscar_sitio(m, cerca)
	assert(s != Vector2i.MAX)
	await Casa.levantar(m, s, 0)
	return Vector3(s.x * 3, e.logica.piezas[Vector4i(s.x, 0, s.y, 0)]["y"], s.y * 3)


func _casa_pequena(cerca := Vector3.INF) -> void:
	# De tres por tres casillas, con lo que lleva una casa de los primeros días.
	var o: Vector3 = cerca if cerca != Vector3.INF else m.terreno.punto_inicial() + Vector3(0, 0, -60)
	var x := floori(o.x / 3.0)
	var z := floori(o.z / 3.0)
	var y: float = m.terreno.altura(o.x + 4, o.z + 4) + 2.0
	var l := {}
	var pon := func(tipo: String, mat: String, k: Vector4i, alto := 0.0): l[k + Vector4i(x, 0, z, 0)] = {"tipo": tipo, "material": mat, "hp": Construccion.hp_max(mat), "y": y + alto, "est": 1.0}
	for a in 3:
		for b in 3:
			pon.call("cimiento", "madera", Vector4i(a, 0, b, 0))
			pon.call("techo", "madera", Vector4i(a, 1, b, 0), 3.0)
		pon.call("pared_puerta" if a == 1 else "pared", "madera", Vector4i(a, 0, 0, 1))
		pon.call("pared_ventana", "madera", Vector4i(a, 0, 3, 1))
		pon.call("pared", "madera", Vector4i(0, 0, a, 2))
		pon.call("pared", "madera", Vector4i(3, 0, a, 2))
	for f in [["farol", 0, 0, 0], ["mesa_comer", 1, 1, 4], ["silla", 1, 1, 1], ["estanteria", 2, 0, 1], ["barril", 2, 2, 8], ["banco", 0, 2, 7]]:
		pon.call(f[0], "madera", Vector4i(f[1], 0, f[2], 10 + f[3]))
	for k in l:
		e.logica.piezas[k] = l[k]
		e._crear(k)
	if cerca == Vector3.INF:
		_ir(Vector3(x * 3 + 4.5, y + 0.1, z * 3 + 6.5), Vector3(x * 3 + 4.5, y, z * 3))


func _casa_grande() -> void:
	var o := await _levantar(j.global_position)
	_ir(o + Vector3(11.0, 0.1, 10.0), o + Vector3(16.5, 0, 7))


func _casa_grande_fuera() -> void:
	var o := await _levantar(j.global_position)
	_ir(o + Vector3(9, 0.5, 27), o + Vector3(9, 0, 10))
	gira = false


func _partida() -> void:
	# Dentro de la casa con más piezas alrededor.
	var mejor := 0
	var sitio := Vector3.ZERO
	for k in e.logica.piezas:
		if k.w != 0 or k.y != 0 or e.logica.piezas[k]["tipo"] != "cimiento":
			continue
		var c := Construccion.posicion(k, e.logica.piezas[k]["y"])
		var n: int = e.logica.piezas.keys().filter(func(o): return Vector2(o.x * 3 - c.x, o.z * 3 - c.z).length() < 40.0).size()
		if n > mejor and e.hay_techo(c + Vector3.UP * 0.1):
			mejor = n
			sitio = c
	print("PARTIDA %d piezas en total, %d a menos de 40 m de %s" % [e.logica.piezas.size(), mejor, sitio])
	_ir(sitio + Vector3.UP * 0.1, sitio + Vector3(0, 0, 5))


func _buscar(nota: Callable) -> Vector3:
	var t = m.terreno
	var mejor := -INF
	var r := Vector3.ZERO
	for x in range(200, int(t.LADO) - 200, 16):
		for z in range(200, int(t.LADO) - 200, 16):
			var h: float = t.altura(x, z)
			if h > 1.5 and h < 18.0 and not t.en_desierto(x, z) and not t.en_pantano(x, z) and nota.call(x, z) > mejor:
				mejor = nota.call(x, z)
				r = Vector3(x, h + 0.3, z)
	return r


func _exterior() -> void:
	var s := _buscar(func(x, z): return -absf(m.terreno.densidad_bosque(x, z) - 0.45) - 0.002 * absf(z - m.terreno.z_costa(x) + 60))
	_ir(s, s + Vector3(0, 0, -5))


func _bosque() -> void:
	var s := _buscar(func(x, z): return m.terreno.densidad_bosque(x, z) + m.terreno.densidad_bosque(x + 40, z) + m.terreno.densidad_bosque(x - 40, z) + m.terreno.densidad_bosque(x, z + 40) + m.terreno.densidad_bosque(x, z - 40))
	_ir(s, s + Vector3(0, 0, -5))


func _animales() -> void:
	_exterior()
	for i in 60:
		var v := Vector3(12.0 + i * 0.6, 0, 0).rotated(Vector3.UP, i * 2.4)
		m.fauna.crear(["troton", "troton", "lobo", "rastrillo", "tigre", "cria"][i % 6], j.global_position + v, i % 2 == 0)


func _varios() -> void:
	var o := await _levantar(j.global_position)
	for d in [Vector3(-24, 0, 0), Vector3(30, 0, 0), Vector3(-24, 0, 14)]:
		_casa_pequena(o + d)
	for i in 3:
		var a := Avatar.new()
		a.iniciar("%d" % i, Color.RED, o + Vector3(5 + i * 4, 0, 16))
		a.en_mano = "hacha_piedra"
		a.ropa = ["tunica_desierto", "botas_tejedoras", "capa_pieles"]
		a.tintes = [0, 0, 0]
		p.add_child(a)
		m.invitados.append(a)
	_ir(o + Vector3(9, 0.5, 27), o + Vector3(9, 0, 10))


# Corriendo en línea recta desde la playa hacia el norte: carga de trozos y animales que despiertan.
func _explorar() -> void:
	var o: Vector3 = m.terreno.punto_inicial()
	_ir(o, o + Vector3(0, 0, -5))
	segundos = 25.0
	mueve = func(s: float):
		var z := o.z - s * 9.0
		j.global_position = Vector3(o.x, maxf(0.0, m.terreno.altura(o.x, z)) + 0.2, z)
		j.velocity = Vector3.ZERO


# Con el martillo en la mano, dentro de la casa: se pasa la vista por las piezas y se pone y se quita una columna cada dos segundos.
func _construir() -> void:
	if op.has("partida"):
		_partida()
	else:
		await _casa_grande()
	var o: Vector3 = j.global_position
	j.inventario.casillas[0] = {"id": "martillo_tejedor", "n": 1}
	j.seleccion = 0
	j.construir = true
	j.elegir_pieza(j.PIEZAS.find("columna"))
	segundos = 10.0
	mueve = func(s: float):
		j.mirar(s * 0.8, -0.1)
		if Engine.get_physics_frames() % 2 == 0:
			j.actualizar_fantasma(o + Vector3(sin(s * 0.8) * 3.0, 1.0, cos(s * 0.8) * 3.0))


# El otro jugador: entra en la partida de este mismo ordenador, da vueltas y cuenta los animales que le llegan.
func _de_visita() -> void:
	p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	while p.jugador == null:  # si el anfitrión aún no ha abierto, se vuelve a llamar
		if not p.red.activa():
			p._unirse("127.0.0.1")
		await get_tree().create_timer(1.0).timeout
	p.jugador.usar_entrada_forzada = true
	for i in 60:  # hasta que el anfitrión termine de medir
		if not is_instance_valid(p.jugador):
			break
		p.jugador.mirar(i * TAU / 12.0, 0.0)
		p.jugador.entrada_forzada = Vector2(0, -1)
		if i % 3 == 2:
			print("INVITADO ve %d animales y %d piezas" % [p.mundo.fauna.animales.size(), p.mundo.edificio.nodos.size()])
		await get_tree().create_timer(1.0).timeout
	get_tree().quit()


# --- La medida ---

func _medir(nombre: String, segundos: float) -> Dictionary:
	var vp := get_viewport().get_viewport_rid()
	var l := PackedFloat32Array()
	var s := {"cpu": 0.0, "gpu": 0.0, "guion": 0.0, "fisica": 0.0}
	var dib := [0, 0, 0, 0]
	var fin := Time.get_ticks_usec() + int(segundos * 1000000)
	var antes := Time.get_ticks_usec()
	var inicio := antes
	var giro: float = j.mirada().x
	var tirones := []
	var cuentas := func() -> Array: return [Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, m.trozos.size(), m.fauna.animales.size()]
	var llevaba: Array = cuentas.call()
	while antes < fin:
		if mueve.is_valid():
			mueve.call((antes - inicio) / 1000000.0)
		elif gira:
			j.mirar(giro + TAU * (antes - inicio) / (segundos * 1000000.0), -0.1)
		j.cuerpo.reiniciar()
		await get_tree().process_frame
		var ahora := Time.get_ticks_usec()
		var ms := (ahora - antes) / 1000.0
		l.append(ms)
		if ms > 12.0:
			var va: Array = cuentas.call()
			var por := ["formas", "MB de texturas", "trozos", "animales"]
			tirones.append("%.1fs:%.0f(paso %.0f, guion %.0f, dibujar %.0f, grafica %.0f%s)" % [(ahora - inicio) / 1000000.0, ms, _paso, _guion, RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(vp), "".join(range(4).filter(func(i): return va[i] != llevaba[i]).map(func(i): return ", %+d %s" % [va[i] - llevaba[i], por[i]]))])
		llevaba = cuentas.call()
		antes = ahora
		s["cpu"] += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		s["gpu"] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		s["guion"] += _guion
		s["fisica"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		dib[0] = maxi(dib[0], RenderingServer.viewport_get_render_info(vp, Tipo, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		dib[1] = maxi(dib[1], RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		dib[2] = maxi(dib[2], RenderingServer.viewport_get_render_info(vp, Tipo, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME))
		dib[3] = maxi(dib[3], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var n := l.size()
	var suma := 0.0
	for v in l:
		suma += v
	l.sort()
	var luces := get_tree().root.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree() and (x is DirectionalLight3D or x.global_position.distance_to(j.global_position) < 50.0))
	var r := {"ms": suma / n}
	print("%-26s %4.0f img/s | imagen %.2f ms, 1%% peor %.1f, peor %.1f | dibujar(CPU) %.2f, grafica(GPU) %.2f, guion %.2f, fisica %.2f (peor del segundo) | dibujos %d + sombras %d, objetos %d, triangulos %dk | luces %d (con sombra %d)" % [
		nombre, 1000.0 / r["ms"], r["ms"], l[int(n * 0.99)], l[n - 1], s["cpu"] / n, s["gpu"] / n, s["guion"] / n, s["fisica"] / n, dib[0], dib[1], dib[2], dib[3] / 1000,
		luces.size(), luces.filter(func(x): return x.shadow_enabled).size()])
	if not op.has("causas") or nombre == op["sitio"]:
		var hay := {}
		for a in m.fauna.animales:
			hay[a.especie] = hay.get(a.especie, 0) + 1
		print("   animales despiertos %d %s" % [m.fauna.animales.size(), hay])
		print("   nodos %d, RAM %d MB, VRAM %d MB (texturas %d), cuerpos %d, pares de choque %d, formas compiladas al vuelo %d, tirones de mas de 12 ms: %s" % [
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), OS.get_static_memory_usage() / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, get_tree().root.find_children("*", "CollisionObject3D", true, false).size(),
			Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW), tirones])
	return r


# --igual: con el juego parado, la misma foto dibujando y sin dibujar lo que tapan las paredes, desde muchos puntos de la obra.
# Si falta algo que se tenía que ver, las dos fotos no coinciden.
func _igual() -> void:
	var camara := Camera3D.new()
	camara.fov = 70.0
	camara.far = 600.0
	add_child(camara)
	camara.current = true
	p.interfaz.visible = false
	get_tree().paused = true
	Engine.time_scale = 0.0
	var azar := RandomNumberGenerator.new()
	azar.seed = 11
	var objetos := [0, 0]
	var foto := func(tapar: bool) -> Image:
		get_viewport().use_occlusion_culling = tapar
		for i in 4:
			await RenderingServer.frame_post_draw
		var f := get_viewport().get_texture().get_image()
		f.convert(Image.FORMAT_RGB8)
		objetos[int(tapar)] += RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), Tipo, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
		return f
	var suelos: Array = e.logica.piezas.keys().filter(func(k): return k.w == 0 and Construccion.posicion(k, 0.0).distance_to(Vector3(j.global_position.x, 0, j.global_position.z)) < 40.0)
	var peor := 0
	var peor_ruido := 0
	var distinta := true
	for i in 60:
		var k: Vector4i = suelos[azar.randi() % suelos.size()]
		var lejos := 0.0 if i < 40 else 14.0  # dentro, y luego desde fuera
		var giro := azar.randf() * TAU
		camara.position = Construccion.posicion(k, e.logica.piezas[k]["y"]) + Vector3(azar.randf_range(-1, 1) + sin(giro) * lejos, 1.6 + lejos * 0.2, azar.randf_range(-1, 1) + cos(giro) * lejos)
		camara.rotation = Vector3(azar.randf_range(-0.4, 0.2), giro if lejos else azar.randf() * TAU, 0)
		var fotos := [await foto.call(false), await foto.call(false), await foto.call(true)]
		var distintos := func(a: Image, b: Image) -> int:
			var da := a.get_data()
			var db := b.get_data()
			var n := 0
			for x in range(0, da.size(), 3):
				n += int(absi(da[x] - db[x]) > 24)
			return n
		var ruido: int = distintos.call(fotos[0], fotos[1])
		var dif: int = distintos.call(fotos[0], fotos[2])
		peor_ruido = maxi(peor_ruido, ruido)
		if dif > ruido + 60:
			print("   DISTINTA %d: %d puntos (entre dos iguales, %d)" % [i, dif, ruido])
			if op.has("fotos"):
				fotos[0].save_png("%s_%d_sin.png" % [op["fotos"], i])
				fotos[2].save_png("%s_%d_con.png" % [op["fotos"], i])
		peor = maxi(peor, dif)
		if i % 15 == 0:  # que la prueba sabe ver una diferencia: sin las construcciones no puede salir la misma foto
			e.visible = false
			distinta = distinta and distintos.call(fotos[0], await foto.call(true)) > 1000
			e.visible = true
			if op.has("fotos"):
				fotos[2].save_png("%s_%d.png" % [op["fotos"], i])
	print("IGUAL %s: 60 vistas, como mucho %d puntos distintos de %d (entre dos fotos iguales, %d); objetos dibujados por foto, %d y %d; la prueba nota lo que falta: %s" % [op["sitio"], peor, get_viewport().size.x * get_viewport().size.y, peor_ruido, objetos[0] / 120, objetos[1] / 64, distinta])


# Quita una cosa cada vez y mide lo que se ahorra. Luego la devuelve.
func _causas() -> void:
	var de := func(filtro: Callable) -> Array:
		var l := []
		for k in e.nodos:
			if filtro.call(k):
				l.append(e.nodos[k])
		return l
	var vidrios: Array = e.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.material_override is StandardMaterial3D and n.material_override.transparency != 0)
	var mallas: Array = e.find_children("*", "GeometryInstance3D", true, false).filter(func(n): return n.cast_shadow == 1)
	var ver := func(l: Array, si: bool):
		for n in l:
			n.visible = si
	var luces: Array = e.find_children("*", "Light3D", true, false)
	var casos := [
		["todo", func(_si): pass],
		["sin muebles", func(si): ver.call(de.call(func(k): return k.w >= 10), si)],
		["sin construcciones", func(si): e.visible = si],
		["sin cristales", func(si): ver.call(vidrios, si)],
		["sin luces de casa", func(si): ver.call(luces, si)],
		["casa sin sombra", func(si):
			for n in mallas:
				n.cast_shadow = 1 if si else 0],
		["sin sombra del sol", func(si):
			m._sol.shadow_enabled = si
			m._luna.shadow_enabled = si],
		["sin campo ni arboles", func(si): ver.call(m.trozos.values(), si)],
		["sin rincones (SSAO)", func(si): m._entorno.ssao_enabled = si],
		["sin bordes suaves", func(si): get_viewport().msaa_3d = Viewport.MSAA_4X if si else Viewport.MSAA_DISABLED],
		["mitad de pixeles", func(si): get_viewport().scaling_3d_scale = 1.0 if si else 0.5],
		["sin letreros (HUD)", func(si): p.interfaz.visible = si],
	]
	if op["sitio"] in ["exterior", "bosque", "explorar"]:
		var clases := {}  # lo que crece en el campo, por clases
		for t in m.trozos.values():
			for n in t.find_children("*", "GeometryInstance3D", true, false):
				var clase: String = n.get_meta("clase", "suelo" if n is MeshInstance3D else "rocas y lo que se recoge")
				if not clases.has(clase):
					clases[clase] = []
				clases[clase].append(n)
		casos = [casos[0]]
		for clase in clases:
			var suyos: Array = clases[clase]
			casos.append(["sin " + clase, func(si): ver.call(suyos, si)])
			var con_sombra: Array = suyos.filter(func(n): return n.cast_shadow == 1)
			if not con_sombra.is_empty():
				casos.append(["  sin su sombra", func(si):
					for n in con_sombra:
						n.cast_shadow = 1 if si else 0])
	var bichos: Array = m.fauna.animales.filter(func(a): return a.visible)
	if bichos.size() > 10:
		var dibujados: Array = m.fauna.find_children("*", "MeshInstance3D", true, false)
		casos = [casos[0],
			["animales sin pensar ni andar", func(si):
				for a in bichos:
					a.set_physics_process(si)],
			["animales sin gestos", func(si):
				for a in bichos:
					a.set_process(si)
					for x in a.find_children("*", "AnimationPlayer", true, false):
						x.active = si],
			["animales sin sombra", func(si):
				for n in dibujados:
					n.cast_shadow = 1 if si else 0],
			["animales sin dibujar", func(si): ver.call(bichos, si)],
			["animales quietos y sin gestos", func(si):
				for a in bichos:
					a.process_mode = Node.PROCESS_MODE_INHERIT if si else Node.PROCESS_MODE_DISABLED],
		]
	for c in casos:
		c[1].call(false)
		await get_tree().create_timer(0.4).timeout
		await _medir("  " + c[0], 2.0)
		c[1].call(true)


# Lo que tarda cada tarea suelta que hace el juego al jugar y construir.
func _costes() -> void:
	var mide := func(nombre: String, f: Callable, veces := 5):
		var peor := 0.0
		var total := 0.0
		for i in veces:
			var t := Time.get_ticks_usec()
			f.call()
			var ms := (Time.get_ticks_usec() - t) / 1000.0
			total += ms
			peor = maxf(peor, ms)
		print("   COSTE %-44s %.2f ms (peor %.2f)" % [nombre, total / veces, peor])
	var aqui: Vector3 = j.global_position
	print("   piezas: %d" % e.nodos.size())
	mide.call("repasar el color de las piezas (cada 3 s)", func(): e.avanzar(3.1, 0.0))
	mide.call("lluvia sobre la obra (cada 1 s)", func(): e.avanzar(1.1, 0.001))
	mide.call("hay techo", func(): e.hay_techo(aqui))
	mide.call("altura de apoyo", func(): e.altura_apoyo(aqui))
	mide.call("buscar lo que tienes delante (10 por s)", func(): j.buscar_objetivo())
	mide.call("pieza que miras (cada paso al construir)", func(): e.pieza_cerca(aqui, 2.2))
	for t in ["pared", "suelo", "mesa_comer"]:
		mide.call("fantasma de %s (cada paso al construir)" % t, func(): e.logica.candidatos(t, aqui, m.terreno))
	if m.fauna.animales.size() > 10:
		var bichos: Array = m.fauna.animales
		var cerca: Array = bichos.filter(func(a): return a.global_position.distance_to(aqui) <= a.PENSAR)
		print("   animales: %d, a menos de %d m: %d" % [bichos.size(), bichos[0].PENSAR, cerca.size()])
		var todos := func(nombre: String, f: Callable): mide.call(nombre + " (todos, cada paso)", func():
			for a in cerca:
				f.call(a))
		todos.call("animales: el paso entero", func(a): a._physics_process(0.016))
		todos.call("animales: decidir", func(a): a._decidir(j, a.global_position.distance_to(aqui), 0.0))
		todos.call("animales: texto", func(a): a._actualizar_texto(j))
		todos.call("animales: andar", func(a): a._mover(a.frente(), 1.0, 0.016))
		todos.call("animales: solo chocar", func(a): a.move_and_slide())
		todos.call("animales: solo chocar, sin suelo ni paredes", func(a):
			a.collision_mask = 0
			a.move_and_slide()
			a.collision_mask = 1)
		todos.call("animales: troncos", func(a): m.empujar_fuera(a.global_position, 0.7))
		todos.call("animales: colores", func(a):
			for x in a._materiales:
				x[0].albedo_color = x[1])
		todos.call("animales: gestos", func(a): a._process(0.016))
	var k: Vector4i = e.pieza_cerca(aqui, 6.0)
	if k == Vector4i.MAX:
		return
	mide.call("que se caeria (al cambiar de pieza mirada)", func():
		e.avisar(Vector4i.MAX)
		e.avisar(k))
	e.quitar_avisos()
	mide.call("estabilidad (al poner una pieza)", func(): e.logica.relajar())
	mide.call("volver a formar una pieza", func(): e._crear(k))
	mide.call("guardar la partida (cada 5 min)", func(): p.guardar(false))
