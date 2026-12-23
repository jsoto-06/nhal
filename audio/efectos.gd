extends Node
# Efectos de sonido: pasos según el suelo, lo que hace el jugador y los botones.
# Todos son de Kenney (CC0): audio/documentation/AUDIO_ASSET_LICENSES.md.

# nombre: [archivos, volumen, canal]
const SONIDOS := {
	"paso_hierba": [["footstep_grass_000", "footstep_grass_001", "footstep_grass_002", "footstep_grass_003", "footstep_grass_004"], 0.5, "Efectos"],
	"paso_nieve": [["footstep_snow_000", "footstep_snow_001", "footstep_snow_002", "footstep_snow_003", "footstep_snow_004"], 0.5, "Efectos"],
	"paso_madera": [["footstep_wood_000", "footstep_wood_001", "footstep_wood_002", "footstep_wood_003", "footstep_wood_004"], 0.5, "Efectos"],
	"paso_piedra": [["footstep_concrete_000", "footstep_concrete_001", "footstep_concrete_002", "footstep_concrete_003", "footstep_concrete_004"], 0.5, "Efectos"],
	# Provisional: no hay todavía pasos de arena; la moqueta es lo más blando que tenemos.
	"paso_arena": [["footstep_carpet_000", "footstep_carpet_001", "footstep_carpet_002", "footstep_carpet_003", "footstep_carpet_004"], 0.6, "Efectos"],
	"caer": [["impactSoft_medium_000", "impactSoft_medium_001", "impactSoft_medium_002"], 0.8, "Efectos"],
	"talar": [["impactWood_medium_000", "impactWood_medium_001", "impactWood_medium_002", "impactWood_medium_003", "impactWood_medium_004"], 0.8, "Efectos"],
	"picar": [["impactMining_000", "impactMining_001", "impactMining_002", "impactMining_003", "impactMining_004"], 0.8, "Efectos"],
	"recoger": [["handleSmallLeather", "handleSmallLeather2"], 0.8, "Efectos"],
	"puerta_abre": [["doorOpen_1", "doorOpen_2"], 0.8, "Efectos"],
	"puerta_cierra": [["doorClose_1", "doorClose_2", "doorClose_3", "doorClose_4"], 0.8, "Efectos"],
	"cofre": [["metalLatch"], 0.8, "Efectos"],
	"fabricar": [["metalPot1", "metalPot2", "metalPot3"], 0.6, "Efectos"],
	"construir": [["impactPlank_medium_000", "impactPlank_medium_001", "impactPlank_medium_002"], 0.8, "Efectos"],
	"atacar": [["cloth1", "cloth2", "cloth3", "cloth4"], 0.8, "Efectos"],
	"golpe": [["impactPunch_medium_000", "impactPunch_medium_001", "impactPunch_medium_002"], 0.8, "Efectos"],
	"herida": [["impactPunch_heavy_000", "impactPunch_heavy_001", "impactPunch_heavy_002"], 0.9, "Efectos"],
	"mera": [["tecnologia/computerNoise_001"], 0.25, "Efectos"],
	"reliquia": [["tecnologia/forceField_000", "tecnologia/forceField_001", "tecnologia/forceField_002"], 0.5, "Efectos"],
	"boton": [["click_001", "click_002"], 0.5, "Interfaz"],
}
const ZANCADA := 1.8  # metros entre pisada y pisada

var principal
var tocados := {}     # nombre -> veces que ha sonado (para las pruebas)
var _sonidos := {}
var _jugador
var _antes := Vector3.ZERO
var _andado := 0.0
var _en_el_aire := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for nombre in SONIDOS:
		var azar := AudioStreamRandomizer.new()
		azar.random_pitch = 1.08
		for archivo in SONIDOS[nombre][0]:
			azar.add_stream(-1, load("res://audio/sfx/%s.ogg" % archivo))
		var p := AudioStreamPlayer.new()
		p.stream = azar
		p.volume_linear = SONIDOS[nombre][1]
		p.bus = SONIDOS[nombre][2]
		p.max_polyphony = 3  # límite de copias a la vez
		add_child(p)
		_sonidos[nombre] = p
	get_tree().node_added.connect(func(n: Node):
		if n is BaseButton:
			n.pressed.connect(sonar.bind("boton")))


func sonar(nombre: String) -> void:
	tocados[nombre] = tocados.get(nombre, 0) + 1
	_sonidos[nombre].play()


func suelo(p: Vector3) -> String:
	var mundo = principal.mundo
	if mundo.historia.en_corazon(p):
		return "paso_piedra"
	if mundo.edificio.altura_apoyo(p) > mundo.terreno.altura(p.x, p.z) + 0.1:
		return "paso_madera"
	var region: String = principal.musica.region(mundo.terreno, p.x, p.z)
	return {"cumbres": "paso_nieve", "montana": "paso_piedra", "desierto": "paso_arena", "costa": "paso_arena"}.get(region, "paso_hierba")


func _physics_process(delta: float) -> void:
	var j = principal.jugador
	if j == null or get_tree().paused:
		return
	if j != _jugador:
		_jugador = j
		_antes = j.global_position
		j.suena.connect(sonar)
		j.abrir_cofre.connect(func(_c): sonar("cofre"))
	var movido := Vector2(j.global_position.x - _antes.x, j.global_position.z - _antes.z).length()
	_antes = j.global_position
	if j.nadando:
		_en_el_aire = 0.0
	elif not j.is_on_floor():
		_en_el_aire += delta
	else:
		if _en_el_aire > 0.4:
			sonar("caer")
		_en_el_aire = 0.0
		if movido < 2.0:  # más es un salto de sitio (morir, cargar), no un paso
			_andado += movido
		if _andado >= ZANCADA:
			_andado = 0.0
			sonar(suelo(j.global_position))
