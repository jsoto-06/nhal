extends Node
# Fotos y medidas desde los mismos puntos de vista, para la escena nueva y para el juego original.
# La escena tiene que ofrecer: camara, ir_a(vista), poner_momento(1..3) y poner_calidad(0..2).

const SEMILLA := 12345
# "desde" es relativo al punto donde despierta el jugador (y: metros por encima de la altura de ojos).
const VISTAS := [
	{"nombre": "playa", "desde": Vector3(-20, 0.3, 8), "giro": -90.0, "mira": -8.0},
	{"nombre": "mar", "desde": Vector3(0, 0.5, -6), "giro": 180.0, "mira": -8.0},
	{"nombre": "tierra", "desde": Vector3(2, 0.0, 14), "giro": 5.0, "mira": -4.0},
	{"nombre": "orilla", "desde": Vector3(8, 0.8, 14), "giro": 128.0, "mira": -20.0},
	{"nombre": "alta", "desde": Vector3(-48, 16, 34), "giro": -55.0, "mira": -18.0},
	{"nombre": "bosque", "desde": Vector3(-6, 0.3, -62), "giro": 20.0, "mira": -6.0},
	{"nombre": "capsula", "desde": Vector3(-1.5, 0.6, 0.5), "giro": -37.0, "mira": -10.0},
	{"nombre": "restos", "desde": Vector3(15, 3.0, -1), "giro": 55.0, "mira": -16.0},
]
const MOMENTOS := ["", "manana", "atardecer", "noche"]


func correr(escena: Node, prefijo: String, medir: bool) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	if medir:
		await _medir(escena, prefijo)
	else:
		await _fotos(escena, prefijo)
	get_tree().quit()


func _esperar(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _fotos(escena: Node, prefijo: String) -> void:
	var carpeta := ProjectSettings.globalize_path("res://arte/capturas")
	DirAccess.make_dir_recursive_absolute(carpeta)
	FileAccess.open(carpeta + "/.gdignore", FileAccess.WRITE).close()  # Godot no las importa
	escena.poner_calidad(2)
	for m in [1, 2, 3]:
		escena.poner_momento(m)
		for v in VISTAS:
			escena.ir_a(v)
			await _esperar(90)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [carpeta, prefijo, v["nombre"], MOMENTOS[m]])
	print("Capturas en ", carpeta)


func _medir(escena: Node, prefijo: String) -> void:
	print("MEDIDA %s a %s" % [prefijo, str(get_viewport().get_visible_rect().size)])
	for calidad in [2, 1, 0]:
		escena.poner_calidad(calidad)
		var ms := PackedFloat32Array()
		var dibujos := 0
		var triangulos := 0
		for m in [1, 3]:
			escena.poner_momento(m)
			for v in VISTAS:
				escena.ir_a(v)
				await _esperar(60)
				var antes := Time.get_ticks_usec()
				for i in 200:
					await get_tree().process_frame
					var ahora := Time.get_ticks_usec()
					ms.append((ahora - antes) / 1000.0)
					antes = ahora
				dibujos = maxi(dibujos, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
				triangulos = maxi(triangulos, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		ms.sort()
		var media := 0.0
		for t in ms:
			media += t
		media /= ms.size()
		print("CALIDAD %s: %.0f img/s de media, el 1%% más lento %.1f ms, la peor %.1f ms; dibujos %d, triángulos %d, memoria de vídeo %d MB, ventana %s" % [
			["baja", "media", "alta"][calidad], 1000.0 / media, ms[int(ms.size() * 0.99)], ms[ms.size() - 1], dibujos, triangulos,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576, str(DisplayServer.window_get_size())])
