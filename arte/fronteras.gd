extends "res://arte/comparar_original.gd"
# Fotos del juego en el borde de cada región, para ver que la Costa se funde con ellas sin cortes.
# godot --path . res://arte/fronteras.tscn -- nombre   (guarda arte/capturas/nombre_region.png)


func _ready() -> void:
	Reloj.activo = false
	mundo = Mundo.new()
	add_child(mundo)
	mundo.iniciar(Banco.SEMILLA)
	mundo.clima_automatico = false
	_cuerpo = Avatar.new()
	add_child(_cuerpo)
	_cuerpo.iniciar("", Color.WHITE, mundo.terreno.punto_inicial())
	_cuerpo.visible = false
	mundo.jugador = _cuerpo
	camara = Camera3D.new()
	camara.fov = 70.0
	camara.far = 600.0
	add_child(camara)
	camara.current = true
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	poner_momento(1)
	var t = mundo.terreno
	var bordes := {"lumen": Vector2(520, 420)}
	for region in ["pantano", "desierto", "montana", "cumbres"]:
		var r: Vector3 = t.get(region)
		bordes[region] = Vector2(r.x, r.y + r.z)
	var nombre: String = OS.get_cmdline_user_args()[0]
	for region in bordes:
		var b: Vector2 = bordes[region]
		var p := Vector3(b.x, maxf(t.altura(b.x, b.y), 0.0) + 28.0, b.y + 30.0)
		camara.position = p
		camara.rotation = Vector3(deg_to_rad(-32.0), 0.0, 0.0)
		_cuerpo.destino = p
		_cuerpo.position = p
		mundo.generar_sincrono(p, mundo.radio)
		for i in 90:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://arte/capturas/%s_%s.png" % [nombre, region])
	get_tree().quit()
