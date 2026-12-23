extends Node3D
# El mundo de Nhal en marcha: carga y descarga trozos alrededor del jugador y mueve el cielo, el agua y el clima.

signal removido(parte: Dictionary)  # el suelo ha cambiado: lo cuenta la red

const Terreno := preload("res://mundo/terreno.gd")
const Trozo := preload("res://mundo/trozo.gd")
const Cofre := preload("res://entidades/cofre.gd")
const Cielo := preload("res://mundo/cielo.gd")
const TrucoDios := preload("res://sistemas/truco_dios.gd")
const Edificio := preload("res://mundo/edificio.gd")
const Historia := preload("res://mundo/historia.gd")
const Fauna := preload("res://mundo/fauna.gd")
const Cama := preload("res://entidades/cama.gd")
const Estacion := preload("res://entidades/estacion.gd")
const Suelto := preload("res://entidades/objeto_suelto.gd")
const Texto := preload("res://nucleo/texto.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const SUELTOS := ["rama", "piedra", "fibra", "", "", "baya", "seta", "seta_roja", "corteza", "", "", "vidrio", "savia_fosil"]  # lo que se coge del suelo con la mano, por su tipo en trozo.gd
const Restos := preload("res://arte/restos.gd")
const MaterialSuelo := preload("res://arte/material_suelo.gd")
const VestidoCosta := preload("res://arte/vestido_costa.gd")
const Mar := preload("res://arte/mar.gd")
const Setas := preload("res://arte/setas.gd")
const Menudo := preload("res://arte/menudo.gd")
const Peces := preload("res://arte/peces.gd")
const Bichos := preload("res://arte/bichos.gd")
const CELDA_MAPA := 4.0   # metros por celda del mapa
const MAPA := 256         # celdas de lado (el mundo mide 1024 m)
const VISTA_MAPA := 45.0  # hasta dónde se apunta lo que ves al andar
var explorado := PackedByteArray()  # una celda por byte: 1, ya has estado cerca
const MAX_MARCAS := 100
var visitantes := {}  # lo de cada invitado que se ha ido, por su clave: ver nucleo/red.gd
var marcas: Array = []  # las tuyas en el mapa: {"x", "z", "tipo", "nombre"}
const N := 64
const MAX_TAREAS := 3
const RADIO_INVITADO := 2

var terreno
var jugador: Node3D
var trozos := {}              # Vector2i -> Trozo
var radio := 4                # trozos visibles alrededor del jugador
var intensidad_lluvia := 0.0  # de 0 a 1
var lluvia_objetivo := 0.0
var clima_automatico := true
var retirados := {}           # Vector3i(trozo x, trozo z, número) -> true: cosas ya recogidas o taladas
var golpes := {}              # Vector3i -> daño acumulado en árboles y rocas todavía en pie
var cofre_inicial
var edificio
var fauna
var invitados: Array = []   # en el anfitrión: los cuerpos de los demás jugadores
var remoto              # de visita en otra partida: la red; el anfitrión es quien cambia el mundo
var historia
var _mat_lumen: StandardMaterial3D

var _rec := {}
var _pendientes := {}         # Vector2i -> identificador de tarea
var _resultados := {}
var _a_medias := {}           # Vector2i -> [trozo, datos]: el que se acaba de montar en la imagen siguiente
var _cerrojo := Mutex.new()
var _rng := RandomNumberGenerator.new()
var _plazo_clima := 150.0
var _sol: DirectionalLight3D
var _luna: DirectionalLight3D
var _entorno: Environment
var _cielo := Cielo.new()
var _agua: Mar
var _lluvia: GPUParticles3D
var _arena: GPUParticles3D  # en el desierto no llueve: el mal tiempo es una tormenta de arena
var _nieve: GPUParticles3D  # en las Cumbres siempre nieva un poco; con lluvia, ventisca
var _restos: Node3D
var _plazo_restos := 0.0


func iniciar(semilla: int) -> void:
	terreno = Terreno.new(semilla)
	_rng.seed = semilla
	Trozo.indices()  # hay que prepararlo antes de lanzar hilos
	_crear_recursos()
	_rec["vestido"] = VestidoCosta.new(terreno)
	_crear_cielo()
	_crear_agua()
	_crear_lluvia()
	_crear_capsula()
	edificio = Edificio.new()
	add_child(edificio)
	edificio.iniciar(terreno)
	edificio.hundido.connect(_bajar_cosas)
	fauna = Fauna.new()
	add_child(fauna)
	fauna.iniciar(self)
	historia = Historia.new()
	add_child(historia)
	historia.iniciar(self)
	MaterialSuelo.limitar_a_la_costa(_rec["suelo"], terreno, Trozo.LUMEN_Z)
	MaterialSuelo.limitar_a_la_costa(_agua.material_override, terreno, Trozo.LUMEN_Z)
	Ajustes.cambiado.connect(_aplicar_ajustes)
	_aplicar_ajustes()


func _exit_tree() -> void:
	for id in _pendientes.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_pendientes.clear()
	for par in _a_medias.values():
		par[0].free()
	_a_medias.clear()


func _aplicar_ajustes() -> void:
	radio = Ajustes.radio_trozos()
	if _sol:
		_sol.directional_shadow_max_distance = [70.0, 110.0, 160.0][Ajustes.calidad]
		_sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if Ajustes.calidad == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		_entorno.ssao_enabled = Ajustes.calidad > 0
		_entorno.glow_enabled = Ajustes.calidad > 0
		_luna.shadow_enabled = Ajustes.calidad > 0
		_agua.detalle(Ajustes.calidad)
		_rec["suelo"].set_shader_parameter("sencillo", Ajustes.calidad == 0)
		for t in trozos.values():
			_rec["vestido"].ajustar(t)


# --- Trozos ---

func clave(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / N), floori(p.z / N))


func tiene_suelo(p: Vector3) -> bool:
	return trozos.has(clave(p))


# Carga ya (y de golpe) los trozos que rodean un punto. Se usa al empezar, antes de que el jugador pise nada.
func generar_sincrono(centro: Vector3, r: int) -> void:
	_acabar_a_medias()
	var cc := clave(centro)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := cc + Vector2i(dx, dz)
			if Vector2(dx, dz).length() <= r and _existe(k) and not trozos.has(k):
				_montar(Trozo.generar(terreno, k.x, k.y))


func _existe(k: Vector2i) -> bool:
	var lados := int(Terreno.LADO / N)
	return k.x >= 0 and k.y >= 0 and k.x < lados and k.y < lados


func _montar(datos: Dictionary) -> void:
	var t := Trozo.new()
	t.montar(datos, _rec, retirados, terreno)
	add_child(t)
	trozos[Vector2i(t.cx, t.cz)] = t


func _acabar_a_medias() -> void:
	for k in _a_medias:
		var t: Trozo = _a_medias[k][0]
		t.acabar(_a_medias[k][1], _rec, retirados, terreno)
		add_child(t)
		trozos[k] = t
	_a_medias.clear()


func _trabajo(k: Vector2i) -> void:
	var datos := Trozo.generar(terreno, k.x, k.y)
	datos["verde"] = _rec["vestido"].preparar(datos)
	_cerrojo.lock()
	_resultados[k] = datos
	_cerrojo.unlock()


func actualizar_trozos() -> void:
	if jugador == null:
		return
	var cc := clave(jugador.global_position)
	var lejos := radio + 1.5
	var otros := invitados.map(func(a): return clave(a.global_position))
	var cerca_de_otro := func(k: Vector2i): return otros.any(func(o): return Vector2(k - o).length() <= RADIO_INVITADO + 1.5)
	for k in trozos.keys():
		if Vector2(k - cc).length() > lejos and not cerca_de_otro.call(k):
			trozos[k].queue_free()
			trozos.erase(k)
	# Recoger los que ya están calculados; solo se monta medio por imagen para no dar tirones.
	var montado := not _a_medias.is_empty()
	_acabar_a_medias()
	for k in _pendientes.keys():
		if WorkerThreadPool.is_task_completed(_pendientes[k]):
			WorkerThreadPool.wait_for_task_completion(_pendientes[k])
			_pendientes.erase(k)
			_cerrojo.lock()
			var datos: Dictionary = _resultados.get(k, {})
			_resultados.erase(k)
			_cerrojo.unlock()
			if not datos.is_empty() and not montado and (Vector2(k - cc).length() <= lejos or cerca_de_otro.call(k)):
				var t := Trozo.new()
				t.empezar(datos, _rec)
				_a_medias[k] = [t, datos]
				montado = true
	# Pedir los que faltan, los más cercanos primero.
	if _pendientes.size() >= MAX_TAREAS:
		return
	var faltan: Array[Vector2i] = []
	for dz in range(-radio, radio + 1):
		for dx in range(-radio, radio + 1):
			var k := cc + Vector2i(dx, dz)
			if Vector2(dx, dz).length() <= radio and _falta(k):
				faltan.append(k)
	for o in otros:
		for dz in range(-RADIO_INVITADO, RADIO_INVITADO + 1):
			for dx in range(-RADIO_INVITADO, RADIO_INVITADO + 1):
				var k: Vector2i = o + Vector2i(dx, dz)
				if Vector2(dx, dz).length() <= RADIO_INVITADO and _falta(k) and not k in faltan:
					faltan.append(k)
	faltan.sort_custom(func(a: Vector2i, b: Vector2i): return Vector2(a - cc).length() < Vector2(b - cc).length())
	for k in faltan:
		if _pendientes.size() >= MAX_TAREAS:
			break
		_pendientes[k] = WorkerThreadPool.add_task(_trabajo.bind(k))


func _falta(k: Vector2i) -> bool:
	return _existe(k) and not trozos.has(k) and not _pendientes.has(k) and not _a_medias.has(k)


func hay_trabajo_pendiente() -> bool:
	return not (_pendientes.is_empty() and _a_medias.is_empty())


# Si el jugador (un círculo de ese radio) está metido en un tronco o una roca, devuelve cuánto hay que moverlo para sacarlo.
func empujar_fuera(p: Vector3, radio_jugador: float) -> Vector3:
	var cc := clave(p)
	var total := Vector3.ZERO
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var t: Node3D = trozos.get(cc + Vector2i(dx, dz))
			if t == null:
				continue
			var o: PackedFloat32Array = t.obstaculos
			for i in range(0, o.size(), 3):
				var d := Vector2(p.x - o[i], p.z - o[i + 1])
				var minimo := o[i + 2] + radio_jugador
				if d.length() < minimo:
					var fuera := d.normalized() if d.length() > 0.001 else Vector2.RIGHT
					total += Vector3(fuera.x, 0.0, fuera.y) * (minimo - d.length())
	return total


# La marea sube y baja dos veces al día: en metros respecto al nivel del mar.
func marea() -> float:
	return -0.3 * cos(Reloj.hora / 12.0 * TAU)


func marea_baja() -> bool:
	return marea() < -0.15


# --- Cada imagen ---

func _process(delta: float) -> void:
	if terreno == null:
		return
	actualizar_trozos()
	_actualizar_clima(delta)
	_actualizar_cielo()
	if jugador:
		var p := jugador.global_position
		_agua.seguir(p, Terreno.NIVEL_MAR + marea())
		_rec["suelo"].set_shader_parameter("marea", marea())
		_lluvia.global_position = p + Vector3(0.0, 16.0, 0.0)
	if remoto == null:
		edificio.avanzar(delta, intensidad_lluvia)
	var arriba: bool = jugador and terreno.en_cumbres(jugador.global_position.x, jugador.global_position.z) and not historia.en_corazon(jugador.global_position)
	var tormenta := tormenta_arena(jugador.global_position) if jugador else 0.0
	_arena.emitting = tormenta > 0.05
	_arena.amount_ratio = clampf(tormenta, 0.05, 1.0)
	if tormenta > 0.0:
		_arena.global_position = jugador.global_position + Vector3(-9.0, 1.5, 0.0)  # sopla de oeste a este
	_lluvia.emitting = intensidad_lluvia > 0.05 and not arriba and tormenta == 0.0 and not (jugador and historia.en_corazon(jugador.global_position))
	_lluvia.amount_ratio = clampf(intensidad_lluvia, 0.05, 1.0)
	_nieve.emitting = arriba
	_nieve.amount_ratio = lerpf(0.3, 1.0, intensidad_lluvia)
	if arriba:
		_nieve.global_position = jugador.global_position + Vector3(0.0, 9.0, 0.0)
	_despejar_restos(delta)


func _actualizar_clima(delta: float) -> void:
	if clima_automatico:
		_plazo_clima -= delta
		if _plazo_clima <= 0.0:
			lluvia_objetivo = _rng.randf_range(0.5, 1.0) if lluvia_objetivo == 0.0 and _rng.randf() < 0.5 else 0.0
			_plazo_clima = _rng.randf_range(90.0, 240.0)
	intensidad_lluvia = move_toward(intensidad_lluvia, lluvia_objetivo, delta / 20.0)


func alternar_lluvia() -> void:
	clima_automatico = false
	lluvia_objetivo = 0.0 if lluvia_objetivo > 0.0 else 1.0


# La fuerza de la tormenta de arena en un sitio, de 0 a 1: el mal tiempo, visto desde el desierto.
func tormenta_arena(p: Vector3) -> float:
	var d: Vector3 = terreno.desierto
	return intensidad_lluvia * smoothstep(d.z, d.z - 20.0, Vector2(p.x - d.x, p.z - d.y).length()) if d.z > 0.0 else 0.0


func texto_clima() -> String:
	if intensidad_lluvia < 0.1:
		return tr("tiempo.despejado")
	if jugador and tormenta_arena(jugador.global_position) > 0.05:
		return tr("tiempo.tormenta_arena")
	return tr("tiempo.llovizna" if intensidad_lluvia < 0.6 else "tiempo.lluvia")


# El sol y la luna recorren el cielo con el reloj; el color del cielo, la luz y la niebla cambian con ellos.
func _actualizar_cielo() -> void:
	var alt := Reloj.altura_sol()
	var t := Reloj.angulo()
	var e := asin(clampf(alt, -1.0, 1.0))
	var dir := Vector3(-sin(t) * cos(e), sin(e), -0.3 * cos(e)).normalized()
	var lluvia := intensidad_lluvia
	var dia := smoothstep(-0.08, 0.30, alt)
	var atardecer := clampf(1.0 - absf(alt) / 0.25, 0.0, 1.0)

	_sol.global_transform = Transform3D(Basis.looking_at(-dir, Vector3(0, 0, 1)), Vector3.ZERO)
	_luna.global_transform = Transform3D(Basis.looking_at(dir, Vector3(0, 0, 1)), Vector3.ZERO)
	_sol.light_energy = 2.0 * dia * (1.0 - 0.6 * lluvia)
	_sol.light_color = Color("ffe9c8").lerp(Color("ffc49a"), smoothstep(0.35, 0.0, alt))
	_sol.visible = dia > 0.001
	_luna.light_energy = 0.55 * smoothstep(0.1, -0.2, alt) * (1.0 - 0.7 * lluvia)
	_luna.visible = _luna.light_energy > 0.001

	var horizonte := Color("1d2c4c").lerp(Color("b9cfdc"), dia).lerp(Color("e8b088"), atardecer * 0.9)
	var gris := Color("5a636b") * (0.15 + 0.85 * dia)
	horizonte = horizonte.lerp(gris, lluvia * 0.7)
	_cielo.poner_hora(t, alt, dia, atardecer, lluvia)
	_mat_lumen.emission_energy_multiplier = lerpf(2.5, 0.15, dia)
	_restos.encender(1.0 - dia)
	_rec["vestido"].encender(1.0 - dia)
	_agua.material_override.set_shader_parameter("noche", 1.0 - dia)
	_entorno.ambient_light_energy = lerpf(1.5, 0.9, dia)
	_entorno.tonemap_exposure = lerpf(1.2, 1.0, dia)
	_entorno.fog_light_color = horizonte
	_entorno.fog_density = lerpf(0.0024, 0.0016, dia) + 0.006 * lluvia + 0.002 * atardecer
	if jugador and terreno.pantano.z > 0.0:  # la niebla del Velo: espesa y verdosa, entrando poco a poco
		var lejos := Vector2(jugador.global_position.x - terreno.pantano.x, jugador.global_position.z - terreno.pantano.y).length()
		var velo := smoothstep(terreno.pantano.z + 25.0, terreno.pantano.z - 30.0, lejos)
		_entorno.fog_density += 0.024 * velo
		_entorno.fog_light_color = horizonte.lerp(Color("14241c").lerp(Color("7f9684"), dia), velo * 0.75)
	var tormenta := tormenta_arena(jugador.global_position) if jugador else 0.0
	_entorno.fog_sky_affect = lerpf(0.12, 0.92, tormenta)
	if tormenta > 0.0:
		_entorno.fog_density += 0.035 * tormenta
		_entorno.fog_light_color = horizonte.lerp(Color("2a1c10").lerp(Color("c89a62"), dia), tormenta * 0.85)
	if jugador and historia.en_corazon(jugador.global_position):  # dentro de la cueva no entra el cielo
		_entorno.ambient_light_energy = 0.55
		_entorno.fog_light_color = Color("1a1430")
		_entorno.fog_density = 0.011
	if jugador and fauna.ventisca():
		_entorno.fog_density += 0.05
	if jugador:
		_cielo.actualizar(self, dia)


# --- Piezas ---

func _crear_recursos() -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = 20
	ruido.frequency = 0.02
	var manchas := NoiseTexture2D.new()
	manchas.noise = ruido
	manchas.seamless = true  # sin esto quedan rayas rectas en el suelo, donde se repite el ruido
	var suelo := MaterialSuelo.crear(manchas)
	var color := StandardMaterial3D.new()
	color.vertex_color_use_as_albedo = true
	color.vertex_color_is_srgb = true
	color.roughness = 0.9
	var hierba := StandardMaterial3D.new()
	hierba.vertex_color_use_as_albedo = true
	hierba.vertex_color_is_srgb = true
	hierba.cull_mode = BaseMaterial3D.CULL_DISABLED
	hierba.roughness = 1.0

	var tronco := CylinderMesh.new()
	tronco.top_radius = 0.18
	tronco.bottom_radius = 0.28
	tronco.height = 3.0
	tronco.radial_segments = 6
	tronco.rings = 1
	var cono := CylinderMesh.new()
	cono.top_radius = 0.0
	cono.bottom_radius = 1.9
	cono.height = 5.2
	cono.radial_segments = 7
	cono.rings = 1
	var copa := SphereMesh.new()
	copa.radius = 1.9
	copa.height = 3.4
	copa.radial_segments = 7
	copa.rings = 4
	var roca := SphereMesh.new()
	roca.radius = 1.0
	roca.height = 2.0
	roca.radial_segments = 6
	roca.rings = 3

	_mat_lumen = StandardMaterial3D.new()
	_mat_lumen.vertex_color_use_as_albedo = true
	_mat_lumen.vertex_color_is_srgb = true
	_mat_lumen.emission_enabled = true
	_mat_lumen.emission = Color("4ab8c0")
	var lumen := SphereMesh.new()
	lumen.radius = 0.14
	lumen.height = 0.4
	lumen.radial_segments = 6
	lumen.rings = 3

	_rec = {
		"lumen": lumen, "mat_lumen": _mat_lumen,
		"suelo": suelo, "mat_color": color, "mat_hierba": hierba,
		"tronco": tronco, "cono": cono, "copa": copa, "roca": roca, "hierba": _malla_hierba(),
		"rama": _malla_rama(), "piedra": Menudo.piedras(), "mat_piedra": Menudo.material(Menudo.PIEDRAS), "baya": Menudo.bayas(), "mat_baya": Menudo.material(Menudo.BAYAS), "seta": Setas.malla(), "mat_seta": Setas.material(), "corteza": _malla_corteza(), "hierro": _malla_veta(0.45, 0.45), "cristal": _malla_veta(0.0, 1.0), "vidrio": _malla_veta(0.0, 0.7), "savia": _malla_veta(0.5, 0.35),
	}


func _malla_rama() -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.04
	m.bottom_radius = 0.06
	m.height = 1.0
	m.radial_segments = 5
	m.rings = 1
	return m


func _malla_corteza() -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.14
	m.bottom_radius = 0.2
	m.height = 0.7
	m.radial_segments = 6
	m.rings = 1
	return m


func _malla_veta(arriba: float, alto: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = arriba * 0.5
	m.bottom_radius = 0.4
	m.height = alto
	m.radial_segments = 5
	m.rings = 1
	return m


# Un manojo de hierba: tres hojas triangulares giradas entre sí, más oscuras en la base.
func _malla_hierba() -> ArrayMesh:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var n := PackedVector3Array()
	for k in 3:
		var b := Basis(Vector3.UP, k * PI / 3.0)
		v.append(b * Vector3(-0.08, 0.0, 0.0))
		v.append(b * Vector3(0.08, 0.0, 0.0))
		v.append(b * Vector3(0.0, 0.6, 0.0))
		c.append(Color(0.55, 0.55, 0.55))
		c.append(Color(0.55, 0.55, 0.55))
		c.append(Color(1.0, 1.0, 1.0))
		for i in 3:
			n.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _crear_cielo() -> void:
	var cielo := Sky.new()
	cielo.sky_material = _cielo.material
	_entorno = Environment.new()
	_entorno.background_mode = Environment.BG_SKY
	_entorno.sky = cielo
	_entorno.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_entorno.tonemap_mode = Environment.TONE_MAPPER_AGX
	_entorno.glow_enabled = true
	_entorno.glow_intensity = 0.4
	_entorno.fog_enabled = true
	_entorno.fog_sky_affect = 0.12
	_entorno.fog_aerial_perspective = 0.4
	_entorno.ssao_radius = 1.5
	_entorno.ssao_intensity = 2.0
	var nodo := WorldEnvironment.new()
	nodo.environment = _entorno
	add_child(nodo)
	_sol = DirectionalLight3D.new()
	_sol.shadow_enabled = true
	_sol.directional_shadow_blend_splits = true
	add_child(_sol)
	_luna = DirectionalLight3D.new()
	_luna.light_color = Color("9db4ff")
	_luna.shadow_enabled = true
	_luna.directional_shadow_max_distance = 80.0
	add_child(_luna)


func _crear_agua() -> void:
	_agua = Mar.new()
	add_child(_agua)
	_agua.crear(terreno)
	var peces := Peces.new()
	add_child(peces)
	peces.iniciar(self)
	var bichos := Bichos.new()
	add_child(bichos)
	bichos.iniciar(self)


func _crear_lluvia() -> void:
	var gota := BoxMesh.new()
	gota.size = Vector3(0.012, 0.5, 0.012)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.85, 1.0, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gota.material = mat
	var proceso := ParticleProcessMaterial.new()
	proceso.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proceso.emission_box_extents = Vector3(22, 0.5, 22)
	proceso.direction = Vector3(0.1, -1, 0)
	proceso.spread = 2.0
	proceso.initial_velocity_min = 24.0
	proceso.initial_velocity_max = 28.0
	proceso.gravity = Vector3(0, -10, 0)
	_lluvia = GPUParticles3D.new()
	_lluvia.amount = 2500
	_lluvia.lifetime = 0.8
	_lluvia.process_material = proceso
	_lluvia.draw_pass_1 = gota
	_lluvia.local_coords = false
	_lluvia.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 40, 60))
	_lluvia.emitting = false
	_lluvia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lluvia)
	_crear_nieve()


func _crear_nieve() -> void:
	var copo := QuadMesh.new()
	copo.size = Vector2(0.045, 0.045)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.97, 1.0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	copo.material = mat
	var proceso := ParticleProcessMaterial.new()
	proceso.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proceso.emission_box_extents = Vector3(18, 3, 18)
	proceso.direction = Vector3(0.6, -1, 0.2)
	proceso.spread = 20.0
	proceso.initial_velocity_min = 1.5
	proceso.initial_velocity_max = 3.0
	proceso.gravity = Vector3(0.6, -0.8, 0)
	_nieve = GPUParticles3D.new()
	_nieve.amount = 2000
	_nieve.lifetime = 5.0
	_nieve.preprocess = 5.0
	_nieve.process_material = proceso
	_nieve.draw_pass_1 = copo
	_nieve.local_coords = false
	_nieve.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	_nieve.emitting = false
	_nieve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_nieve)
	_crear_arena()


func _crear_arena() -> void:
	var grano := QuadMesh.new()
	grano.size = Vector2(0.35, 0.02)  # rayas tumbadas: van deprisa
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.68, 0.46, 0.4)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grano.material = mat
	var proceso := ParticleProcessMaterial.new()
	proceso.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proceso.emission_box_extents = Vector3(8, 3, 14)
	proceso.direction = Vector3(1, 0.02, 0)
	proceso.spread = 5.0
	proceso.initial_velocity_min = 14.0
	proceso.initial_velocity_max = 20.0
	proceso.gravity = Vector3.ZERO
	_arena = GPUParticles3D.new()
	_arena.amount = 1800
	_arena.lifetime = 1.2
	_arena.process_material = proceso
	_arena.draw_pass_1 = grano
	_arena.local_coords = false
	_arena.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(80, 40, 60))
	_arena.emitting = false
	_arena.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arena)


# La cápsula de escape, estrellada cerca de la playa donde despiertas.
# Su aspecto está en arte/restos.gd; aquí quedan su choque y el cofre.
func _crear_capsula() -> void:
	_restos = Restos.new()
	add_child(_restos)
	_restos.crear(terreno, terreno.punto_inicial(), preload("res://arte/planta.gdshader"))
	var p: Vector3 = terreno.punto_inicial() + Restos.SITIO
	p.y = terreno.altura(p.x, p.z)
	var forma := CapsuleShape3D.new()
	forma.radius = 1.3
	forma.height = 4.2
	var truco := TrucoDios.new()
	truco.mundo = self
	truco.nave = terreno.punto_inicial() + Restos.SITIO
	add_child(truco)
	cofre_inicial = Cofre.new()
	cofre_inicial.militar = true
	var pc := p + Vector3(-3.0, 0.0, 4.0)
	pc.y = terreno.altura(pc.x, pc.z)
	add_child(cofre_inicial)
	cofre_inicial.position = pc
	cofre_inicial.rotation.y = 0.5
	var choque := CollisionShape3D.new()
	choque.shape = forma
	choque.position.y = 0.9
	choque.rotation_degrees = Restos.INCLINACION
	var estatico := StaticBody3D.new()
	estatico.position = p
	estatico.add_child(choque)
	add_child(estatico)


# Los restos sueltos no tienen choque: se apartan de donde haya cofres, estaciones o construcciones.
func _despejar_restos(delta: float) -> void:
	_plazo_restos -= delta
	if _plazo_restos > 0.0:
		return
	_plazo_restos = 0.5
	var ocupado := PackedVector3Array()
	for n in get_children():
		if n is Cofre or n is Cama or n is Estacion:
			ocupado.append(n.position)
	for n in edificio.nodos.values():
		ocupado.append(n.position)
	_restos.apartar(ocupado)
	var por_trozo := {}
	for k in edificio.logica.piezas:
		if k.w == 0 and k.y == 0:
			for d in [Vector2(0.01, 0.01), Vector2(2.99, 0.01), Vector2(0.01, 2.99), Vector2(2.99, 2.99)]:
				var t = trozos.get(clave(Vector3(k.x * 3.0 + d.x, 0, k.z * 3.0 + d.y)))
				if t:
					if not t.has_meta("segado"):
						t.set_meta("segado", {})
					if not t.get_meta("segado").has(Vector2i(k.x, k.z)):
						por_trozo.get_or_add(t, {})[Vector2i(k.x, k.z)] = true
	for t in por_trozo:
		t.segar(por_trozo[t], 3.0)
		t.get_meta("segado").merge(por_trozo[t])


# Cambia la forma del suelo (sistemas/picar.gd decide dónde): {Vector2i(x, z): metros respecto al terreno natural}.
func remover(parte: Dictionary) -> void:
	terreno.cambiar(parte)
	var tocados := {}
	for v in parte:
		for d in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			tocados[Vector2i(floori((v.x + d.x) / float(N)), floori((v.y + d.y) / float(N)))] = true
	var dentro := func(x: float, z: float) -> bool: return parte.has(Vector2i(roundi(x), roundi(z)))
	for c in tocados:
		var t = trozos.get(c)
		if t == null:
			continue
		t.remover(terreno, parte)
		if remoto == null:  # las ramas y plantas de ahí se van con la tierra
			for k in t.recolectables.size() / Trozo.PASO:
				var b: int = k * Trozo.PASO
				if dentro.call(t.recolectables[b + 1], t.recolectables[b + 3]) and not retirados.has(Vector3i(c.x, c.y, k)):
					_retirar(Vector3i(c.x, c.y, k))
	for n in get_children():
		if (n is Cofre or n is Cama or n is Estacion or n is Suelto) and dentro.call(n.position.x, n.position.z):
			n.position.y = edificio.altura_apoyo(n.position)
	for n in fauna.animales + [jugador]:  # que a nadie le pille la tierra por dentro
		if n and dentro.call(n.global_position.x, n.global_position.z):
			n.global_position.y = maxf(n.global_position.y, terreno.altura(n.global_position.x, n.global_position.z) + 0.05)
	_restos.seguir_suelo(parte.keys())
	_agua.refrescar()
	removido.emit(parte)


# --- Cosas que se recogen, se talan o se pican ---

# La cosa más cercana a la que se puede apuntar: recolectables del mundo, cofres y montones tirados.
# "dir" es hacia dónde mira el jugador; lo que queda detrás no cuenta.
func buscar(pos: Vector3, dir: Vector3, alcance: float) -> Dictionary:
	var mejor := {}
	var mejor_d := alcance
	var cc := clave(pos)
	var plano := Vector2(dir.x, dir.z).normalized()
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var t: Node3D = trozos.get(cc + Vector2i(dx, dz))
			if t == null:
				continue
			var r: PackedFloat32Array = t.recolectables
			for k in range(r.size() / Trozo.PASO):
				var b := k * Trozo.PASO
				var tipo := int(r[b])
				var v := Vector2(r[b + 1] - pos.x, r[b + 3] - pos.z)
				var radio := 0.3 * r[b + 4] if tipo == Trozo.T_ARBOL else (0.95 * r[b + 4] if tipo == Trozo.T_ROCA else 0.2)
				var d := v.length() - radio
				if d >= mejor_d or (d > 0.8 and plano.dot(v.normalized()) < 0.3):
					continue
				var key := Vector3i(t.cx, t.cz, k)
				if retirados.has(key):
					continue
				mejor_d = d
				mejor = {"clase": "recolectable", "tipo": tipo, "clave": key, "pos": Vector3(r[b + 1], r[b + 2], r[b + 3]), "esc": r[b + 4], "texto": _texto_de(tipo, key, r[b + 4])}
	for n in get_tree().get_nodes_in_group("interactuables"):
		var v := Vector2(n.global_position.x - pos.x, n.global_position.z - pos.z)
		if absf(n.global_position.y - pos.y) > 2.0:  # lo del piso de arriba o de abajo
			continue
		var d := v.length() - 0.5
		if d >= mejor_d or (d > 0.8 and plano.dot(v.normalized()) < 0.3):
			continue
		mejor_d = d
		var clase := "cofre"
		for par in [["recoger", "suelto"], ["usar", "puerta"], ["acostarse", "cama"], ["tratar", "animal"], ["examinar", "historia"]]:
			if n.has_method(par[0]):
				clase = par[1]
		mejor = {"clase": clase, "nodo": n, "pos": n.global_position, "texto": n.texto}
	if mejor.is_empty() and es_agua_dulce(pos + Vector3(plano.x, 0.0, plano.y) * 1.2):
		mejor = {"clase": "agua", "texto": "mirar.beber"}
	return mejor


# Lo primero que cruza la línea de un punto a otro: un animal salvaje o algo de lo que crece o se pica. {} si no hay nada.
# "vale" dice cuáles cuentan (todas, si no se da).
func en_la_mira(desde: Vector3, hasta: Vector3, vale := Callable()) -> Dictionary:
	var lista := []  # [pie, alto, radio, qué es]
	for a in fauna.animales:
		if a.visible and not a.domado and a.vida > 0.0 and a.estado != "escondido":
			lista.append([a.global_position, a.info["radio"] * 1.5, a.info["radio"] + 0.3, {"clase": "animal", "nodo": a}])
	var cc := clave(desde)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var t: Node3D = trozos.get(cc + Vector2i(dx, dz))
			if t == null:
				continue
			var r: PackedFloat32Array = t.recolectables
			for k in range(r.size() / Trozo.PASO):
				var b := k * Trozo.PASO
				var key := Vector3i(t.cx, t.cz, k)
				if retirados.has(key):
					continue
				var tipo := int(r[b])
				var esc: float = r[b + 4]
				var alto := 0.3
				var radio := 0.45
				if tipo == Trozo.T_ARBOL:
					alto = 5.0 * esc
					radio = 0.3 * esc + 0.5
				elif tipo == Trozo.T_ROCA:
					alto = 0.6 * esc
					radio = 0.95 * esc
				elif tipo in [Trozo.T_HIERRO, Trozo.T_CRISTAL, Trozo.T_HIELO, Trozo.T_ALEACION]:
					alto = 0.8
					radio = 0.8
				lista.append([Vector3(r[b + 1], r[b + 2], r[b + 3]), alto, radio, {"clase": "recolectable", "tipo": tipo, "clave": key}])
	var mejor := {}
	var mejor_d := INF
	for c in lista:
		if vale.is_valid() and not vale.call(c[3]):
			continue
		var par := Geometry3D.get_closest_points_between_segments(desde, hasta, c[0], c[0] + Vector3.UP * c[1])
		var d := desde.distance_to(par[0])
		if d < mejor_d and par[0].distance_to(par[1]) < c[2]:
			mejor_d = d
			mejor = c[3]
			mejor["pos"] = c[0]
	return mejor


# Ríos y lagos se beben; el mar (al sur y en los bordes del mundo) es salado.
func es_agua_dulce(p: Vector3) -> bool:
	var borde := minf(minf(p.x, Terreno.LADO - p.x), p.z)
	return terreno.altura(p.x, p.z) < -0.15 and terreno.z_costa(p.x) - p.z > 10.0 and borde > 90.0


func _texto_de(tipo: int, key: Vector3i, esc: float) -> String:
	match tipo:
		Trozo.T_ARBOL:
			return "mirar.talar"
		Trozo.T_ROCA:
			return "mirar.picar_roca"
		Trozo.T_HIERRO:
			return "mirar.picar_hierro"
		Trozo.T_HIELO:
			return "mirar.picar_hielo"
		Trozo.T_ALEACION:
			return "mirar.picar_aleacion"
		Trozo.T_CRISTAL:
			return "mirar.picar_cristal"
	return tr("mirar.coger").format({"que": Objetos.en_frase(SUELTOS[tipo])})


func _retirar(key: Vector3i) -> void:
	retirados[key] = true
	golpes.erase(key)
	var t: Node3D = trozos.get(Vector2i(key.x, key.y))
	if t:
		t.ocultar(key.z)


# Una acción sobre algo recolectable. "herramienta" es {"talar": fuerza, "picar": fuerza}.
# Devuelve el mensaje para el jugador ("" si no hay nada que decir).
func interactuar(rec: Dictionary, inv, herramienta: Dictionary) -> String:
	var key: Vector3i = rec["clave"]
	if retirados.has(key):
		return ""
	var tipo: int = rec["tipo"]
	var esc: float = rec["esc"]
	if remoto:
		remoto.pedir("recolectar", [key, tipo, esc, int(herramienta.get("talar", 1)), int(herramienta.get("picar", 0))])
		return ""
	match tipo:
		Trozo.T_RAMA, Trozo.T_PIEDRA, Trozo.T_FIBRA, Trozo.T_BAYA, Trozo.T_SETA, Trozo.T_SETA_ROJA, Trozo.T_CORTEZA, Trozo.T_VIDRIO, Trozo.T_SAVIA:
			var id: String = SUELTOS[tipo]
			if inv.cuanto_cabe(id, 1) < 1:
				return Texto.de("aviso.no_cargar")
			inv.anadir(id, 1)
			_retirar(key)
			return "+1 " + Objetos.nombre(id)
		Trozo.T_ARBOL:
			var total: float = golpes.get(key, 0.0) + float(herramienta.get("talar", 1))
			if total < 8.0 * esc:
				golpes[key] = total
				return ""
			var madera := int(ceil(2.0 * esc)) + 1
			var ramas := int(esc)
			if inv.cuanto_cabe("madera", madera) < madera or inv.cuanto_cabe("rama", ramas) < ramas:
				return Texto.de("aviso.no_cabe_madera")
			inv.anadir("madera", madera)
			if ramas > 0 and inv.cuanto_cabe("rama", ramas) >= ramas:
				inv.anadir("rama", ramas)
			_retirar(key)
			return "+%d %s" % [madera, Objetos.nombre("madera")]
		Trozo.T_ROCA:
			if int(herramienta.get("picar", 0)) < 2:
				return Texto.de("aviso.pico_roca")
			var total: float = golpes.get(key, 0.0) + float(herramienta["picar"])
			if total < 10.0 * esc:
				golpes[key] = total
				return ""
			var piedras := int(ceil(2.0 * esc)) + 1
			if inv.cuanto_cabe("piedra", piedras) < piedras:
				return Texto.de("aviso.no_cabe_piedra")
			inv.anadir("piedra", piedras)
			_retirar(key)
			return "+%d %s" % [piedras, Objetos.nombre("piedra")]
		Trozo.T_HIERRO, Trozo.T_CRISTAL, Trozo.T_HIELO, Trozo.T_ALEACION:
			if int(herramienta.get("picar", 0)) < 2:
				return Texto.de("aviso.pico_sacar")
			var id: String = {Trozo.T_HIERRO: "hierro", Trozo.T_CRISTAL: "cristal", Trozo.T_HIELO: "hielo_eterno", Trozo.T_ALEACION: "aleacion"}[tipo]
			if inv.cuanto_cabe(id, 2) < 2:
				return Texto.de("aviso.no_cargar")
			inv.anadir(id, 2)
			_retirar(key)
			return "+2 " + Objetos.nombre(id)
	return ""


# Tira un montón al suelo, delante del punto dado.
func tirar(id: String, n: int, pos: Vector3, desgaste := -1) -> Node3D:
	if remoto:
		remoto.pedir("tirar", [id, n, desgaste, pos])
		return null
	var s := Suelto.new()
	s.iniciar(id, n, desgaste)
	add_child(s)
	s.position = Vector3(pos.x, historia.PISO_CORAZON if historia.en_corazon(pos) else edificio.altura_apoyo(pos), pos.z)
	return s


# El cofre donde queda lo que llevabas al morir. Si caíste al agua, se pone en la orilla más cercana.
func crear_tumba(donde: Vector3, cosas: Array) -> Node3D:
	var pos := donde
	if not historia.en_corazon(donde):
		var hacia: Vector3 = terreno.punto_inicial() - donde
		hacia.y = 0.0
		hacia = hacia.normalized()
		for i in 150:
			if terreno.altura(pos.x, pos.z) >= 0.4:
				break
			pos += hacia * 2.0
	var casillas := cosas.duplicate()
	while casillas.size() % 6 != 0:
		casillas.append(null)
	var t := Cofre.new()
	t.tumba = true
	t.inventario.casillas = casillas
	add_child(t)
	t.position = Vector3(pos.x, historia.PISO_CORAZON if historia.en_corazon(pos) else edificio.altura_apoyo(pos), pos.z)
	return t


# La tumba más cercana a ti (o null si no hay ninguna).
func tumba_mas_cercana() -> Node3D:
	var mejor: Node3D = null
	for t in get_tree().get_nodes_in_group("tumbas"):
		if t.is_queued_for_deletion():
			continue
		if mejor == null or (jugador and t.position.distance_to(jugador.global_position) < mejor.position.distance_to(jugador.global_position)):
			mejor = t
	return mejor


# Coloca una estación o un cofre en el suelo. Devuelve null si ahí no se puede (agua).
func colocar(tipo: String, pos: Vector3) -> Node3D:
	var h: float = terreno.altura(pos.x, pos.z)
	if h < 0.3 or historia.en_corazon(pos):
		return null
	var nodo: Node3D
	if tipo == "cofre":
		nodo = Cofre.new()
	elif tipo == "cama":
		nodo = Cama.new()
	else:
		nodo = Estacion.new()
		nodo.iniciar(tipo)
	add_child(nodo)
	nodo.position = Vector3(pos.x, edificio.altura_apoyo(pos), pos.z)
	return nodo


# Por qué no se puede dejar ahí un cofre, una cama... ("" si se puede).
func motivo_objeto(pos: Vector3) -> String:
	if terreno.altura(pos.x, pos.z) < 0.3 or historia.en_corazon(pos):
		return Texto.de("obra.aqui_no")
	for n in get_children():
		if n is Cofre or n is Cama or n is Estacion:
			if n.position.distance_to(pos) < 1.2 and not n.is_queued_for_deletion():
				return Texto.de("obra.ocupado")
	return ""


# Lo que estaba encima de un suelo que ha desaparecido (cofres, camas, tumbas, montones...) baja a lo que haya debajo.
func _bajar_cosas(casillas: Dictionary) -> void:
	for n in get_children():
		if (n is Cofre or n is Cama or n is Estacion or n is Suelto) and casillas.has(Vector2i(floori(n.position.x / 3.0), floori(n.position.z / 3.0))) and not historia.en_corazon(n.position):
			n.position.y = minf(n.position.y, edificio.altura_apoyo(n.position))


# El cofre, mesa, cama u hoguera que hay justo en ese punto, o null. La caja del principio y las tumbas no cuentan.
func objeto_en(p: Vector3) -> Node3D:
	for n in get_children():
		if (n is Cofre or n is Cama or n is Estacion) and n != cofre_inicial and not n.is_queued_for_deletion() and not (n is Cofre and n.tumba):
			var d: Vector3 = p - n.position
			if Vector2(d.x, d.z).length() < 0.85 and d.y > -0.3 and d.y < 1.4:
				return n
	return null


static func id_de_objeto(n: Node3D) -> String:
	return "cofre" if n is Cofre else ("cama" if n is Cama else ("mesa_trabajo" if n.tipo == "mesa" else n.tipo))


# Lo recoge del mundo. Devuelve "" o por qué no se puede.
func quitar_objeto(n: Node3D) -> String:
	if n is Cofre:
		if n.has_meta("usa") or (jugador and jugador.cofre_abierto == n):
			return Texto.de("aviso.en_uso")
		if n.inventario.casillas.any(func(c): return c != null):
			return Texto.de("aviso.vacia_cofre")
	for grupo in ["interactuables", "estaciones"]:
		n.remove_from_group(grupo)
	n.queue_free()
	return ""


# Los tipos de estación ("mesa", "hoguera") que hay a tu alcance.
func estaciones_cerca(pos: Vector3) -> Array:
	var tipos := []
	for e in get_tree().get_nodes_in_group("estaciones"):
		if e.global_position.distance_to(pos) <= Estacion.ALCANCE and not e.tipo in tipos:
			tipos.append(e.tipo)
	return tipos


# Apunta en el mapa lo que rodea a "p". Devuelve las celdas que no se conocían.
func explorar(p: Vector3) -> PackedInt32Array:
	var nuevas := PackedInt32Array()
	if p.y > 150.0:  # dentro del Corazón no se está en el mapa
		return nuevas
	if explorado.size() != MAPA * MAPA:
		explorado.resize(MAPA * MAPA)
	var centro := Vector2(p.x, p.z) / CELDA_MAPA
	var r := VISTA_MAPA / CELDA_MAPA
	for cz in range(maxi(0, int(centro.y - r)), mini(MAPA, int(centro.y + r) + 1)):
		for cx in range(maxi(0, int(centro.x - r)), mini(MAPA, int(centro.x + r) + 1)):
			var i := cz * MAPA + cx
			if explorado[i] == 0 and Vector2(cx + 0.5, cz + 0.5).distance_to(centro) <= r:
				explorado[i] = 1
				nuevas.append(i)
	return nuevas


func visto(x: float, z: float) -> bool:
	var c := Vector2i(int(x / CELDA_MAPA), int(z / CELDA_MAPA))
	return explorado.size() == MAPA * MAPA and c.x >= 0 and c.y >= 0 and c.x < MAPA and c.y < MAPA and explorado[c.y * MAPA + c.x] == 1
