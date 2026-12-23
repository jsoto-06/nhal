extends Node
# Música del menú, de cada región y del peligro.
# PROVISIONAL: las canciones de región se hicieron con Suno gratis y NO se pueden vender. Por eso no están dentro
# del proyecto: se leen de ProyectoG\musica_suno al jugar desde esta carpeta. La copia gratis para los amigos sí las
# lleva (audio/music/*.ogg, se ponen al prepararla): quitarlas de cualquier versión pública o de pago.
# Las definitivas irán en res://audio/music/<nombre>.ogg y se cargan de ahí primero
# (audio/documentation/AUDIO_ASSET_LICENSES.md).
# Las de peligro todavía no existen: mientras falten, sigue sonando la música de la región.

const PISTAS := {  # nombre: [archivo, volumen, silencio mínimo y máximo al terminar (segundos), en bucle]
	"menu": ["Vast alien world.wav", 0.5, 4.0, 8.0, false],
	"costa": ["Tide of Glass.wav", 0.4, 60.0, 240.0, false],
	"lumen": ["Bosque de Lumen.wav", 0.4, 60.0, 240.0, false],
	"pantano": ["Pantano del Velo.wav", 0.4, 60.0, 240.0, false],
	"montana": ["Montañas Hendidas.wav", 0.4, 60.0, 240.0, false],
	"desierto": ["Desierto de Vidrio.mp3", 0.4, 60.0, 240.0, false],
	"cumbres": ["Cumbres Blancas.mp3", 0.4, 60.0, 240.0, false],
	"amenaza": ["nhal_12_amenaza", 0.4, 0.0, 0.0, true],
	"detectado": ["nhal_13_detectado", 0.45, 0.0, 0.0, true],
	"combate": ["nhal_14_combate", 0.5, 0.0, 0.0, true],
	"jefe": ["nhal_15_jefe", 0.5, 0.0, 0.0, true],
	"coro": ["nhal_16_coro", 0.5, 0.0, 0.0, true],
}
const PELIGRO := ["", "amenaza", "detectado", "combate"]  # música de cada nivel (el 3 cambia con los jefes)
const FUNDIDO := 4.0       # segundos en apagarse
const FUNDIDO_PELIGRO := 1.5  # segundos en entrar la de peligro
const BAJA_CADA := 6.0     # segundos sin peligro para bajar un nivel
const CERCA := 35.0        # metros: un depredador a esta distancia que no te ha visto es una amenaza
const CERCA_JEFE := 60.0
const EN_COMBATE := 8.0    # segundos que dura el combate tras un golpe dado o recibido

var principal
var nivel := 0             # 0 calma, 1 amenaza, 2 detectado, 3 combate
var con_jefe := ""         # la especie del jefe implicado, si lo hay
var _pistas := {}  # nombre -> AudioStreamPlayer
var _espera := {}  # nombre -> silencio que queda
var _bajando := 0.0
var _golpes := 0.0
var _jugador
var _repaso := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for nombre in PISTAS:
		var sonido := _cargar(PISTAS[nombre][0])
		if sonido == null:
			continue
		if PISTAS[nombre][4]:
			if sonido is AudioStreamWAV:
				sonido.loop_mode = AudioStreamWAV.LOOP_FORWARD
				sonido.loop_end = int(sonido.get_length() * sonido.mix_rate)
			elif "loop" in sonido:
				sonido.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = sonido
		p.bus = "Música"
		p.volume_linear = 0.0
		p.finished.connect(func(): _espera[nombre] = randf_range(PISTAS[nombre][2], PISTAS[nombre][3]))
		add_child(p)
		_pistas[nombre] = p
		_espera[nombre] = 0.0


# Primero la definitiva dentro del proyecto; si no, la provisional de fuera (solo desde el editor).
func _cargar(archivo: String) -> AudioStream:
	var base := archivo.get_basename()
	if ResourceLoader.exists("res://audio/music/%s.ogg" % base):
		return load("res://audio/music/%s.ogg" % base)
	if not OS.has_feature("editor"):
		return null
	var carpeta := ProjectSettings.globalize_path("res://").path_join("../musica_suno")
	for ext in [archivo.get_extension()] if archivo.get_extension() != "" else ["wav", "mp3"]:
		var ruta := carpeta.path_join(base + "." + ext)
		if FileAccess.file_exists(ruta):
			return AudioStreamMP3.load_from_file(ruta) if ext == "mp3" else AudioStreamWAV.load_from_file(ruta)
	return null


func hay() -> bool:
	return not _pistas.is_empty()


# Qué pista toca ahora: "" es silencio (El Corazón aún no tiene música).
func quiere() -> String:
	if principal.jugador == null:
		return "menu"
	var p: Vector3 = principal.jugador.global_position
	var n := nivel
	while n > 0:  # si falta la canción de ese nivel, la del nivel de abajo
		var peligro: String = PELIGRO[n] if n < 3 or con_jefe == "" else ("coro" if con_jefe == "coro" else "jefe")
		if _pistas.has(peligro):
			return peligro
		n -= 1
	return "" if principal.mundo.historia.en_corazon(p) else region(principal.mundo.terreno, p.x, p.z)


func region(t, x: float, z: float) -> String:
	for r in ["pantano", "desierto", "montana", "cumbres"]:
		if t.call("en_" + r, x, z):
			return r
	return "costa" if principal.mundo._rec["vestido"].en_costa(x, z) else "lumen"


# Lo que piden los animales cercanos: [nivel, jefe]. Solo cuentan los que de verdad pueden hacerte daño:
# un trotón o un rastrillo tranquilos, o uno domado, nunca activan el peligro.
#   amenaza: un depredador o jefe cerca que todavía no te ha visto
#   detectado: te ha visto (alerta, o un jefe despierto persiguiéndote)
#   combate: embiste o ataca, o acabáis de golpearos
static func evaluar(animales: Array, pos: Vector3) -> Array:
	var nivel := 0
	var jefe := ""
	var jefe_nivel := 0
	for a in animales:
		if not is_instance_valid(a) or a.domado or not a.visible:  # los escondidos no cuentan
			continue
		var es_jefe: bool = a.has_method("texto_barra")
		var peligroso: bool = es_jefe or a.info.get("cazador", false) or a.especie == "mandibula"
		var d: float = a.global_position.distance_to(pos)
		var este := 0
		if a.estado in ["embestir", "aviso", "abierta", "concha"] and d < 40.0 and (peligroso or a.estado == "embestir"):
			este = 3
		elif peligroso and a.estado in ["alerta", "perseguir"] and d < 45.0:
			este = 2
		elif peligroso and a.estado != "escondido" and a.estado != "madriguera" and d < (CERCA_JEFE if es_jefe else (12.0 if a.especie == "mandibula" else CERCA)):
			este = 1
		nivel = maxi(nivel, este)
		if es_jefe and este >= 2 and este > jefe_nivel:
			jefe = a.especie
			jefe_nivel = este
	return [nivel, jefe]


func _process(delta: float) -> void:
	if principal.jugador != null and principal.jugador != _jugador:
		_jugador = principal.jugador
		_jugador.suena.connect(func(n: String):
			if n == "herida" or (n == "golpe" and nivel > 0):  # pegar a un animal inofensivo no es un combate
				_golpes = EN_COMBATE)
	_golpes = maxf(0.0, _golpes - delta)
	_repaso -= delta
	if _repaso <= 0.0:
		_repaso = 0.2
		_peligro(0.2)
	var toca := quiere()
	for nombre in _pistas:
		var p: AudioStreamPlayer = _pistas[nombre]
		var meta: float = PISTAS[nombre][1] if nombre == toca else 0.0
		if nombre == toca and not p.playing:
			_espera[nombre] -= delta
			if _espera[nombre] <= 0.0:
				p.play()
		var tarda := FUNDIDO_PELIGRO if meta > p.volume_linear and PISTAS[nombre][4] else FUNDIDO
		p.volume_linear = move_toward(p.volume_linear, meta, PISTAS[nombre][1] * delta / tarda)
		if meta == 0.0 and p.volume_linear == 0.0:
			p.stop()


# Sube al instante, baja de uno en uno cada BAJA_CADA segundos sin peligro.
func _peligro(paso: float) -> void:
	if principal.jugador == null:
		nivel = 0
		con_jefe = ""
		return
	var visto := evaluar(principal.mundo.fauna.animales, principal.jugador.global_position)
	if _golpes > 0.0:
		visto[0] = 3
	if visto[0] >= nivel:
		nivel = visto[0]
		con_jefe = visto[1]
		_bajando = 0.0
	else:
		_bajando += paso
		if _bajando >= BAJA_CADA:
			_bajando = 0.0
			nivel -= 1
			if nivel < 3:
				con_jefe = ""
