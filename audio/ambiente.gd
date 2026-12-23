extends Node
# Ambiente en bucle: olas cerca del mar, viento según la región y lluvia cuando llueve.
# Sonidos CC0 de Freesound: audio/documentation/AUDIO_ASSET_LICENSES.md.

const CAPAS := {"olas": 1.0, "viento": 0.6, "lluvia": 0.8}  # volumen máximo de cada una
const VIENTO := {"costa": 0.3, "lumen": 0.5, "pantano": 0.3, "desierto": 0.7, "montana": 0.85, "cumbres": 1.0}
const FUNDIDO := 2.0  # segundos

var principal
var _capas := {}  # nombre -> AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for nombre in CAPAS:
		var sonido: AudioStreamOggVorbis = load("res://audio/ambience/%s.ogg" % nombre)
		sonido.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = sonido
		p.bus = "Ambiente"
		p.volume_linear = 0.0
		add_child(p)
		_capas[nombre] = p


# Cuánto suena cada capa (0 a 1) en un sitio. Bajo techo se oye apagado; en El Corazón, nada.
func mezcla(p: Vector3) -> Dictionary:
	var mundo = principal.mundo
	if mundo.historia.en_corazon(p):
		return {"olas": 0.0, "viento": 0.0, "lluvia": 0.0}
	var region: String = principal.musica.region(mundo.terreno, p.x, p.z)
	var fuera := 0.35 if mundo.edificio.hay_techo(p) else 1.0
	var tierra_adentro: float = mundo.terreno.z_costa(p.x) - p.z
	var lluvia: float = mundo.intensidad_lluvia
	var viento: float = VIENTO[region]
	if region == "cumbres":  # allí no llueve: nieva, y el mal tiempo es más viento
		viento = 0.6 + 0.4 * lluvia
		lluvia = 0.0
	elif region == "desierto":  # ni aquí: el mal tiempo es una tormenta de arena
		viento = 0.7 + 0.3 * lluvia
		lluvia = 0.0
	return {"olas": clampf((100.0 - tierra_adentro) / 85.0, 0.0, 1.0) * fuera, "viento": viento * fuera, "lluvia": lluvia * fuera}


func _process(delta: float) -> void:
	var cuanto: Dictionary = {} if principal.jugador == null else mezcla(principal.jugador.global_position)
	for nombre in _capas:
		var p: AudioStreamPlayer = _capas[nombre]
		var meta: float = CAPAS[nombre] * cuanto.get(nombre, 0.0)
		if meta > 0.0 and not p.playing:
			p.play()
		p.volume_linear = move_toward(p.volume_linear, meta, CAPAS[nombre] * delta / FUNDIDO)
		if meta == 0.0 and p.volume_linear == 0.0:
			p.stop()
