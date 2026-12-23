extends Node
# Las fotos de los tutoriales (arte/guias/<id>.jpg): animales y regiones, dentro del mundo. Con ventana de 1280x720:
#   godot --path . --resolution 1280x720 res://pruebas/hacer_guias.tscn -- --foto [--solo=lobo,region_pantano]
# La del Bosque de Lumen y las de los guardianes salen recortadas de arte/capturas/ (corteza_lumen y escena_*_3).

const ANIMALES := {"troton": 4.6, "rastrillo": 2.0, "tigre": 4.0, "lobo": 2.9, "mandibula": 3.6}

# Regiones: desde qué lado se miran y a qué parte del radio
const DESDE := {"pantano": [0.0, 0.55], "montana": [PI / 2.0, 0.75], "desierto": [0.0, 0.55], "cumbres": [0.0, 0.75]}

var _cam := Camera3D.new()


func _ready() -> void:
	preload("res://nucleo/guardado.gd").ruta = "user://pruebas_guias.sav"
	var p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	p.interfaz.dialogo.cerrar()
	p.interfaz.visible = false
	var m = p.mundo
	var j = p.jugador
	j.set_physics_process(false)
	j.visible = false
	m.fauna.automatica = false
	m.clima_automatico = false
	Reloj.escala = 0.0
	Reloj.hora = 10.0
	_cam.fov = 45.0
	_cam.far = 600.0
	add_child(_cam)
	_cam.make_current()
	var t = m.terreno
	var solo := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--solo="):
			solo = a.trim_prefix("--solo=")
	var ini: Vector3 = t.punto_inicial()
	# Un prado llano y despejado cerca del principio
	var prado := ini
	for i in 400:
		var q := ini + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (25.0 + i * 0.5)
		if t.altura(q.x, q.z) > 3.0 and absf(t.altura(q.x, q.z) - t.altura(q.x + 4.0, q.z)) < 0.25 and t.densidad_bosque(q.x, q.z) < 0.25 and not m._rec["vestido"].en_costa(q.x, q.z):
			prado = q
			break
	for e in ANIMALES:
		if solo != "" and not e in solo.split(","):
			continue
		var sitio: Vector3 = Vector3(t.pantano.x + 14.0, 0, t.pantano.y + 9.0) if e == "mandibula" else prado
		j.global_position = Vector3(sitio.x, t.altura(sitio.x, sitio.z) + 0.5, sitio.z)
		m.generar_sincrono(sitio, 2)
		await get_tree().create_timer(1.0).timeout
		var a = m.fauna.crear(e, sitio, true)
		await get_tree().process_frame
		a.set_physics_process(false)
		a.global_position.y = maxf(t.altura(sitio.x, sitio.z), -0.1)
		a.rotation.y = PI
		a.visible = true  # el rastrillo se esconde al verte
		var lejos: float = ANIMALES[e]
		_cam.global_position = a.global_position + Vector3(0.75, 0.32, 0.75) * lejos
		_cam.look_at(a.global_position + Vector3(0, lejos * 0.16, 0))
		await _foto(e)
		m.fauna.retirar(a)
	for r in DESDE:
		if solo != "" and not "region_" + r in solo.split(","):
			continue
		var d: Vector3 = t.get(r)
		var desde: Vector3 = Vector3(d.x, 0, d.y) + Vector3(cos(DESDE[r][0]), 0, sin(DESDE[r][0])) * d.z * DESDE[r][1]
		j.global_position = Vector3(desde.x, t.altura(desde.x, desde.z) + 0.5, desde.z)
		m.generar_sincrono(desde, 2)
		_cam.global_position = Vector3(desde.x, maxf(t.altura(desde.x, desde.z), 0.0) + 2.5, desde.z)
		_cam.look_at(Vector3(d.x, t.altura(d.x, d.y) * 0.8, d.y))
		await get_tree().create_timer(2.5).timeout
		await _foto("region_" + r)
	get_tree().quit()


func _foto(id: String) -> void:
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im = im.get_region(Rect2i(0, 120, 1280, 480))
	im.resize(640, 240, Image.INTERPOLATE_LANCZOS)
	im.save_jpg("res://arte/guias/%s.jpg" % id, 0.88)
