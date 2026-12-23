extends Node
# Mide el rendimiento de una partida de verdad: carga, tirones al recorrer el mapa, gráficos y memoria.
#   ..\godot\Godot_v4.8-stable_win64_console.exe --path . --resolution 1920x1080 -- --medir

const Trozo := preload("res://mundo/trozo.gd")
# Un recorrido por las cinco regiones (x, z), a velocidad de carrera.
const RUTA := [Vector2(520, 760), Vector2(250, 560), Vector2(200, 200), Vector2(500, 150), Vector2(800, 200), Vector2(520, 500)]
const VELOCIDAD := 30.0  # m/s: muy por encima de correr, para forzar la carga de trozos

var principal


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var calidad_antes: int = Ajustes.calidad
	await get_tree().process_frame

	var t0 := Time.get_ticks_usec()
	await principal.empezar_partida(12345)
	print("CARGA: empezar partida %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var m = principal.mundo
	var j = principal.jugador
	principal.interfaz.dialogo.cerrar()
	Reloj.activo = false
	Reloj.hora = 11.0
	_medir_trozos(m)

	await _base_grande(m, j)
	for calidad in [2, 1, 0]:
		Ajustes.calidad = calidad
		Ajustes.aplicar()
		await _recorrer(m, j, ["baja", "media", "alta"][calidad])
	Ajustes.calidad = calidad_antes
	Ajustes.aplicar()
	get_tree().quit()


# Una base enorme (como la de alguien que lleva semanas jugando): cuánto cuesta cada cosa.
func _base_grande(m, j) -> void:
	for lado in [6, 12, 18]:
		var e = m.edificio
		var centro: Vector3 = m.terreno.punto_inicial() + Vector3(0, 0, -60)
		var x0 := floori(centro.x / 3.0)
		var z0 := floori(centro.z / 3.0)
		var y: float = m.terreno.altura(centro.x, centro.z) + 2.0
		var piezas := {}
		var pieza := func(k: Vector4i, tipo: String, alto: float): piezas[k] = {"tipo": tipo, "material": "madera", "hp": 100.0, "y": alto, "est": 0.0}
		for x in lado:
			for z in lado:
				pieza.call(Vector4i(x0 + x, 0, z0 + z, 0), "cimiento", y)
				for nivel in [1, 2]:
					pieza.call(Vector4i(x0 + x, nivel, z0 + z, 0), "suelo", y + 3.0 * nivel)
		for nivel in [0, 1]:
			for i in lado:
				for par in [[Vector4i(x0 + i, nivel, z0, 1)], [Vector4i(x0 + i, nivel, z0 + lado, 1)], [Vector4i(x0, nivel, z0 + i, 2)], [Vector4i(x0 + lado, nivel, z0 + i, 2)]]:
					pieza.call(par[0], "pared", y + 3.0 * nivel)
		var t := Time.get_ticks_usec()
		e.restaurar(piezas, [])
		var crear := (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		e.logica.relajar()
		var relajar := (Time.get_ticks_usec() - t) / 1000.0
		var dentro := Vector3((x0 + lado / 2.0) * 3.0, y + 0.1, (z0 + lado / 2.0) * 3.0)
		t = Time.get_ticks_usec()
		e.logica.candidatos("pared", dentro, m.terreno)
		var fantasma := (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		e.hay_techo(dentro)
		var techo := (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		e.avanzar(1.1, 1.0)
		var lluvia := (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		e.avanzar(3.1, 0.0)
		var pintar := (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		principal.guardar(false)
		var guardar := (Time.get_ticks_usec() - t) / 1000.0
		j.global_position = dentro + Vector3(0, 0, lado * 3.0)
		j.mirar(0.0, -0.25)
		for i in 90:
			await get_tree().process_frame
		t = Time.get_ticks_usec()
		for i in 120:
			j.cuerpo.reiniciar()
			await get_tree().process_frame
		var imagen := (Time.get_ticks_usec() - t) / 120000.0
		print("BASE de %d piezas: crear %.0f ms, estabilidad %.1f ms, fantasma %.2f ms, techo %.3f ms, lluvia %.2f ms, repintar %.1f ms, guardar %.1f ms, imagen %.1f ms, dibujos %d" % [
			piezas.size(), crear, relajar, fantasma, techo, lluvia, pintar, guardar, imagen,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		for k in e.nodos:
			e.nodos[k].queue_free()
		e.nodos.clear()
		e.logica.piezas = {}
		await get_tree().process_frame


# Cuánto cuesta calcular un trozo (en segundo plano) y montarlo (esto sí detiene la imagen).
func _medir_trozos(m) -> void:
	var calcular := 0.0
	var montar := 0.0
	var peor := 0.0
	var n := 0
	for x in range(1, 15, 2):
		for z in range(1, 13, 2):
			var a := Time.get_ticks_usec()
			var d := Trozo.generar(m.terreno, x, z)
			var b := Time.get_ticks_usec()
			var t := Trozo.new()
			t.montar(d, m._rec, {}, m.terreno)
			add_child(t)
			var c := Time.get_ticks_usec()
			calcular += (b - a) / 1000.0
			montar += (c - b) / 1000.0
			peor = maxf(peor, (c - b) / 1000.0)
			n += 1
			t.free()
	print("TROZOS: calcular %.1f ms, montar %.2f ms de media (peor %.2f ms)" % [calcular / n, montar / n, peor])


func _recorrer(m, j, nombre: String) -> void:
	j.global_position = _punto(m, RUTA[0])
	m.generar_sincrono(j.global_position, m.radio)
	for i in 60:
		await get_tree().process_frame
	var tiempos := PackedFloat32Array()
	var dibujos := 0
	var triangulos := 0
	var tramo := 0
	var pos: Vector2 = RUTA[0]
	var anterior := Time.get_ticks_usec()
	while tramo < RUTA.size() - 1:
		await get_tree().process_frame
		var ahora := Time.get_ticks_usec()
		var d := (ahora - anterior) / 1000.0
		anterior = ahora
		tiempos.append(d)
		pos = pos.move_toward(RUTA[tramo + 1], VELOCIDAD * d / 1000.0)
		if pos == RUTA[tramo + 1]:
			tramo += 1
		j.global_position = _punto(m, pos)
		j.velocity = Vector3.ZERO
		j.cuerpo.reiniciar()
		var dir: Vector2 = RUTA[mini(tramo + 1, RUTA.size() - 1)] - pos
		j.mirar(atan2(-dir.x, -dir.y), -0.2)
		dibujos = maxi(dibujos, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		triangulos = maxi(triangulos, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	tiempos.sort()
	var suma := 0.0
	var lentas := 0
	for t in tiempos:
		suma += t
		lentas += 1 if t > 16.7 else 0
	var n := tiempos.size()
	print("CALIDAD %s: %.0f img/s de media, el 1%% más lento %.1f ms, la peor %.1f ms, %d por debajo de 60 img/s de %d" % [
		nombre, 1000.0 * n / suma, tiempos[int(n * 0.99)], tiempos[n - 1], lentas, n])
	print("  dibujos máx %d, triángulos máx %d, memoria de vídeo %d MB, memoria del juego %d MB" % [dibujos, triangulos,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
		OS.get_static_memory_usage() / 1048576])


func _punto(m, p: Vector2) -> Vector3:
	return Vector3(p.x, maxf(0.0, m.terreno.altura(p.x, p.y)) + 1.0, p.y)
