extends Node3D
# El aspecto de los animales con modelo de Animal Animator (CC BY 4.0, ver CREDITOS.md).
# Miran hacia -z como el resto. Solo es aspecto: el choque y las reglas no cambian.

const RUTAS := ["troton/caballo.glb", "lobo/lobo.scn", "tigre/tigre.glb", "rastrillo/zorro.glb", "mandibula/cocodrilo.glb"]

static var _leidos := {}  # ruta -> escena: se quedan en memoria; leer una en plena partida paraba el juego hasta 0,3 s

var animacion: AnimationPlayer
var _mallas: Array = []
var _rojo: StandardMaterial3D


# Empieza a leerlos en segundo plano mientras carga la partida.
static func preparar() -> void:
	for r in RUTAS:
		var ruta: String = "res://arte/modelos/" + r
		if not _leidos.has(ruta):
			_leidos[ruta] = null
			ResourceLoader.load_threaded_request(ruta)


static func _escena(ruta: String) -> PackedScene:
	if _leidos.get(ruta) == null:
		_leidos[ruta] = ResourceLoader.load_threaded_get(ruta) if _leidos.has(ruta) else load(ruta)
	return _leidos[ruta]


func _init(ruta: String, escala: float, quieto: String) -> void:
	var modelo: Node3D = _escena(ruta).instantiate()
	modelo.rotation.y = PI  # los archivos miran hacia +z
	modelo.scale = Vector3.ONE * escala
	add_child(modelo)
	_mallas = modelo.find_children("*", "MeshInstance3D", true, false)
	animacion = modelo.find_children("*", "AnimationPlayer", true, false)[0]
	for n in animacion.get_animation_list():
		animacion.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	animacion.playback_default_blend_time = 0.25
	animacion.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL  # la mueve Criatura
	animacion.play(quieto)
	_rojo = StandardMaterial3D.new()
	_rojo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rojo.albedo_color = Color(1.0, 0.25, 0.2, 0.55)


func animar(nombre: String, ritmo: float, herido: bool) -> void:
	if animacion.current_animation != nombre:
		animacion.play(nombre)
	animacion.speed_scale = ritmo
	for m in _mallas:
		m.material_overlay = _rojo if herido else null
