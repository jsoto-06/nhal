extends MeshInstance3D
# El agua del juego: una rejilla que sigue al jugador, y un mapa de alturas del suelo a su alrededor
# para saber dónde hay poco fondo (color, espuma y orilla suave). El mapa se rehace en segundo plano.

const LADO := 256      # metros que cubre el mapa; más lejos el agua se ve como honda
const MARGEN := 32.0   # cuánto se aleja el jugador antes de rehacerlo

var terreno
var centro_mapa := Vector2(INF, INF)
var imagen: Image
var _textura: ImageTexture
var _pedido := Vector2.ZERO
var _tarea := -1
var _paso := 1


func crear(t) -> void:
	terreno = t
	mesh = malla()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://arte/agua.gdshader")
	mat.set_shader_parameter("manchas", ruido(0.02, false))
	mat.set_shader_parameter("rizos_a", ruido(0.03, true))
	mat.set_shader_parameter("rizos_b", ruido(0.06, true))
	mat.set_shader_parameter("lado", LADO + 1.0)
	material_override = mat


static func ruido(frecuencia: float, como_relieve: bool) -> NoiseTexture2D:
	var r := FastNoiseLite.new()
	r.seed = int(frecuencia * 1000.0)
	r.frequency = frecuencia
	var t := NoiseTexture2D.new()
	t.noise = r
	t.seamless = true
	t.as_normal_map = como_relieve
	t.bump_strength = 4.0
	return t


# Rejilla fina cerca (un punto por metro) que se va abriendo hacia el horizonte.
static func malla(paso := 1) -> ArrayMesh:
	var ejes := PackedFloat32Array()
	for i in range(-160, 161, paso):
		var a := absf(i)
		ejes.append(signf(i) * (a if a <= 130.0 else 130.0 + pow(a - 130.0, 2.0)))
	var n := ejes.size()
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for j in n:
		for i in n:
			v.append(Vector3(ejes[i], 0.0, ejes[j]))
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			ix.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	var datos := []
	datos.resize(Mesh.ARRAY_MAX)
	datos[Mesh.ARRAY_VERTEX] = v
	datos[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos)
	return m


# En calidad baja, un punto cada dos metros: la cuarta parte de triángulos.
func detalle(calidad: int) -> void:
	var paso := 2 if calidad == 0 else 1
	if paso != _paso:
		_paso = paso
		mesh = malla(paso)


# Se llama en cada imagen con la posición del jugador y el nivel del agua.
func seguir(p: Vector3, nivel: float) -> void:
	# A saltos de un metro, para que las olas no "naden" al moverse la rejilla.
	position = Vector3(floorf(p.x), nivel, floorf(p.z))
	if _tarea >= 0:
		if WorkerThreadPool.is_task_completed(_tarea):
			WorkerThreadPool.wait_for_task_completion(_tarea)
			_tarea = -1
			_poner()
		return
	var c := Vector2(p.x, p.z).floor()
	if c.distance_to(centro_mapa) <= MARGEN:
		return
	_pedido = c
	if _textura == null:
		_calcular(c)  # la primera vez, ya: se está cargando la partida
		_poner()
	else:
		_tarea = WorkerThreadPool.add_task(_calcular.bind(c))


# El fondo ha cambiado (han picado el suelo): se vuelve a medir en cuanto se pueda.
func refrescar() -> void:
	centro_mapa = Vector2.INF


func _calcular(c: Vector2) -> void:
	var alturas := PackedFloat32Array()
	alturas.resize((LADO + 1) * (LADO + 1))
	for j in LADO + 1:
		for i in LADO + 1:
			alturas[j * (LADO + 1) + i] = terreno.altura(c.x - LADO / 2 + i, c.y - LADO / 2 + j)
	imagen = Image.create_from_data(LADO + 1, LADO + 1, false, Image.FORMAT_RF, alturas.to_byte_array())


func _poner() -> void:
	centro_mapa = _pedido
	if _textura == null:
		_textura = ImageTexture.create_from_image(imagen)
		material_override.set_shader_parameter("alturas", _textura)
	else:
		_textura.update(imagen)
	material_override.set_shader_parameter("origen", centro_mapa - Vector2.ONE * (LADO / 2 + 0.5))


func _exit_tree() -> void:
	if _tarea >= 0:
		WorkerThreadPool.wait_for_task_completion(_tarea)
		_tarea = -1
