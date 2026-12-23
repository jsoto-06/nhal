extends Node
# El icono del juego: el casco del náufrago sobre un cielo de atardecer. Deja arte/icono.png (256) y arte/icono.ico.
#   godot --path . res://pruebas/hacer_icono.tscn -- --foto
# Se dibuja grande y se reduce: así quedan suaves los bordes.

const Naufrago := preload("res://arte/naufrago.gd")
const LADO := 1024
const TAMANOS := [16, 24, 32, 48, 64, 128, 256]


func _ready() -> void:
	var v := SubViewport.new()
	v.size = Vector2i(LADO, LADO)
	v.transparent_bg = true
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_8X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var n: Node3D = Naufrago.crear(Color("3f8f86"))
	v.add_child(n)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0, 0, 0, 0)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("8fb0c8")
	e.environment.ambient_light_energy = 0.55
	e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	v.add_child(e)
	for l in [[Vector3(-35, 200, 0), "fff0dc", 1.5], [Vector3(-10, 60, 0), "ff7a30", 2.2], [Vector3(-10, -60, 0), "7fd1ff", 0.8]]:
		var luz := DirectionalLight3D.new()
		luz.rotation_degrees = l[0]
		luz.light_color = Color(l[1])
		luz.light_energy = l[2]
		v.add_child(luz)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.58
	v.add_child(cam)
	cam.position = Vector3(-0.9, 1.75, -3.0)
	cam.look_at(Vector3(0.0, 1.655, 0))
	for i in 30:
		await get_tree().process_frame
	var cabeza := v.get_texture().get_image()
	cabeza.convert(Image.FORMAT_RGBA8)
	var im := _fondo()
	im.blend_rect(cabeza, Rect2i(0, 0, LADO, LADO), Vector2i.ZERO)
	_recortar(im)
	_a(im, 256).save_png("res://arte/icono.png")
	_guardar_ico(im)
	print("ICONO hecho")
	get_tree().quit()


func _fondo() -> Image:
	var im := Image.create(LADO, LADO, false, Image.FORMAT_RGBA8)
	for y in LADO:
		var k := y / float(LADO)
		var c := Color("0e2430").lerp(Color("e8693a"), smoothstep(0.1, 0.95, k))
		im.fill_rect(Rect2i(0, y, LADO, 1), c)
		var ancho := sqrt(maxf(0.0, 0.41 * 0.41 - pow(k - 0.47, 2.0))) * LADO  # un sol grande detrás del casco
		im.fill_rect(Rect2i(int(LADO * 0.5 - ancho), y, int(ancho * 2.0), 1), Color("ffb347").lerp(Color("f2542d"), smoothstep(0.1, 0.9, k)))
	return im


# Las esquinas redondas.
func _recortar(im: Image) -> void:
	var r := LADO * 0.2
	for y in LADO:
		for x in LADO:
			var d := Vector2(maxf(maxf(r - x, x - (LADO - 1 - r)), 0.0), maxf(maxf(r - y, y - (LADO - 1 - r)), 0.0)).length()
			if d > r:
				im.set_pixel(x, y, Color(0, 0, 0, 0))


func _a(im: Image, lado: int) -> Image:
	var c: Image = im.duplicate()
	c.resize(lado, lado, Image.INTERPOLATE_LANCZOS)
	return c


# Un .ico es una lista de dibujos: el de 256 va en PNG y los demás en mapa de bits, que es lo que entienden todos los programas.
func _guardar_ico(im: Image) -> void:
	var datos := TAMANOS.map(func(t): return _a(im, t).save_png_to_buffer() if t == 256 else _mapa(_a(im, t)))
	var f := FileAccess.open("res://arte/icono.ico", FileAccess.WRITE)
	f.store_16(0)
	f.store_16(1)
	f.store_16(TAMANOS.size())
	var sitio := 6 + 16 * TAMANOS.size()
	for i in TAMANOS.size():
		f.store_8(TAMANOS[i] % 256)
		f.store_8(TAMANOS[i] % 256)
		f.store_16(0)
		f.store_16(1)
		f.store_16(32)
		f.store_32(datos[i].size())
		f.store_32(sitio)
		sitio += datos[i].size()
	for d in datos:
		f.store_buffer(d)


func _mapa(im: Image) -> PackedByteArray:
	var t := im.get_width()
	var b := StreamPeerBuffer.new()
	for n in [40, t, t * 2]:
		b.put_32(n)
	b.put_16(1)
	b.put_16(32)
	for n in 6:
		b.put_32(0)
	for y in range(t - 1, -1, -1):  # de abajo arriba, en azul, verde, rojo y transparencia
		for x in t:
			var c := im.get_pixel(x, y)
			for n in [c.b8, c.g8, c.r8, c.a8]:
				b.put_u8(n)
	var mascara := PackedByteArray()
	mascara.resize(((t + 31) / 32) * 4 * t)
	b.put_data(mascara)
	return b.data_array
