extends Node
# La portada que sale al arrancar el juego: el náufrago y los monstruos en la playa de verdad, al ponerse el sol.
#   godot --path . --fullscreen res://pruebas/hacer_portada.tscn -- --foto
# Deja arte/portada.png

const Monstruo := preload("res://arte/monstruos/monstruo.gd")
# especie, adelante y a la derecha del náufrago (metros), tamaño, gesto, cuánto se gira
const REPARTO := [["gorm", 25.0, -1.5, 3.3, "aviso", 0.0], ["guardian", 17.0, 10.5, 1.9, "aviso", -0.45], ["hiemal", 18.0, -11.5, 2.2, "aviso", 0.4]]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	preload("res://nucleo/guardado.gd").ruta = "user://pruebas.sav"
	var p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	p.interfaz.dialogo.cerrar()
	p.interfaz.visible = false
	var m = p.mundo
	var j = p.jugador
	m.fauna.automatica = false
	m.clima_automatico = false
	for a in m.fauna.get_children():
		if a is Node3D:
			a.visible = false
	for b in m.get_children():
		if b.get_script() == preload("res://arte/bichos.gd"):
			b.process_mode = Node.PROCESS_MODE_DISABLED
			b.visible = false
	var ambiente: Environment = m.find_children("*", "WorldEnvironment", true, false)[0].environment
	ambiente.adjustment_enabled = true
	ambiente.adjustment_contrast = 1.18
	ambiente.adjustment_saturation = 1.25
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = 1.5  # se dibuja más grande y se reduce: bordes limpios
	get_viewport().msaa_3d = Viewport.MSAA_4X
	Reloj.escala = 0.0
	Reloj.hora = 20.0
	var s := Vector3(-sin(Reloj.angulo()), 0, -0.3).normalized()
	var der := s.cross(Vector3.UP)
	j.inventario.anadir("lanza_hierro", 1)
	j.mirar(atan2(-s.x, -s.z), 0.05)
	var yo: Vector3 = j.global_position
	var monstruos := []
	for r in REPARTO:
		var n := Monstruo.new(r[0], null)
		m.add_child(n)
		n.scale = Vector3.ONE * r[3]
		var sitio: Vector3 = yo + s * r[1] + der * r[2]
		sitio.y = m.terreno.altura(sitio.x, sitio.z)
		n.global_position = sitio
		n.rotation.y = atan2(s.x, s.z) + r[5]
		monstruos.append([n, r[4]])
		var ojos := OmniLight3D.new()  # un poco de luz por delante, para que no sean solo una sombra
		ojos.light_color = Color("ffb070") if r[0] != "hiemal" else Color("8fd0ff")
		ojos.light_energy = 5.0
		ojos.omni_range = 22.0
		m.add_child(ojos)
		ojos.global_position = sitio - s * 8.0 + Vector3.UP * 5.0
	var cam := Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	var borde := OmniLight3D.new()  # el sol recorta al náufrago por detrás
	borde.light_color = Color("ff9a4a")
	borde.light_energy = 3.0
	borde.omni_range = 5.0
	m.add_child(borde)
	borde.global_position = yo + s * 1.6 - der * 1.6 + Vector3.UP * 2.2
	cam.global_position = yo - s * 5.6 + der * 0.3 + Vector3.UP * 0.8
	cam.look_at(yo + s * 14.0 + Vector3.UP * 5.2)
	cam.make_current()
	_titulo()
	for i in 90:
		for n in monstruos:
			n[0].mover(1.0 / 30.0, n[1], 0.0, 0.5)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(1920, 1080, Image.INTERPOLATE_LANCZOS)
	im.convert(Image.FORMAT_RGB8)
	im.save_png("res://arte/portada.png")
	print("PORTADA hecha ", im.get_size())
	get_tree().quit()


func _titulo() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 50
	add_child(capa)
	var sombra := TextureRect.new()  # oscurece arriba y abajo para que se lea el título
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.34, 0.75, 1.0])
	g.colors = PackedColorArray([Color(0.02, 0.05, 0.08, 0.75), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.02, 0.03, 0.05, 0.8)])
	sombra.texture = GradientTexture2D.new()
	sombra.texture.gradient = g
	sombra.texture.fill_to = Vector2(0, 1)
	sombra.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(sombra)
	var fuente := SystemFont.new()
	fuente.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "serif"])
	var t := Label.new()
	t.text = "Nhal"
	t.add_theme_font_override("font", fuente)
	t.add_theme_font_size_override("font_size", 150)
	t.add_theme_color_override("font_color", Color("fff1d8"))
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	t.add_theme_constant_override("shadow_offset_y", 4)
	t.add_theme_constant_override("shadow_outline_size", 14)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	t.offset_top = 18
	capa.add_child(t)
