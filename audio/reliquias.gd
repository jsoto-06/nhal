extends Node
# Ruinas y tecnología: zumbidos en 3D junto a lo que se examina y crujidos en los restos de las naves.
# Solo mira las cosas del mundo, no las cambia. Sonidos CC0 de Kenney.

# [trozo del aviso de E, sonido en bucle, tono, volumen]
const ZUMBIDOS := [
	["MERA", "computerNoise_000", 1.0, 0.12],
	["nodo", "engineCircular_000", 0.5, 0.5],
	["piedra", "spaceEngineLow_000", 0.6, 0.3],
	["inscripción", "spaceEngineLow_000", 0.5, 0.3],
	["estela", "spaceEngineLow_000", 0.7, 0.25],
	["sello", "spaceEngineLow_000", 0.4, 0.5],
]
const LEJOS := 18.0  # metros: más allá no se oye

var principal
var crujidos := 0                      # para las pruebas
var _crujido := AudioStreamPlayer3D.new()
var _plazo := 0.0
var _repaso := 0.0


func _ready() -> void:
	var azar := AudioStreamRandomizer.new()
	azar.random_pitch = 1.3
	for i in [1, 2, 3]:
		azar.add_stream(-1, load("res://audio/sfx/tecnologia/creak%d.ogg" % i))
	_crujido.stream = azar
	_crujido.bus = "Ambiente"
	_crujido.pitch_scale = 0.6  # más grave: es un casco de metal, no una tabla
	_crujido.max_distance = 30.0
	add_child(_crujido)


# Qué suena en un sitio: [sonido, tono, volumen], o nada (las personas y los diarios no zumban).
func zumbido(punto: Node3D) -> Array:
	for z in ZUMBIDOS:
		if z[0] in punto.rotulo:
			return z.slice(1)
	if principal.mundo.historia.en_corazon(punto.global_position):
		return ["spaceEngineLow_000", 0.45, 0.3]
	return []


func _process(delta: float) -> void:
	if principal.jugador == null:
		return
	_repaso -= delta
	if _repaso <= 0.0:  # aparecen y desaparecen con la historia
		_repaso = 1.0
		for n in get_tree().get_nodes_in_group("interactuables"):
			if "accion" in n and not n.has_meta("zumba"):
				_poner(n)
	_plazo -= delta
	if _plazo <= 0.0:
		_plazo = randf_range(7.0, 18.0)
		var p: Vector3 = principal.jugador.global_position
		for resto in [principal.mundo.cofre_inicial.global_position, principal.mundo.fauna.guarida]:
			if p.distance_to(resto) < 25.0:
				_crujido.global_position = resto + Vector3.UP * 2.0
				_crujido.play()
				crujidos += 1
				break


func _poner(punto: Node3D) -> void:
	var z := zumbido(punto)
	punto.set_meta("zumba", not z.is_empty())
	if z.is_empty():
		return
	var sonido: AudioStreamOggVorbis = load("res://audio/sfx/tecnologia/%s.ogg" % z[0])
	sonido.loop = true
	var p := AudioStreamPlayer3D.new()
	p.stream = sonido
	p.bus = "Ambiente"
	p.pitch_scale = z[1]
	p.volume_linear = z[2]
	p.max_distance = LEJOS
	p.unit_size = 4.0
	p.autoplay = true
	punto.add_child(p)
