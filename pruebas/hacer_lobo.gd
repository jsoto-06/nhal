extends Node3D
# Hace el lobo con formas propias (malla y animaciones) y lo guarda en arte/modelos/lobo/lobo.scn, para que
# se use igual que los modelos descargados. Con "-- --foto" además saca imágenes. Mide 0,8 m de alto en la cruz.
#   godot --path . res://pruebas/hacer_lobo.tscn -- --foto

const RUTA := "res://arte/modelos/lobo/lobo.scn"
const LOMO := Color("4a423a")
const COSTADO := Color("948470")
const VIENTRE := Color("dccdb4")
const OSCURO := Color("1a1716")
const LADOS := 14

var _pelo: StandardMaterial3D
var _raiz: Node3D
var _azar := RandomNumberGenerator.new()


# Un tubo que pasa por los anillos [centro, ancho, alto]. "bajo" es para las patas, que van hacia abajo.
func _tubo(anillos: Array, tono: Callable, bajo := false) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var puntos := []
	for a in anillos:
		var fila := []
		for k in LADOS:
			var g := k * TAU / LADOS
			var fuera := Vector3(cos(g) * a[1], 0, sin(g) * a[2]) if bajo else Vector3(cos(g) * a[1], sin(g) * a[2], 0)
			fila.append(a[0] + fuera)
			s.set_color(tono.call(sin(g), a[0]).lightened(_azar.randf_range(0.0, 0.07)))
			s.set_uv(Vector2(float(k) / LADOS, a[0].y if bajo else a[0].z))
			s.add_vertex(a[0] + fuera)
		puntos.append(fila)
	for i in anillos.size() - 1:
		var medio: Vector3 = (anillos[i][0] + anillos[i + 1][0]) * 0.5
		for k in LADOS:
			var j := (k + 1) % LADOS
			for t in [[[i, k], [i + 1, k], [i + 1, j]], [[i, k], [i + 1, j], [i, j]]]:
				var p: Array = t.map(func(v): return puntos[v[0]][v[1]])
				# En Godot la cara buena es la que se ve en el sentido del reloj.
				if (p[1] - p[0]).cross(p[2] - p[0]).dot((p[0] + p[1] + p[2]) / 3.0 - medio) > 0.0:
					t.reverse()
				for v in t:
					s.add_index(v[0] * LADOS + v[1])
	s.generate_normals()
	return s.commit()


func _poner(padre: Node3D, nombre: String, malla: Mesh, pos := Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = nombre
	m.mesh = malla
	m.position = pos
	m.material_override = mat if mat else _pelo
	padre.add_child(m)
	return m


func _junta(padre: Node3D, nombre: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nombre
	n.position = pos
	padre.add_child(n)
	return n


func _bola(r: float) -> SphereMesh:
	var b := SphereMesh.new()
	b.radius = r
	b.height = r * 2.0
	b.radial_segments = 10
	b.rings = 6
	return b


func _liso(color: Color, brillo := 0.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = brillo
	return m


# Oscuro por arriba, gris a los lados y claro por debajo.
func _manto(alto: float, _p: Vector3) -> Color:
	return COSTADO.lerp(LOMO, smoothstep(0.25, 0.85, alto)) if alto > 0.0 else COSTADO.lerp(VIENTRE, smoothstep(0.1, 0.7, -alto))


func _cara(alto: float, p: Vector3) -> Color:
	var c := _manto(alto * 0.9, p)
	return c.lerp(VIENTRE, 0.55) if alto < 0.35 and p.z < -0.14 else c


func _pata(_alto: float, p: Vector3) -> Color:
	return COSTADO.lerp(VIENTRE, clampf(-p.y * 2.2, 0.0, 0.75))


func _modelar() -> Node3D:
	_azar.seed = 7
	_pelo = StandardMaterial3D.new()
	_pelo.vertex_color_use_as_albedo = true
	_pelo.vertex_color_is_srgb = true
	_pelo.roughness = 0.95
	# Mechones: ruido estirado a lo largo del cuerpo.
	var ruido := FastNoiseLite.new()
	ruido.frequency = 0.11
	var im := Image.create(128, 128, true, Image.FORMAT_RGB8)
	for x in 128:
		for y in 128:
			var v := clampf(0.86 + 0.42 * ruido.get_noise_2d(x * 2.2, y * 0.45), 0.5, 1.0)
			im.set_pixel(x, y, Color(v, v, v))
	im.generate_mipmaps()
	_pelo.albedo_texture = ImageTexture.create_from_image(im)
	_pelo.uv1_scale = Vector3(4, 5, 1)

	var raiz := Node3D.new()
	raiz.name = "Lobo"
	var mira := _junta(raiz, "Mira", Vector3.ZERO)
	mira.rotation.y = PI  # los demás modelos miran hacia +z
	var cuerpo := _junta(mira, "Cuerpo", Vector3.ZERO)
	_poner(cuerpo, "Tronco", _tubo([
		[Vector3(0, 0.65, 0.50), 0.02, 0.02], [Vector3(0, 0.65, 0.48), 0.06, 0.065], [Vector3(0, 0.65, 0.43), 0.10, 0.115], [Vector3(0, 0.65, 0.34), 0.128, 0.145],
		[Vector3(0, 0.635, 0.22), 0.125, 0.14], [Vector3(0, 0.63, 0.06), 0.12, 0.135], [Vector3(0, 0.61, -0.10), 0.145, 0.17],
		[Vector3(0, 0.605, -0.24), 0.16, 0.20], [Vector3(0, 0.63, -0.36), 0.155, 0.20], [Vector3(0, 0.69, -0.45), 0.12, 0.15],
		[Vector3(0, 0.73, -0.50), 0.03, 0.04]], _manto))
	var cabeza := _junta(cuerpo, "Cabeza", Vector3(0, 0.70, -0.38))
	_poner(cabeza, "Cuello", _tubo([
		[Vector3(0, -0.03, 0.12), 0.05, 0.06], [Vector3(0, 0.0, 0.05), 0.14, 0.17], [Vector3(0, 0.05, -0.06), 0.15, 0.17],
		[Vector3(0, 0.11, -0.15), 0.125, 0.14], [Vector3(0, 0.15, -0.22), 0.10, 0.11], [Vector3(0, 0.16, -0.25), 0.04, 0.05]], _manto))
	var craneo := _junta(cabeza, "Craneo", Vector3(0, 0.16, -0.18))
	var gordo := Vector3(1.12, 1.16, 0.88)  # más hocico y menos morro de zorro
	_poner(craneo, "Cara", _tubo([
		[Vector3(0, 0.0, 0.05), 0.03, 0.03], [Vector3(0, 0.005, 0.02), 0.095, 0.085], [Vector3(0, 0.0, -0.05), 0.105, 0.088],
		[Vector3(0, -0.01, -0.11), 0.082, 0.072], [Vector3(0, -0.025, -0.155), 0.052, 0.046], [Vector3(0, -0.03, -0.22), 0.042, 0.036],
		[Vector3(0, -0.032, -0.275), 0.034, 0.030], [Vector3(0, -0.032, -0.295), 0.012, 0.012]], _cara))
	var mandibula := _junta(craneo, "Boca", Vector3(0, -0.055, -0.09))
	_poner(mandibula, "Quijada", _tubo([
		[Vector3(0, 0.0, 0.03), 0.02, 0.01], [Vector3(0, -0.005, 0.0), 0.05, 0.022], [Vector3(0, -0.008, -0.09), 0.032, 0.016],
		[Vector3(0, -0.004, -0.165), 0.022, 0.012], [Vector3(0, -0.002, -0.18), 0.006, 0.005]], func(_a, _p): return VIENTRE))
	for n in [craneo.get_node("Cara"), mandibula]:
		n.scale = gordo
	_poner(craneo, "Hocico", _bola(0.019), Vector3(0, -0.02, -0.258), _liso(OSCURO, 0.25))
	for lado in [-1.0, 1.0]:
		var n := "I" if lado < 0.0 else "D"
		var ojo := _liso(Color("e0a020"), 0.15)
		ojo.emission_enabled = true
		ojo.emission = Color("e0a020")
		ojo.emission_energy_multiplier = 0.25
		_poner(craneo, "Ojo" + n, _bola(0.0125), Vector3(lado * 0.060, 0.029, -0.108), ojo)
		_poner(craneo, "Pupila" + n, _bola(0.0065), Vector3(lado * 0.065, 0.030, -0.117), _liso(OSCURO, 0.1))
		var oreja := _junta(craneo, "Oreja" + n, Vector3(lado * 0.068, 0.075, 0.0))
		oreja.rotation = Vector3(-0.1, -lado * 0.35, -lado * 0.28)
		oreja.scale = Vector3(1.35, 1.0, 1.4)
		_poner(oreja, "Punta", _tubo([[Vector3(0, -0.02, 0), 0.036, 0.018], [Vector3(0, 0.03, 0), 0.034, 0.016],
			[Vector3(0, 0.08, 0.004), 0.018, 0.010], [Vector3(0, 0.115, 0.006), 0.002, 0.002]], func(_a, _p): return LOMO, true))
		_poner(oreja, "Dentro", _tubo([[Vector3(0, -0.01, -0.012), 0.02, 0.008], [Vector3(0, 0.03, -0.011), 0.021, 0.008],
			[Vector3(0, 0.082, -0.004), 0.004, 0.003]], func(_a, _p): return VIENTRE.darkened(0.25), true))
		var hombro := _junta(cuerpo, "Hombro" + n, Vector3(lado * 0.088, 0.60, -0.27))
		_poner(hombro, "Brazo", _tubo([[Vector3(0, 0.08, 0.02), 0.03, 0.05], [Vector3(0, 0.0, 0.01), 0.062, 0.095], [Vector3(0, -0.14, 0.03), 0.048, 0.062],
			[Vector3(0, -0.28, 0.035), 0.033, 0.037], [Vector3(0, -0.31, 0.035), 0.012, 0.014]], _pata, true))
		var codo := _junta(hombro, "Codo" + n, Vector3(0, -0.27, 0.035))
		_poner(codo, "Cana", _tubo([[Vector3(0, 0.03, 0), 0.012, 0.014], [Vector3(0, 0, 0), 0.032, 0.036], [Vector3(0, -0.15, -0.012), 0.025, 0.027],
			[Vector3(0, -0.26, -0.02), 0.027, 0.029], [Vector3(0, -0.295, -0.04), 0.037, 0.055], [Vector3(0, -0.33, -0.045), 0.037, 0.06]], func(_a, _p): return VIENTRE.darkened(0.12), true))
		var cadera := _junta(cuerpo, "Cadera" + n, Vector3(lado * 0.078, 0.62, 0.34))
		_poner(cadera, "Muslo", _tubo([[Vector3(0, 0.08, 0.02), 0.03, 0.05], [Vector3(0, 0.0, 0.0), 0.068, 0.115], [Vector3(0, -0.13, -0.035), 0.054, 0.085],
			[Vector3(0, -0.26, -0.065), 0.035, 0.045], [Vector3(0, -0.29, -0.065), 0.012, 0.014]], _pata, true))
		var rodilla := _junta(cadera, "Rodilla" + n, Vector3(0, -0.25, -0.065))
		_poner(rodilla, "Corvejon", _tubo([[Vector3(0, 0.03, 0), 0.014, 0.016], [Vector3(0, 0, 0), 0.034, 0.044], [Vector3(0, -0.09, 0.065), 0.026, 0.034],
			[Vector3(0, -0.15, 0.11), 0.024, 0.03], [Vector3(0, -0.24, 0.10), 0.022, 0.025], [Vector3(0, -0.30, 0.09), 0.025, 0.028],
			[Vector3(0, -0.335, 0.065), 0.035, 0.052], [Vector3(0, -0.37, 0.06), 0.035, 0.057]], func(_a, _p): return VIENTRE.darkened(0.15), true))
	var cola := _junta(cuerpo, "Cola", Vector3(0, 0.70, 0.44))
	_poner(cola, "Rabo", _tubo([[Vector3(0, 0.02, -0.04), 0.02, 0.02], [Vector3(0, 0, 0.02), 0.035, 0.04], [Vector3(0, -0.11, 0.11), 0.062, 0.065],
		[Vector3(0, -0.24, 0.17), 0.072, 0.072], [Vector3(0, -0.35, 0.20), 0.05, 0.05], [Vector3(0, -0.43, 0.22), 0.004, 0.004]],
		func(_a, p): return OSCURO.lerp(COSTADO, 0.25) if p.y < -0.34 else COSTADO.lerp(LOMO, 0.5), true))
	return raiz


# --- Animaciones ---

const JUNTAS := {
	"Cuerpo": "Mira/Cuerpo", "Cabeza": "Mira/Cuerpo/Cabeza", "Craneo": "Mira/Cuerpo/Cabeza/Craneo", "Boca": "Mira/Cuerpo/Cabeza/Craneo/Boca", "Cola": "Mira/Cuerpo/Cola",
	"HombroI": "Mira/Cuerpo/HombroI", "HombroD": "Mira/Cuerpo/HombroD", "CaderaI": "Mira/Cuerpo/CaderaI", "CaderaD": "Mira/Cuerpo/CaderaD",
	"CodoI": "Mira/Cuerpo/HombroI/CodoI", "CodoD": "Mira/Cuerpo/HombroD/CodoD", "RodillaI": "Mira/Cuerpo/CaderaI/RodillaI", "RodillaD": "Mira/Cuerpo/CaderaD/RodillaD"}


# "pose" recibe el momento (de 0 a 1) y devuelve junta -> giro. "alto" es cuánto sube el cuerpo.
func _animacion(dura: float, pose: Callable) -> Animation:
	var a := Animation.new()
	a.length = dura
	a.loop_mode = Animation.LOOP_LINEAR
	var pasos := 16
	for n in JUNTAS:
		var pista := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(pista, JUNTAS[n])
		for i in pasos + 1:
			var g: Vector3 = pose.call(float(i) / pasos).get(n, Vector3.ZERO)
			a.rotation_track_insert_key(pista, dura * i / pasos, Quaternion.from_euler(g))
	var sube := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(sube, JUNTAS["Cuerpo"])
	for i in pasos + 1:
		a.position_track_insert_key(sube, dura * i / pasos, Vector3(0, pose.call(float(i) / pasos).get("alto", 0.0), 0))
	return a


# Un paso: "fases" dice cuándo le toca a cada pata (delante izq., der., detrás izq., der.).
func _paso(t: float, fases: Array, zancada: float, dobla: float, baja := 0.0) -> Dictionary:
	var p := {}
	var i := 0
	for n in ["HombroI", "HombroD", "CaderaI", "CaderaD"]:
		var f: float = (t + fases[i]) * TAU
		var levanta := maxf(0.0, cos(f))  # la pata se dobla mientras va hacia delante
		p[n] = Vector3(sin(f) * zancada + baja, 0, 0)
		if i < 2:
			p[n.replace("Hombro", "Codo")] = Vector3(-levanta * dobla - baja * 1.9, 0, 0)
		else:
			p[n.replace("Cadera", "Rodilla")] = Vector3(-levanta * dobla * 0.7 - baja * 1.5, 0, 0)
		i += 1
	return p


func _animaciones() -> AnimationLibrary:
	var l := AnimationLibrary.new()
	l.add_animation("Quieto", _animacion(4.0, func(t): return {"alto": 0.004 * sin(t * TAU * 2.0),
		"Cabeza": Vector3(0.03 * sin(t * TAU), 0.28 * sin(t * TAU), 0), "Cola": Vector3(-0.06 * sin(t * TAU * 2.0), 0.1 * sin(t * TAU), 0)}))
	l.add_animation("Andar", _animacion(0.95, func(t):
		var p := _paso(t, [0.0, 0.5, 0.75, 0.25], 0.36, 0.55)
		p.merge({"alto": -0.012 + 0.008 * sin(t * TAU * 2.0), "Cabeza": Vector3(-0.12 + 0.04 * sin(t * TAU * 2.0), 0, 0), "Cola": Vector3(-0.1, 0.12 * sin(t * TAU), 0)})
		return p))
	l.add_animation("Trotar", _animacion(0.55, func(t):
		var p := _paso(t, [0.0, 0.5, 0.5, 0.0], 0.5, 0.95)
		p.merge({"alto": 0.015 + 0.025 * sin(t * TAU * 2.0), "Cabeza": Vector3(-0.2, 0, 0), "Cola": Vector3(-0.45, 0.08 * sin(t * TAU), 0)})
		return p))
	l.add_animation("Correr", _animacion(0.42, func(t):
		var p := _paso(t, [0.0, 0.1, 0.5, 0.6], 0.85, 1.15)
		p.merge({"alto": 0.03 + 0.05 * sin(t * TAU), "Cuerpo": Vector3(0.09 * cos(t * TAU), 0, 0), "Cabeza": Vector3(-0.35 - 0.09 * cos(t * TAU), 0, 0), "Craneo": Vector3(0.2, 0, 0), "Cola": Vector3(-0.95 - 0.12 * sin(t * TAU), 0, 0)})
		return p))
	# Agazapado y con la cabeza baja, mientras te rodea.
	l.add_animation("Acechar", _animacion(0.9, func(t):
		var p := _paso(t, [0.0, 0.5, 0.75, 0.25], 0.32, 0.5, 0.28)
		p.merge({"alto": -0.055 + 0.006 * sin(t * TAU * 2.0), "Cabeza": Vector3(-0.55, 0, 0), "Craneo": Vector3(0.42, 0, 0), "Boca": Vector3(-0.1, 0, 0), "Cola": Vector3(-0.15, 0.05 * sin(t * TAU), 0)})
		return p))
	l.add_animation("Aullar", _animacion(4.0, func(t):
		var arriba := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.86, 1.0, t))
		return {"Cabeza": Vector3(0.6 * arriba, 0, 0), "Craneo": Vector3(0.62 * arriba + 0.03 * sin(t * TAU * 5.0) * arriba, 0, 0), "Boca": Vector3(-0.32 * arriba, 0, 0), "Cola": Vector3(0.1 * arriba, 0, 0)}))
	l.add_animation("Morder", _animacion(0.6, func(t):
		var golpe := sin(t * PI)
		var p := _paso(0.0, [0.0, 0.5, 0.5, 0.0], 0.15, 0.2, 0.1)
		p.merge({"alto": -0.02 + 0.05 * golpe, "Cuerpo": Vector3(0.12 * golpe, 0, 0), "Cabeza": Vector3(-0.35 + 0.35 * golpe, 0, 0), "Craneo": Vector3(0.3, 0.25 * sin(t * TAU), 0), "Boca": Vector3(-0.4 * absf(cos(t * PI)), 0, 0), "Cola": Vector3(-0.6, 0, 0)})
		return p))
	l.add_animation("Contento", _animacion(1.2, func(t): return {"alto": 0.004 * sin(t * TAU * 2.0),
		"Cabeza": Vector3(0.12, 0.1 * sin(t * TAU), 0), "Boca": Vector3(-0.14 - 0.05 * sin(t * TAU * 3.0), 0, 0), "Cola": Vector3(-0.75, 0.0, 0.55 * sin(t * TAU * 3.0))}))
	l.add_animation("Echado", _animacion(4.0, func(t): return _echado(t, 0.15)))
	l.add_animation("Malherido", _animacion(3.0, func(t): return _echado(t, -0.75)))
	return l


# Tumbado sobre la barriga, con las patas recogidas. "cabeza" es cuánto la levanta.
func _echado(t: float, cabeza: float) -> Dictionary:
	var p := {"alto": -0.40 + 0.006 * sin(t * TAU * 2.0), "Cabeza": Vector3(cabeza, 0.12 * sin(t * TAU) if cabeza > 0.0 else 0.0, 0), "Cola": Vector3(-0.3, 0.5, 0)}
	if cabeza < 0.0:
		p["Craneo"] = Vector3(0.5, 0, 0)
	for n in ["I", "D"]:
		p["Hombro" + n] = Vector3(-0.9, 0, 0)
		p["Codo" + n] = Vector3(2.45, 0, 0)
		p["Cadera" + n] = Vector3(1.0, 0, 0)
		p["Rodilla" + n] = Vector3(-1.9, 0, 0)
	return p


func _ready() -> void:
	_raiz = _modelar()
	var ap := AnimationPlayer.new()
	ap.name = "Animaciones"
	_raiz.add_child(ap)
	ap.add_animation_library("", _animaciones())
	for n in _raiz.find_children("*", "", true, false):
		n.owner = _raiz
	var e := PackedScene.new()
	e.pack(_raiz)
	print("LOBO guardado: ", error_string(ResourceSaver.save(e, RUTA, ResourceSaver.FLAG_COMPRESS)))
	if "--foto" in OS.get_cmdline_user_args():
		await _fotos(e)
	get_tree().quit()


func _fotos(e: PackedScene) -> void:
	var i := 0
	for par in [["Quieto", 0.0], ["Andar", 0.2], ["Trotar", 0.1], ["Correr", 0.05], ["Acechar", 0.2], ["Aullar", 2.0], ["Contento", 0.1], ["Echado", 1.0]]:
		var l: Node3D = e.instantiate()
		add_child(l)
		l.position = Vector3((i % 4) * 1.9, 0, (i / 4) * 2.2)
		l.rotation.y = PI * 0.5 if i < 9 else 0.35
		var ap: AnimationPlayer = l.get_node("Animaciones")
		ap.play(par[0])
		ap.seek(par[1], true)
		ap.pause()
		i += 1
	var suelo := MeshInstance3D.new()
	suelo.mesh = PlaneMesh.new()
	suelo.mesh.size = Vector2(60, 60)
	suelo.mesh.material = _liso(Color("7d8a5a"), 1.0)
	add_child(suelo)
	var sol := DirectionalLight3D.new()
	sol.rotation = Vector3(-0.9, 0.5, 0)
	sol.shadow_enabled = true
	add_child(sol)
	var f := WorldEnvironment.new()
	f.environment = Environment.new()
	f.environment.background_mode = Environment.BG_COLOR
	f.environment.background_color = Color("9bb0bd")
	f.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	f.environment.ambient_light_color = Color("8090a0")
	add_child(f)
	var c := Camera3D.new()
	add_child(c)
	c.fov = 40.0
	c.position = Vector3(2.9, 1.7, 7.4)
	c.look_at(Vector3(2.9, 0.45, 1.1))
	DisplayServer.window_set_size(Vector2i(1700, 900))
	for k in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://arte/capturas/lobo.png")
