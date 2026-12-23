extends RefCounted
# La ropa que se ve puesta. Las formas las cose pruebas/hacer_ropa.tscn sobre el cuerpo del náufrago y se mueven
# con su mismo esqueleto; aquí solo se eligen los materiales. Lo que abriga cada prenda no se decide aquí.

const Objetos := preload("res://sistemas/objetos.gd")
const PIEL := preload("res://arte/monstruos/monstruo.gdshader")
const PELO := preload("res://arte/monstruos/pelo.gdshader")
const CARPETA := "res://arte/modelos/ropa/%s.res"
const HUESOS_CAPA := ["capa_1", "capa_2"]
const PIVOTES := [Vector3(0, 1.47, -0.16), Vector3(0, 1.05, -0.24)]
const CAPAS := 6

# Cada material: [textura de Poly Haven, metros que ocupa, tinte, largo del pelo, relieve, metal (si lo es)]
const TELAS := {
	"cuero": ["leather_white", 0.3, Color(0.56, 0.33, 0.19), 0.0, 2.2],
	"correa": ["leather_white", 0.3, Color(0.17, 0.1, 0.06), 0.0, 1.0],
	"borrego": ["curly_teddy_natural", 0.25, Color(1.0, 0.92, 0.8), 0.022, 1.0],
	"pieles": ["curly_teddy_natural", 0.4, Color(0.36, 0.31, 0.27), 0.05, 1.0],
	"cuero_crudo": ["leather_white", 0.35, Color(0.66, 0.47, 0.3), 0.0, 2.2],
	"pelo_crudo": ["curly_teddy_natural", 0.3, Color(0.62, 0.52, 0.42), 0.026, 1.0],
	"fibra": ["rough_linen", 0.16, Color(0.74, 0.68, 0.45), 0.0, 1.6],
	"trenza": ["rough_linen", 0.08, Color(0.62, 0.5, 0.28), 0.0, 1.6],
	"curtido": ["leather_white", 0.32, Color(0.36, 0.2, 0.12), 0.0, 2.4],
	"duna": ["rough_linen", 0.2, Color(0.95, 0.72, 0.46), 0.0, 1.3],
	"anil": ["rough_linen", 0.12, Color(0.13, 0.22, 0.42), 0.0, 1.4],
	"cuero_gris": ["leather_white", 0.35, Color(0.36, 0.42, 0.5), 0.0, 2.2],
	"pelo_blanco": ["curly_teddy_natural", 0.3, Color(1.0, 1.0, 1.0), 0.034, 1.0],
	"placa": ["metal_plate_02", 0.7, Color(1.5, 1.45, 1.7), 0.0, 0.7, 0.55],
	"malla": ["rough_linen", 0.06, Color(0.11, 0.1, 0.19), 0.0, 1.6],
	"seda": ["rough_linen", 0.1, Color(0.24, 0.16, 0.42), 0.0, 1.0],
	"lino": ["rough_linen", 0.22, Color(1.0, 0.9, 0.7), 0.0, 1.0],
}

# La parte del traje que cada prenda tapa del todo y no se dibuja, para que no asome: [alto desde, hasta, |x| desde, hasta]
const TAPA := {
	"abrigo": [[0.7, 1.5, 0.0, 0.58]],
	"camisa_fibra": [[0.9, 1.5, 0.0, 0.38]],
	"chaleco_piel": [[0.94, 1.32, 0.0, 0.3], [1.3, 1.42, 0.0, 0.19], [1.4, 1.46, 0.0, 0.16]],
	"pantalon_fibra": [[0.2, 0.96, 0.0, 0.4]],
	"pantalon_piel": [[0.2, 0.96, 0.0, 0.4]],
	"botas_piel": [[-1.0, 0.27, 0.0, 0.4]],
	"tunica_desierto": [[0.7, 1.5, 0.0, 0.52]],
	"parka_cumbres": [[0.7, 1.5, 0.0, 0.58]],
	"peto_cuero": [[0.9, 1.32, 0.0, 0.3], [1.3, 1.42, 0.0, 0.19], [1.4, 1.46, 0.0, 0.16]],
	"pantalon_curtido": [[0.2, 0.96, 0.0, 0.4]],
	"pantalon_cumbres": [[0.2, 0.96, 0.0, 0.4]],
	"botas_curtidas": [[-1.0, 0.3, 0.0, 0.4]],
	"botas_duna": [[-1.0, 0.25, 0.0, 0.4]],
	"botas_cumbres": [[-1.0, 0.33, 0.0, 0.4]],
	"guantes_curtidos": [[1.2, 1.6, 0.49, 2.0]],
	"guantes_cumbres": [[1.2, 1.6, 0.64, 2.0]],
	"coraza_tejedora": [[0.9, 1.54, 0.0, 0.58]],
	"perneras_tejedoras": [[0.2, 0.96, 0.0, 0.4]],
	"botas_tejedoras": [[-1.0, 0.3, 0.0, 0.4]],
	"guantes_tejedores": [[1.2, 1.6, 0.52, 2.0]],
	"guantes_piel": [[1.2, 1.6, 0.64, 2.0]],
	"mitones_fibra": [[1.2, 1.6, 0.64, 0.75]],
}

# Lo que coge el tinte: la tela o la piel principal de cada prenda, y la energía de los Tejedores. El metal no.
const TENIBLES := ["cuero", "pieles", "cuero_crudo", "fibra", "curtido", "duna", "cuero_gris", "lino", "seda", "runa"]

static var _materiales := {}


static func tenible(id: String) -> bool:
	if not existe(id):
		return false
	var m: Mesh = load(CARPETA % id)
	return range(m.get_surface_count()).any(func(i): return m.surface_get_name(i) in TENIBLES)


static func existe(id: String) -> bool:
	return ResourceLoader.exists(CARPETA % id)


# Los huesos de la capa, que no vienen con el cuerpo: así cuelga y se levanta al correr.
static func preparar(esq: Skeleton3D, malla: MeshInstance3D) -> Skin:
	var piel: Skin = malla.skin.duplicate()
	var padre := esq.find_bone("spine_03")
	for i in HUESOS_CAPA.size():
		var h := esq.add_bone(HUESOS_CAPA[i])
		var reposo := Transform3D(Basis.IDENTITY, PIVOTES[i])
		esq.set_bone_parent(h, padre)
		esq.set_bone_rest(h, esq.get_bone_global_rest(padre).affine_inverse() * reposo)
		esq.reset_bone_pose(h)
		piel.add_named_bind(HUESOS_CAPA[i], reposo.affine_inverse())
		padre = h
	return piel


# Las prendas con otra forma ("_con_abrigo") según lo que lleves encima: bajo el abrigo largo los pantalones van sin
# la parte de arriba, y el cinturón se abre para rodear los faldones.
const LARGAS := ["abrigo", "tunica_desierto", "parka_cumbres"]
const CAMBIA := {"pantalon_fibra": LARGAS, "pantalon_piel": LARGAS, "pantalon_curtido": LARGAS, "pantalon_cumbres": LARGAS, "guantes_curtidos": LARGAS,
	"perneras_tejedoras": LARGAS, "guantes_tejedores": LARGAS + ["coraza_tejedora"],
	"cinturon_bolsas": LARGAS + ["camisa_fibra", "peto_cuero", "coraza_tejedora"], "nucleo_tejedor": LARGAS + ["camisa_fibra", "peto_cuero", "coraza_tejedora"]}


static func forma(id: String, puestas: Array) -> String:
	return id + "_con_abrigo" if CAMBIA.get(id, []).any(func(x): return x in puestas) else id


static func crear(id: String, piel: Skin, tinte := 0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = load(CARPETA % id)
	m.skin = piel
	for i in m.mesh.get_surface_count():
		m.set_surface_override_material(i, _material(m.mesh.surface_get_name(i), tinte))
	return m


static func _material(que: String, tinte := 0) -> Material:
	if not que in TENIBLES:
		tinte = 0
	var clave := "%s %d" % [que, tinte]
	if _materiales.has(clave):
		return _materiales[clave]
	var de_tinte: Color = Objetos.TINTES[tinte][1]
	var hecho: Material
	if TELAS.has(que):
		var d: Array = TELAS[que].duplicate()
		if tinte > 0:
			d[2] = de_tinte
		var ruta := "res://arte/texturas/%s/" % d[0]
		var mat := ShaderMaterial.new()
		mat.shader = PIEL
		for c in ["color", "normal", "arm"]:
			mat.set_shader_parameter("a_" + c, load(ruta + c + ".jpg"))
		mat.set_shader_parameter("metros", d[1])
		mat.set_shader_parameter("tono", d[2])
		mat.set_shader_parameter("gris", 0.7)
		mat.set_shader_parameter("relieve", d[4])
		mat.set_shader_parameter("metal", d[5] if d.size() > 5 else 0.0)
		var debajo := mat
		for i in (CAPAS if d[3] > 0.0 and Ajustes.calidad > 0 else 0):
			var pelo := ShaderMaterial.new()
			pelo.shader = PELO
			pelo.set_shader_parameter("a_color", load(ruta + "color.jpg"))
			pelo.set_shader_parameter("tono", d[2])
			pelo.set_shader_parameter("largo", d[3])
			pelo.set_shader_parameter("finura", 260.0)
			pelo.set_shader_parameter("capa", (i + 1.0) / CAPAS)
			debajo.next_pass = pelo
			debajo = pelo
		hecho = mat
	elif que == "velo":  # la mosquitera
		var red := StandardMaterial3D.new()
		red.albedo_color = Color(0.8, 0.84, 0.72, 0.3)
		red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		red.cull_mode = BaseMaterial3D.CULL_DISABLED
		red.roughness = 0.9
		hecho = red
	elif que == "runa":  # la energía de los Tejedores
		var runa := StandardMaterial3D.new()
		runa.albedo_color = Color("4a2c9a")
		runa.emission_enabled = true
		runa.emission = Color("8a55ff")
		runa.emission_energy_multiplier = 1.5
		if tinte > 0:
			runa.albedo_color = de_tinte.darkened(0.3)
			runa.emission = de_tinte
		hecho = runa
	elif que == "lente":
		var lente := StandardMaterial3D.new()
		lente.albedo_color = Color("2f8f86")
		lente.metallic = 0.5
		lente.roughness = 0.08
		hecho = lente
	else:
		var liso := StandardMaterial3D.new()
		liso.albedo_color = Color("b9ad93") if que == "hueso" else Color("8f8a80")
		liso.metallic = 0.0 if que == "hueso" else 0.85
		liso.roughness = 0.55 if que == "hueso" else 0.38
		hecho = liso
	_materiales[clave] = hecho
	return hecho
