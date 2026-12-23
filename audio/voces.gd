extends Node
# Las voces de los animales y los jefes, colocadas en 3D. Solo mira lo que hacen (estado y vida),
# así que no cambia nada del juego y también vale para el invitado en red.
# Sonidos CC0 de Freesound: audio/documentation/AUDIO_ASSET_LICENSES.md.

# especie: [tono, de vez en cuando, al ponerse en alerta o huir, al atacar, al herirle, al aullar (si aúlla)]
const VOCES := {
	"troton": [1.0, "caballo", "caballo", "caballo", "caballo"],
	"cria": [1.4, "caballo", "caballo", "caballo", "caballo"],
	"rastrillo": [1.0, "zorro", "zorro", "zorro", "zorro"],
	"tigre": [1.0, "monstruo_aliento", "monstruo_aliento", "tigre_rugido", "tigre_dolor"],
	"lobo": [1.0, "", "lobo_grunido", "lobo_grunido", "lobo_quejido", "lobo_aullido"],
	"mandibula": [1.0, "", "cocodrilo", "cocodrilo_ataque", "cocodrilo"],
	# Los jefes comparten sonidos, cada uno en su tono.
	"guardian": [0.8, "monstruo_aliento", "monstruo_rugido", "monstruo_rugido", "monstruo_dolor"],
	"ahogado": [0.7, "monstruo_aliento", "monstruo_rugido", "monstruo_rugido", "monstruo_dolor"],
	"gorm": [0.6, "monstruo_aliento", "monstruo_rugido", "monstruo_rugido", "monstruo_dolor"],
	"espejismo": [1.4, "monstruo_aliento", "monstruo_rugido", "monstruo_rugido", "monstruo_dolor"],
	"hiemal": [0.55, "monstruo_aliento", "monstruo_rugido", "monstruo_rugido", "monstruo_dolor"],
	"coro": [0.9, "monstruo_dolor", "monstruo_rugido", "monstruo_rugido", "monstruo_dolor"],
}
const LEJOS := 50.0     # metros: más allá no se oye
const AULLIDO := 90.0   # un aullido se oye desde más lejos
const A_LA_VEZ := 6     # voces sonando como mucho

var principal
var tocadas := {}       # archivo -> veces que ha sonado (para las pruebas)
var _sabido := {}       # animal -> [estado, vida, silencio que queda, altavoz]


func _process(delta: float) -> void:
	if principal.jugador == null:
		_sabido = {}
		return
	if get_tree().paused:
		return
	var oido: Vector3 = principal.jugador.global_position
	var sonando := _sabido.values().filter(func(s): return is_instance_valid(s[3]) and s[3].playing).size()
	for a in principal.mundo.fauna.animales:
		if not VOCES.has(a.especie):
			continue
		if not _sabido.has(a) or not is_instance_valid(_sabido[a][3]):
			var nuevo := AudioStreamPlayer3D.new()
			nuevo.bus = "Criaturas"
			nuevo.max_distance = LEJOS
			nuevo.unit_size = 8.0
			a.add_child(nuevo)
			_sabido[a] = [a.estado, a.vida, randf_range(2.0, 12.0), nuevo]
		var s: Array = _sabido[a]
		var cual := 0
		if a.vida < s[1]:
			cual = 4
		elif a.estado != s[0]:
			if a.estado in ["embestir", "aviso", "pelear"] or (s[0] == "escondido" and a.estado == "perseguir"):
				cual = 3
			elif a.estado == "aullar":
				cual = 5
			elif a.estado in ["alerta", "huir"]:
				cual = 2
		s[2] -= delta
		if cual == 0 and s[2] <= 0.0 and not a.estado in ["dormir", "escondido", "madriguera"] and sonando < A_LA_VEZ:
			cual = 1
		s[0] = a.estado
		s[1] = a.vida
		if cual == 0:
			continue
		s[2] = randf_range(8.0, 22.0)
		var archivo: String = VOCES[a.especie][cual]
		if archivo == "" or not a.visible or a.global_position.distance_to(oido) > (AULLIDO if cual == 5 else LEJOS):
			continue
		var p: AudioStreamPlayer3D = s[3]
		p.stream = load("res://audio/sfx/animales/%s.ogg" % archivo)
		p.max_distance = AULLIDO if cual == 5 else LEJOS
		p.pitch_scale = VOCES[a.especie][0] * randf_range(0.93, 1.07)
		p.volume_linear = 0.35 if cual == 1 else 1.0
		p.play()
		sonando += 1
		tocadas[archivo] = tocadas.get(archivo, 0) + 1
	for a in _sabido.keys():
		if not is_instance_valid(a):
			_sabido.erase(a)
