extends Node3D
# Escena de referencia de la Costa del Naufragio (etapas 1A, 1B y 1C). Va aparte del juego: solo lee la forma del terreno.
# Cámara libre: ratón mirar, WASD moverse, Espacio subir, C bajar, Mayús rápido, rueda velocidad,
# 1 mañana, 2 atardecer, 3 noche, V vegetación, Q calidad, H ayuda, Esc soltar el ratón (otra vez: salir).
# Con "-- --capturas" guarda fotos en arte/capturas; con "-- --medir" mide el rendimiento.

const Terreno := preload("res://mundo/terreno.gd")
const Banco := preload("res://arte/banco.gd")
const Vegetacion := preload("res://arte/vegetacion.gd")
const Restos := preload("res://arte/restos.gd")
const Mar := preload("res://arte/mar.gd")
const VestidoCosta := preload("res://arte/vestido_costa.gd")
const MaterialSuelo := preload("res://arte/material_suelo.gd")
const CERCA := 256  # metros con todo el detalle

var terreno
var camara: Camera3D
var centro: Vector3  # donde despierta el jugador en el juego
var _origen: Vector2
var _sol: DirectionalLight3D
var _entorno: Environment
var _vegetacion: Node3D
var _restos: Node3D
var _mar: ShaderMaterial
var _roca_mallas: Array = []
var _roca_piel: StandardMaterial3D
var _cielo: ProceduralSkyMaterial
var _ayuda: Label
var _velocidad := 6.0
var _momento := 1
var _giro := Vector2.ZERO


func _ready() -> void:
	terreno = Terreno.new(Banco.SEMILLA)
	centro = terreno.punto_inicial()
	_origen = Vector2(centro.x - CERCA / 2.0, centro.z - CERCA / 2.0 - 40.0).floor()
	var manchas := Mar.ruido(0.02, false)
	var rizos_a := Mar.ruido(0.03, true)
	var rizos_b := Mar.ruido(0.06, true)
	await manchas.changed
	_crear_suelo(manchas)
	_crear_agua(manchas, rizos_a, rizos_b)
	_crear_rocas()
	_vegetacion = Vegetacion.new()
	add_child(_vegetacion)
	_vegetacion.crear(terreno, centro, _roca_mallas, _roca_piel)
	_restos = Restos.new()
	add_child(_restos)
	_restos.crear(terreno, centro, preload("res://arte/planta.gdshader"))
	_crear_luz()
	camara = Camera3D.new()
	camara.fov = 65.0
	camara.far = 1500.0
	add_child(camara)
	camara.current = true
	poner_momento(1)
	poner_calidad(Ajustes.calidad)

	var args := OS.get_cmdline_user_args()
	if "--capturas" in args or "--medir" in args:
		var banco := Banco.new()
		add_child(banco)
		banco.correr(self, "1c", "--medir" in args)
		return
	_crear_ayuda()
	ir_a(Banco.VISTAS[0])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Suelo ---

func _crear_suelo(manchas: Texture2D) -> void:
	var mat := MaterialSuelo.crear(manchas)

	var cerca := Rect2(_origen, Vector2(CERCA, CERCA))
	_anadir_malla(_malla(cerca, 1.0, 0.0, Rect2()), mat)
	# El resto del mundo, con menos detalle y sin sombras, para que haya horizonte.
	var lejos := _anadir_malla(_malla(Rect2(cerca.position - Vector2(384, 384), Vector2(CERCA + 768, CERCA + 768)), 8.0, -0.15, cerca), mat)
	lejos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _anadir_malla(malla: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = malla
	m.material_override = mat
	add_child(m)
	return m


# Rejilla del terreno real, del paso indicado. "hueco" es la zona que ya cubre la malla fina.
func _malla(zona: Rect2, paso: float, baja: float, hueco: Rect2) -> ArrayMesh:
	var n := int(zona.size.x / paso) + 1
	var v := PackedVector3Array()
	var normales := PackedVector3Array()
	var ix := PackedInt32Array()
	for j in n:
		for i in n:
			var x := zona.position.x + i * paso
			var z := zona.position.y + j * paso
			v.append(Vector3(x, terreno.altura(x, z) + baja, z))
			normales.append(Vector3(terreno.altura(x - 1, z) - terreno.altura(x + 1, z), 2.0, terreno.altura(x, z - 1) - terreno.altura(x, z + 1)).normalized())
	var dentro := hueco.grow(-paso) if hueco.has_area() else Rect2()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			if dentro.has_area() and dentro.has_point(Vector2(v[a].x, v[a].z)) and dentro.has_point(Vector2(v[a + n + 1].x, v[a + n + 1].z)):
				continue
			ix.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	var datos := []
	datos.resize(Mesh.ARRAY_MAX)
	datos[Mesh.ARRAY_VERTEX] = v
	datos[Mesh.ARRAY_NORMAL] = normales
	datos[Mesh.ARRAY_INDEX] = ix
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos)
	return malla


# --- Agua ---

func _crear_agua(manchas: Texture2D, rizos_a: Texture2D, rizos_b: Texture2D) -> void:
	var mapa := Image.create(CERCA + 1, CERCA + 1, false, Image.FORMAT_RF)
	for j in CERCA + 1:
		for i in CERCA + 1:
			mapa.set_pixel(i, j, Color(terreno.altura(_origen.x + i, _origen.y + j), 0, 0))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://arte/agua.gdshader")
	mat.set_shader_parameter("alturas", ImageTexture.create_from_image(mapa))
	mat.set_shader_parameter("origen", _origen - Vector2(0.5, 0.5))
	mat.set_shader_parameter("lado", CERCA + 1.0)
	mat.set_shader_parameter("manchas", manchas)
	mat.set_shader_parameter("rizos_a", rizos_a)
	mat.set_shader_parameter("rizos_b", rizos_b)
	_mar = mat
	var agua := _anadir_malla(Mar.malla(), mat)
	agua.position = Vector3(centro.x, Terreno.NIVEL_MAR, centro.z)
	agua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Rocas ---

# Decoración con su propio azar: no toca la generación del mundo ni es recogible.
func _crear_rocas() -> void:
	_roca_mallas = VestidoCosta.mallas_de_roca()
	var mallas := _roca_mallas
	var piel := VestidoCosta.piel_de_roca()
	_roca_piel = piel
	var azar := RandomNumberGenerator.new()
	azar.seed = 2391
	for grupo in 110:
		# La mitad de los grupos, cerca de donde se despierta.
		var x := centro.x + azar.randf_range(-120.0, 120.0) * (1.0 if grupo % 2 == 0 else 0.35)
		var z: float = terreno.z_costa(x) + azar.randf_range(-34.0, 9.0)
		var grande := azar.randf() < 0.4
		for k in azar.randi_range(2, 7):
			var p := Vector3(x + azar.randfn(0.0, 1.6), 0.0, z + azar.randfn(0.0, 1.6))
			var tam := azar.randf_range(1.8, 4.5) if grande and k == 0 else azar.randf_range(0.25, 1.1)
			p.y = terreno.altura(p.x, p.z)
			if p.distance_to(centro) < 4.0:
				continue
			var malla: Mesh = mallas[azar.randi() % mallas.size()]
			var caja := malla.get_aabb()
			var escala := tam / maxf(caja.size.x, caja.size.z)
			var roca := MeshInstance3D.new()
			roca.mesh = malla
			roca.material_override = piel
			# Cada modelo trae unos 25.000 triángulos: se simplifican antes y las piedras pequeñas no se ven de lejos.
			roca.lod_bias = 0.5
			if tam < 0.6:
				roca.visibility_range_end = 70.0
				roca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			roca.basis = Basis(Vector3.UP, azar.randf() * TAU).scaled(Vector3.ONE * escala)
			# Hundida casi un tercio, para que no parezca puesta encima.
			roca.position = p + Vector3.UP * (-caja.position.y - caja.size.y * 0.3) * escala
			roca.add_to_group("roca_costa")
			add_child(roca)
	# Peñascos en la orilla: dan silueta a la costa. Lejos de donde se despierta.
	for k in 22:
		var x := centro.x + azar.randf_range(-125.0, 125.0)
		if absf(x - centro.x) < 22.0:
			continue
		var p := Vector3(x, 0.0, terreno.z_costa(x) + azar.randf_range(-6.0, 14.0))
		var malla: Mesh = mallas[azar.randi() % mallas.size()]
		var caja := malla.get_aabb()
		var escala := azar.randf_range(5.0, 10.0) / maxf(caja.size.x, caja.size.z)
		var roca := MeshInstance3D.new()
		roca.mesh = malla
		roca.material_override = piel
		roca.basis = Basis(Vector3.UP, azar.randf() * TAU) * Basis.from_scale(Vector3(1.0, azar.randf_range(1.2, 2.2), 1.0) * escala)
		roca.position = Vector3(p.x, terreno.altura(p.x, p.z) - caja.position.y * roca.basis.get_scale().y - caja.size.y * roca.basis.get_scale().y * 0.3, p.z)
		roca.add_to_group("roca_costa")
		add_child(roca)


# --- Luz ---

func _crear_luz() -> void:
	_cielo = ProceduralSkyMaterial.new()
	_cielo.sun_angle_max = 12.0
	var ruido := FastNoiseLite.new()
	ruido.frequency = 0.008
	ruido.fractal_octaves = 6
	var nubes := NoiseTexture2D.new()
	nubes.width = 1024
	nubes.height = 512
	nubes.seamless = true
	nubes.noise = ruido
	var rampa := Gradient.new()
	rampa.offsets = PackedFloat32Array([0.45, 0.85])
	rampa.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.85)])
	nubes.color_ramp = rampa
	_cielo.sky_cover = nubes
	var cielo := Sky.new()
	cielo.sky_material = _cielo
	_entorno = Environment.new()
	_entorno.background_mode = Environment.BG_SKY
	_entorno.sky = cielo
	_entorno.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_entorno.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_entorno.tonemap_mode = Environment.TONE_MAPPER_AGX
	_entorno.glow_enabled = true
	_entorno.glow_intensity = 0.4
	_entorno.fog_enabled = true
	_entorno.fog_sky_affect = 0.15
	_entorno.fog_aerial_perspective = 0.4
	_entorno.volumetric_fog_length = 120.0
	_entorno.volumetric_fog_sky_affect = 0.0
	_entorno.ssao_radius = 1.5
	_entorno.ssao_intensity = 2.0
	_entorno.adjustment_enabled = true
	var nodo := WorldEnvironment.new()
	nodo.environment = _entorno
	add_child(nodo)
	_sol = DirectionalLight3D.new()
	_sol.shadow_enabled = true
	_sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sol.directional_shadow_blend_splits = true
	add_child(_sol)


# 1 mañana, 2 atardecer, 3 noche. El sol sale por el este (+x) y se pone por el oeste.
func poner_momento(m: int) -> void:
	_momento = m
	var d: Dictionary = [
		{"sol": Vector3(0.75, 0.5, 0.45), "luz": Color("ffe4bd"), "fuerza": 2.1, "arriba": Color("3f74b8"), "horizonte": Color("b9cfdc"),
			"niebla": Color("a9c3d0"), "densa": 0.0016, "vol": 0.006, "ambiente": 0.9, "exposicion": 0.95, "nubes": Color(1.0, 0.97, 0.93)},
		{"sol": Vector3(-0.9, 0.16, 0.35), "luz": Color("ffd8c0"), "fuerza": 1.8, "arriba": Color("374a7c"), "horizonte": Color("e8b088"),
			"niebla": Color("a9929a"), "densa": 0.0018, "vol": 0.007, "ambiente": 0.95, "exposicion": 1.05, "nubes": Color(1.0, 0.62, 0.45)},
		{"sol": Vector3(0.35, 0.65, 0.65), "luz": Color("8fb0ff"), "fuerza": 0.55, "arriba": Color("0a1430"), "horizonte": Color("263a62"),
			"niebla": Color("1d2f50"), "densa": 0.0032, "vol": 0.01, "ambiente": 1.7, "exposicion": 1.25, "nubes": Color(0.12, 0.17, 0.3)},
	][m - 1]
	_sol.basis = Basis.looking_at(-(d["sol"] as Vector3).normalized())
	_sol.light_color = d["luz"]
	_sol.light_energy = d["fuerza"]
	_cielo.sky_top_color = d["arriba"]
	_cielo.sky_horizon_color = d["horizonte"]
	_cielo.ground_horizon_color = d["horizonte"]
	_cielo.ground_bottom_color = (d["horizonte"] as Color).darkened(0.5)
	_cielo.sky_cover_modulate = d["nubes"]
	_entorno.fog_light_color = d["niebla"]
	_entorno.fog_density = d["densa"]
	_entorno.volumetric_fog_density = d["vol"]
	_entorno.volumetric_fog_albedo = d["niebla"]
	_entorno.ambient_light_energy = d["ambiente"]
	_entorno.tonemap_exposure = d["exposicion"]
	var de_noche: float = [0.0, 0.03, 1.0][m - 1]
	_vegetacion.encender(de_noche)
	_restos.encender(de_noche)
	_mar.set_shader_parameter("noche", de_noche)


# 0 baja, 1 media, 2 alta: como las del juego. No se guarda: tus ajustes no cambian.
func poner_calidad(c: int) -> void:
	Ajustes.calidad = c
	Ajustes.aplicar()
	_sol.directional_shadow_max_distance = [70.0, 110.0, 160.0][c]
	_entorno.ssao_enabled = c > 0
	_entorno.volumetric_fog_enabled = c > 0


# --- Cámara libre ---

func ir_a(vista: Dictionary) -> void:
	var p: Vector3 = centro + vista["desde"]
	p.y = maxf(terreno.altura(p.x, p.z), 0.0) + 1.8 + vista["desde"].y
	camara.position = p
	_giro = Vector2(deg_to_rad(vista["giro"]), deg_to_rad(vista["mira"]))
	camara.rotation = Vector3(_giro.y, _giro.x, 0.0)


func _crear_ayuda() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	_ayuda = Label.new()
	_ayuda.position = Vector2(16, 12)
	_ayuda.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_ayuda.add_theme_constant_override("outline_size", 6)
	capa.add_child(_ayuda)


func _process(delta: float) -> void:
	if _ayuda == null or camara == null:
		return
	var d := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_C)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var rapido := 5.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	camara.position += (camara.basis * Vector3(d.x, 0, d.z) + Vector3(0, d.y, 0)) * _velocidad * rapido * delta
	var p := camara.position
	camara.position.y = maxf(p.y, maxf(terreno.altura(p.x, p.z), 0.0) + 0.5)
	_ayuda.text = "Costa del Naufragio · referencia 1C\nRatón: mirar · WASD: moverte · Espacio/C: subir y bajar · Mayús: rápido · rueda: velocidad\n1 mañana · 2 atardecer · 3 noche · V vegetación · Q calidad (%s) · H ocultar · Esc soltar ratón / salir\n%d imágenes por segundo" % [["baja", "media", "alta"][Ajustes.calidad], Engine.get_frames_per_second()]


func _unhandled_input(e: InputEvent) -> void:
	if camara == null or _ayuda == null:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_giro.x -= e.relative.x * Ajustes.factor_raton()
		_giro.y = clampf(_giro.y - e.relative.y * Ajustes.factor_raton(), -1.5, 1.5)
		camara.rotation = Vector3(_giro.y, _giro.x, 0.0)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_velocidad = minf(_velocidad * 1.25, 60.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_velocidad = maxf(_velocidad / 1.25, 1.0)
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1, KEY_2, KEY_3:
				poner_momento(e.physical_keycode - KEY_0)
			KEY_V:
				_vegetacion.visible = not _vegetacion.visible
			KEY_Q:
				poner_calidad((Ajustes.calidad + 1) % 3)
			KEY_H:
				_ayuda.visible = not _ayuda.visible
			KEY_ESCAPE:
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				else:
					get_tree().quit()
