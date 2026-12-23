extends RefCounted
# El cielo del juego, hecho con fotos de cielos reales (HDRI de Poly Haven): día, atardecer, noche y lluvia, según
# la hora y el tiempo. Sobre la guarida de cada monstruo se abre el suyo, que entra poco a poco al acercarse.

const FOTOS := {"foto_dia": "kloofendal_48d_partly_cloudy_puresky", "foto_tarde": "kloppenheim_06_puresky",
	"foto_noche": "qwantani_night_puresky", "foto_lluvia": "overcast_soil_puresky"}
const SOL_DIA := 0.5952    # en qué punto del ancho de cada foto está su sol
const SOL_TARDE := 0.6069

const LEJOS := 75.0      # aquí empieza a notarse
const DENTRO := 38.0     # y aquí ya es todo suyo
const CARGAR := 170.0    # desde aquí se va leyendo del disco, para que no dé tirones
# monstruo -> [HDRI, luz de día, luz de noche, tinte, cuánto sol queda, color del sol, color de la niebla]
const CIELOS := {
	"guardian": ["kloofendal_overcast_puresky", 0.75, 0.05, Color(0.86, 0.93, 1.0), 0.45, Color("dfe8f0"), Color("8f9ca6")],
	"ahogado": ["kloppenheim_07_puresky", 0.8, 0.06, Color(0.78, 1.0, 0.72), 0.4, Color("d8f0c0"), Color("6f8468")],
	"gorm": ["belfast_sunset_puresky", 0.9, 0.07, Color(1.0, 0.8, 0.68), 0.8, Color("ffb070"), Color("b98a72")],
	"espejismo": ["goegap", 1.7, 0.05, Color(1.0, 0.95, 0.88), 1.0, Color("fff0d0"), Color("d8c09a")],
	"hiemal": ["qwantani_night_puresky", 0.5, 0.35, Color(0.5, 0.72, 1.0), 0.25, Color("a8c8ff"), Color("52687e")],
	"coro": ["small_cave", 1.6, 1.6, Color(0.75, 0.6, 1.0), 1.0, Color.WHITE, Color("1a1430")],
}

var peso := 0.0
var cual := ""
var material := ShaderMaterial.new()
var _puesto := ""        # el HDRI que tiene ahora el material


func _init() -> void:
	material.shader = preload("res://mundo/cielo.gdshader")
	for f in FOTOS:
		material.set_shader_parameter(f, load("res://arte/cielos/%s.hdr" % FOTOS[f]))


# "t" es el ángulo del sol (Reloj.angulo) y "alt" su altura.
func poner_hora(t: float, alt: float, dia: float, atardecer: float, lluvia: float) -> void:
	material.set_shader_parameter("dia", dia)
	material.set_shader_parameter("tarde", smoothstep(0.0, 1.0, atardecer))
	material.set_shader_parameter("luz_tarde", 0.5 * smoothstep(-0.24, 0.12, alt))
	material.set_shader_parameter("lluvia", lluvia)
	material.set_shader_parameter("giro", fposmod(SOL_DIA + t / TAU, 1.0))
	material.set_shader_parameter("giro_tarde", SOL_TARDE - atan2(-sin(t), 0.3) / TAU)


# El de los monstruos. Lo llama mundo al final de cada imagen, con la luz normal ya calculada.
func actualizar(mundo, dia: float) -> void:
	var p: Vector3 = mundo.jugador.global_position
	var cueva: bool = mundo.historia.en_corazon(p)
	var cerca := INF
	cual = ""
	for e in mundo.fauna.casas:
		if (e == "coro") != cueva:
			continue
		var casa: Vector3 = mundo.fauna.casas[e]
		var d := Vector2(p.x - casa.x, p.z - casa.z).length()
		if d < cerca:
			cerca = d
			cual = e
	peso = 1.0 if cueva and cual != "" else smoothstep(LEJOS, DENTRO, cerca)
	if cual != "" and (cueva or cerca < CARGAR) and _puesto != cual:
		var ruta := "res://arte/cielos/%s.hdr" % CIELOS[cual][0]
		match ResourceLoader.load_threaded_get_status(ruta):
			ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				ResourceLoader.load_threaded_request(ruta)
			ResourceLoader.THREAD_LOAD_LOADED:
				material.set_shader_parameter("panorama", ResourceLoader.load_threaded_get(ruta))
				_puesto = cual
	var entorno: Environment = mundo._entorno
	if peso <= 0.0 or _puesto != cual:
		peso = 0.0
		material.set_shader_parameter("peso", 0.0)
		return
	var c: Array = CIELOS[cual]
	material.set_shader_parameter("peso", peso)
	material.set_shader_parameter("luz", lerpf(c[2], c[1], dia))
	material.set_shader_parameter("tinte", c[3])
	material.set_shader_parameter("baja", 0.027 if cual == "espejismo" else 0.0)
	mundo._sol.light_energy *= lerpf(1.0, c[4], peso)
	mundo._sol.light_color = mundo._sol.light_color.lerp(c[5], peso)
	var niebla: Color = c[6]
	entorno.fog_light_color = entorno.fog_light_color.lerp(niebla * lerpf(0.15, 1.0, dia), peso * 0.8)
