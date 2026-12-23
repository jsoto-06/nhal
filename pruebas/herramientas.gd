extends Node3D
# Toda herramienta o arma de objetos.json tiene algo que se ve en la mano. Con ventana y "-- --foto" guarda una imagen.

const Herramientas := preload("res://arte/herramientas.gd")
const Avatar := preload("res://entidades/avatar.gd")


func _ready() -> void:
	var datos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://datos/objetos.json"))
	var ids: Array = datos.keys().filter(func(k): return datos[k] is Dictionary and (datos[k].has("arma") or datos[k].has("talar") or k == "martillo"))
	var modelo := Avatar.crear_modelo(Color("3f8f86"))
	add_child(modelo)
	var bien := not ids.is_empty()
	for id in ids:
		Herramientas.poner(modelo, id)
		if modelo.get_node_or_null(Herramientas.NOMBRE) == null:
			bien = false
			print("  MAL  sin modelo: ", id)
	# El náufrago tiene sus animaciones, y la herramienta queda en el puño aunque se mueva.
	Herramientas.poner(modelo, "hacha_piedra")
	for nombre in modelo.BUCLES + ["Sword_Attack", "Punch_Jab"]:
		bien = bien and modelo._anim.has_animation(nombre) and modelo._anim.get_animation(nombre).get_track_count() > 40
	modelo.golpear()
	await get_tree().process_frame
	bien = bien and modelo._anim.current_animation == "Sword_Attack"
	var mano: Vector3 = modelo.get_node(Herramientas.NOMBRE).position
	bien = bien and mano.y > 0.3 and mano.length() < 2.0
	Herramientas.poner(modelo, "madera")
	bien = bien and modelo.get_node_or_null(Herramientas.NOMBRE) == null
	print("HERRAMIENTAS (%d): " % ids.size(), "todo bien" if bien else "MAL")
	if "--foto" in OS.get_cmdline_user_args():
		await _foto(ids, modelo)
	get_tree().quit(0 if bien else 1)


func _foto(ids: Array, modelo: Node3D) -> void:
	modelo.queue_free()
	for i in ids.size():
		var m := Avatar.crear_modelo(Color("3f8f86"))
		add_child(m)
		m.position.x = i * 1.3
		m.rotation.y = -1.1  # de medio lado, para ver la mano y el filo
		Herramientas.poner(m, ids[i])
	var camara := Camera3D.new()
	camara.position = Vector3((ids.size() - 1) * 0.65, 1.5, 7.5)
	camara.fov = 45.0
	add_child(camara)
	var sol := DirectionalLight3D.new()
	sol.rotation = Vector3(-0.8, -0.5, 0)
	add_child(sol)
	var fondo := WorldEnvironment.new()
	fondo.environment = Environment.new()
	fondo.environment.background_mode = Environment.BG_COLOR
	fondo.environment.background_color = Color("9bb0bd")
	fondo.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	fondo.environment.ambient_light_color = Color("8090a0")
	add_child(fondo)
	DisplayServer.window_set_size(Vector2i(1920, 800))
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://arte/capturas/herramientas.png")
