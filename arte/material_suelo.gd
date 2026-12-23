extends RefCounted
# El material del suelo con texturas. Lo usan el juego (solo en la Costa) y la escena de referencia.

const JUEGOS := {"arena": "coast_sand_01", "grava": "coast_sand_rocks_02", "tierra": "forrest_ground_01", "roca": "rock_face_03",
	"hojas": "forest_leaves_02", "barro": "brown_mud_leaves_01", "duna": "sand_01", "nieve": "snow_02"}


static func crear(manchas: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://arte/suelo.gdshader")
	for n in JUEGOS:
		for m in ["color", "normal", "arm"]:
			mat.set_shader_parameter("%s_%s" % [n, m], load("res://arte/texturas/%s/%s.jpg" % [JUEGOS[n], m]))
	mat.set_shader_parameter("manchas", manchas)
	mat.set_shader_parameter("tinte_arena", Color(1.45, 1.3, 1.08))
	mat.set_shader_parameter("tinte_grava", Color(1.55, 1.42, 1.22))
	mat.set_shader_parameter("tinte_tierra", Color(0.78, 0.98, 0.6))
	mat.set_shader_parameter("tinte_roca", Color(0.95, 0.92, 0.86))
	return mat


# En el juego, cada región tiene su suelo. "terreno" ya tiene que saber dónde está cada una.
static func limitar_a_la_costa(mat: ShaderMaterial, terreno, lumen_z: float) -> void:
	mat.set_shader_parameter("por_regiones", true)
	mat.set_shader_parameter("lumen_z", lumen_z)
	for region in ["pantano", "desierto", "montana", "cumbres"]:
		mat.set_shader_parameter(region, terreno.get(region))
