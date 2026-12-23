extends RefCounted
# Los árboles, rocas y plantas nuevos en la Costa, el Bosque de Lumen, el Pantano del Velo, las Montañas, el Desierto y las Cumbres. Solo cambia cómo se ven:
# cada uno sigue donde lo puso Trozo.generar, con su mismo número y su mismo choque.
# Los dibujos antiguos se esconden y en su sitio van los nuevos.
# preparar() calcula la vegetación sin tocar la escena (se puede hacer en segundo plano); vestir() la monta.

const Trozo := preload("res://mundo/trozo.gd")
const Vegetacion := preload("res://arte/vegetacion.gd")
const Ruinas := preload("res://arte/ruinas.gd")
# Según la calidad (baja, media, alta): hasta dónde se dibuja el árbol con detalle y las plantas.
const CERCA := [55.0, 90.0, 90.0]  # desde el centro de cada cuarto de trozo
const PLANTAS := [70.0, 110.0, 110.0]
const HIERBA := [70.0, 90.0, 90.0]  # su dibujo la encoge del todo a los 62 m: más allá no hay nada que dibujar

var _terreno
var _torcidos: Array
var _pinos: Array
var _rocas: Array = []
var _piel: StandardMaterial3D
var _plantas: Dictionary
var _algas: Array = []  # dos bultos que brillan de noche
# El Bosque de Lumen: los mismos árboles en verde azulado, más altos y con motas que brillan.
var _torcidos_lumen: Array
var _pinos_lumen: Array
var _brillan: Array = []  # materiales de la flora luminosa
const ALTO_LUMEN := 1.2
var _secos: Array  # los árboles del pantano
var _penascos: Array = []  # tres formas; su base llena el mismo círculo que el choque de la roca
var _erosionadas: Array = []  # las rocas del desierto, comidas por el viento
var _nevada: ShaderMaterial  # la roca de las Cumbres
var _pinos_nieve: Array

# Alrededor de lo que se recoge no crece nada que lo tape (metros).
const HUECO_HIERBA := 0.9
const HUECO_PLANTA := 1.8


func _init(terreno) -> void:
	_terreno = terreno
	var fabrica := Vegetacion.new()
	var arboles := fabrica.crear_arboles(preload("res://arte/planta.gdshader"))
	_torcidos = arboles[0]
	_pinos = arboles[1]
	_plantas = fabrica.crear_plantas(preload("res://arte/planta.gdshader"))
	var lumen := fabrica.crear_arboles(preload("res://arte/planta.gdshader"), Color("2f7a5e"), Color("23604f"), "bark_brown_02")
	_torcidos_lumen = lumen[0]
	_pinos_lumen = lumen[1]
	_plantas["hongo"] = _hongos()
	_plantas["flor"] = _flores()
	var pantano := fabrica.crear_pantano(preload("res://arte/planta.gdshader"))
	_secos = pantano["arboles"]
	for nombre in ["junco", "nenufar", "nenufar_flor"]:
		_plantas[nombre] = pantano[nombre]
	for color in ["7d7bf0", "4fe3c8"]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("26463f")
		mat.emission_enabled = true
		mat.emission = Color(color)
		mat.emission_energy_multiplier = 0.0
		var bulto := SphereMesh.new()
		bulto.radius = 0.045
		bulto.height = 0.09
		bulto.radial_segments = 6
		bulto.rings = 3
		bulto.material = mat
		_algas.append(bulto)
	var fabrica_arboles := fabrica
	_rocas = mallas_de_roca()
	_piel = piel_de_roca()
	_crear_montana()
	_crear_desierto()
	_crear_cumbres()
	_pinos_nieve = fabrica_arboles.crear_arboles(preload("res://arte/planta.gdshader"), Color("8aa6a0"), Color("a9c2c4"))[1]
	fabrica_arboles.free()


static func mallas_de_roca() -> Array:
	var mallas := []
	for id in ["rock_07", "rock_09"]:
		var escena: Node = load("res://arte/modelos/%s/%s.gltf" % [id, id]).instantiate()
		for m in escena.find_children("*", "MeshInstance3D", true, false):
			mallas.append(m.mesh)
		escena.free()
	return mallas


# La forma es la de cada modelo; la piel, la misma roca del suelo, para que la costa sea de una pieza.
static func piel_de_roca() -> StandardMaterial3D:
	var piel := StandardMaterial3D.new()
	piel.albedo_texture = load("res://arte/texturas/rock_face_03/color.jpg")
	piel.albedo_color = Color(0.82, 0.88, 0.92)
	piel.normal_enabled = true
	piel.normal_texture = load("res://arte/texturas/rock_face_03/normal.jpg")
	piel.roughness = 0.9
	piel.uv1_triplanar = true
	piel.uv1_world_triplanar = true
	piel.uv1_scale = Vector3.ONE * 0.35
	return piel


# Peñascos, lajas, cristales y vetas de hierro.
func _crear_montana() -> void:
	var roca: StandardMaterial3D = _piel.duplicate()
	roca.albedo_color = Color(0.72, 0.68, 0.7)
	var aguja := func(alto: float, ancho: float) -> Array:
		return [[-0.4, ancho], [alto * 0.3, ancho * 0.82], [alto * 0.65, ancho * 0.55], [alto, ancho * 0.14]]
	for k in 3:
		var alto: float = [2.9, 2.2, 3.5][k]
		var malla := Ruinas.racimo([[aguja.call(alto, 0.8), 7, Vector3.ZERO, Vector3(0.07 * (k - 1), k, 0.08)],
			[aguja.call(alto * 0.6, 0.5), 6, Vector3(0.45, 0, 0.2), Vector3(0.1, k * 2.0, -0.28)],
			[aguja.call(alto * 0.4, 0.42), 5, Vector3(-0.42, 0, -0.3), Vector3(-0.24, k * 3.0, 0.2)]], 400 + k * 10, 0.09)
		malla.surface_set_material(0, roca)
		_penascos.append(malla)
	var laja := Ruinas.racimo([[[[-0.2, 0.62], [0.07, 0.55], [0.14, 0.3]], 7, Vector3.ZERO, Vector3.ZERO],
		[[[-0.2, 0.4], [0.08, 0.3], [0.2, 0.08]], 5, Vector3(0.5, 0, 0.25), Vector3(0.15, 1.0, -0.2)]], 440, 0.08)
	laja.surface_set_material(0, roca)
	_plantas["laja"] = laja
	var cristal := func(alto: float, ancho: float) -> Array:
		return [[-0.1, ancho * 0.8], [alto * 0.72, ancho], [alto, 0.015]]
	var brillo := _mate(Color("5fc8e0"))
	brillo.roughness = 0.15
	brillo.metallic = 0.3
	brillo.emission_enabled = true
	brillo.emission = Color("4fd8f0")
	brillo.emission_energy_multiplier = 0.6
	var puntas := Ruinas.racimo([[cristal.call(0.95, 0.14), 6, Vector3.ZERO, Vector3(0.06, 0, -0.08)],
		[cristal.call(0.6, 0.1), 6, Vector3(0.18, 0, 0.08), Vector3(0.2, 1.0, -0.5)],
		[cristal.call(0.48, 0.09), 6, Vector3(-0.16, 0, 0.1), Vector3(0.35, 2.0, 0.4)],
		[cristal.call(0.34, 0.07), 6, Vector3(0, 0, -0.18), Vector3(-0.55, 3.0, 0.05)]], 450, 0.01)
	puntas.surface_set_material(0, brillo)
	_plantas["cristal"] = puntas
	var veta := Ruinas.racimo([[[[-0.1, 0.42], [0.2, 0.36], [0.36, 0.14]], 7, Vector3.ZERO, Vector3.ZERO]], 460, 0.07)
	veta.surface_set_material(0, roca)
	var oxido := _mate(Color("b4561f"))
	oxido.metallic = 0.7
	oxido.roughness = 0.45
	var pepitas := Ruinas.racimo([[[[-0.02, 0.1], [0.13, 0.1], [0.2, 0.02]], 5, Vector3(0.16, 0.26, 0.08), Vector3(0.1, 0, -0.5)],
		[[[-0.02, 0.09], [0.12, 0.08], [0.18, 0.02]], 5, Vector3(-0.17, 0.25, 0.06), Vector3(0.2, 1.0, 0.55)],
		[[[-0.02, 0.11], [0.16, 0.09], [0.24, 0.02]], 5, Vector3(0.02, 0.32, -0.12), Vector3(-0.3, 2.0, 0)]], 470, 0.02)
	veta.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pepitas.surface_get_arrays(0))
	veta.surface_set_material(1, oxido)
	_plantas["hierro"] = veta


# Rocas erosionadas, agujas y placas de vidrio, matas secas, vidrio y savia.
func _crear_desierto() -> void:
	var arenisca: StandardMaterial3D = _piel.duplicate()
	arenisca.albedo_texture = load("res://arte/texturas/rock_face_03/color.jpg")
	arenisca.albedo_color = Color(1.35, 0.98, 0.66)
	for k in 3:
		var alto: float = [2.0, 2.7, 1.5][k]
		# A capas, algo más estrechas por la cintura, ladeadas y con dos bloques al pie.
		var malla := Ruinas.racimo([[[[-0.4, 0.98], [alto * 0.16, 0.78], [alto * 0.22, 0.66], [alto * 0.4, 0.6], [alto * 0.46, 0.76], [alto * 0.58, 0.62],
			[alto * 0.72, 0.8], [alto * 0.86, 0.66], [alto, 0.3]], 8, Vector3.ZERO, Vector3(0.07 * (k - 1), k, 0.09)],
			[[[-0.3, 0.55], [alto * 0.28, 0.44], [alto * 0.45, 0.16]], 6, Vector3(0.55, 0, 0.3), Vector3(0.14, k * 2.0, -0.24)],
			[[[-0.3, 0.45], [alto * 0.16, 0.36], [alto * 0.22, 0.2]], 5, Vector3(-0.5, 0, -0.35), Vector3(-0.2, k * 3.0, 0.15)]], 500 + k * 10, 0.17)
		malla.surface_set_material(0, arenisca)
		_erosionadas.append(malla)

	var vidrio := _mate(Color("7fd8c8"))
	vidrio.metallic = 0.75
	vidrio.roughness = 0.08
	vidrio.emission_enabled = true
	vidrio.emission = Color("2a8a80")
	vidrio.emission_energy_multiplier = 0.25
	var filo := func(alto: float, ancho: float) -> Array:
		return [[-0.1, ancho], [alto * 0.55, ancho * 0.6], [alto, 0.008]]
	var agujas := Ruinas.racimo([[filo.call(0.62, 0.09), 4, Vector3.ZERO, Vector3(0.12, 0, -0.15)],
		[filo.call(0.4, 0.07), 3, Vector3(0.16, 0, 0.1), Vector3(0.3, 1.0, -0.6)],
		[filo.call(0.28, 0.06), 4, Vector3(-0.15, 0, -0.06), Vector3(-0.2, 2.0, 0.55)]], 530, 0.012)
	agujas.surface_set_material(0, vidrio)
	_plantas["agujas"] = agujas
	var placa := Ruinas.racimo([[[[-0.1, 0.7], [0.03, 0.66]], 7, Vector3.ZERO, Vector3(0.09, 0, -0.06)],
		[[[-0.1, 0.34], [0.05, 0.3]], 5, Vector3(0.75, 0, 0.3), Vector3(-0.1, 1.0, 0.14)]], 540, 0.14)
	placa.surface_set_material(0, vidrio)
	_plantas["placa"] = placa

	var piezas := Ruinas.racimo([[filo.call(0.75, 0.16), 4, Vector3.ZERO, Vector3(0.1, 0, -0.35)],
		[filo.call(0.45, 0.11), 4, Vector3(0.22, 0, 0.05), Vector3(0.2, 1.0, -0.75)],
		[filo.call(0.36, 0.1), 3, Vector3(-0.2, 0, 0.1), Vector3(0.45, 2.0, 0.6)]], 550, 0.015)
	var claro: StandardMaterial3D = vidrio.duplicate()
	claro.emission = Color("7ff0d8")
	claro.emission_energy_multiplier = 0.7  # el que se recoge brilla más que el adorno
	piezas.surface_set_material(0, claro)
	_plantas["vidrio"] = piezas

	var ambar := _mate(Color("e8921c"))
	ambar.roughness = 0.1
	ambar.metallic = 0.25
	ambar.emission_enabled = true
	ambar.emission = Color("c86a08")
	ambar.emission_energy_multiplier = 0.9
	var gota := func(ancho: float) -> Array:
		return [[-0.08, ancho * 0.9], [ancho * 0.55, ancho], [ancho * 1.15, ancho * 0.62], [ancho * 1.5, ancho * 0.12]]
	var savia := Ruinas.racimo([[gota.call(0.2), 9, Vector3.ZERO, Vector3.ZERO], [gota.call(0.12), 8, Vector3(0.24, 0, 0.08), Vector3(0.1, 1.0, -0.3)],
		[gota.call(0.09), 7, Vector3(-0.17, 0, 0.15), Vector3(0.3, 2.0, 0.3)]], 560, 0.012)
	savia.surface_set_material(0, ambar)
	_plantas["savia"] = savia

	var ramas: Array = []
	for i in 11:
		var a := i * 2.4
		var abre := 0.25 + (i % 4) * 0.22
		ramas.append([[[0.0, 0.018], [0.3 + (i % 3) * 0.12, 0.012], [0.45 + (i % 3) * 0.16, 0.002]], 3,
			Vector3(cos(a) * 0.05, -0.02, sin(a) * 0.05), Vector3(sin(a) * abre, 0, -cos(a) * abre)])
	var seca := Ruinas.racimo(ramas, 570, 0.002)
	seca.surface_set_material(0, _mate(Color("8a6a44")))
	_plantas["seca"] = seca


# Rocas y lajas nevadas, carámbanos, montones de nieve, hielo eterno y aleación tejedora.
func _crear_cumbres() -> void:
	_nevada = ShaderMaterial.new()
	_nevada.shader = preload("res://arte/nevado.gdshader")
	_nevada.set_shader_parameter("roca", load("res://arte/texturas/rock_face_03/color.jpg"))
	var laja: ArrayMesh = _plantas["laja"].duplicate()
	laja.surface_set_material(0, _nevada)
	_plantas["nevada"] = laja

	var nieve := _mate(Color("dce6f4"))
	nieve.roughness = 0.6
	var monton := Ruinas.racimo([[[[-0.25, 1.0], [0.02, 0.85], [0.16, 0.5], [0.22, 0.1]], 10, Vector3.ZERO, Vector3.ZERO],
		[[[-0.2, 0.6], [0.04, 0.45], [0.11, 0.08]], 8, Vector3(0.75, 0, 0.3), Vector3.ZERO]], 600, 0.09)
	monton.surface_set_material(0, nieve)
	_plantas["monton"] = monton

	var hielo := _mate(Color("a8d8f4"))
	hielo.metallic = 0.35
	hielo.roughness = 0.06
	hielo.emission_enabled = true
	hielo.emission = Color("3a78a8")
	hielo.emission_energy_multiplier = 0.2
	var filo := func(alto: float, ancho: float) -> Array:
		return [[-0.1, ancho], [alto * 0.45, ancho * 0.62], [alto, 0.008]]
	var carambanos := Ruinas.racimo([[filo.call(0.7, 0.1), 6, Vector3.ZERO, Vector3(0.05, 0, -0.1)],
		[filo.call(0.42, 0.07), 5, Vector3(0.17, 0, 0.07), Vector3(0.2, 1.0, -0.4)],
		[filo.call(0.3, 0.06), 5, Vector3(-0.15, 0, 0.05), Vector3(-0.2, 2.0, 0.45)]], 610, 0.008)
	carambanos.surface_set_material(0, hielo)
	_plantas["carambano"] = carambanos
	var bloque := Ruinas.racimo([[[[-0.1, 0.22], [0.55, 0.2], [0.88, 0.02]], 5, Vector3.ZERO, Vector3(0.08, 0, -0.1)],
		[[[-0.1, 0.17], [0.34, 0.14], [0.55, 0.02]], 5, Vector3(0.24, 0, 0.1), Vector3(0.25, 1.0, -0.55)],
		[[[-0.1, 0.19], [0.2, 0.16], [0.4, 0.03]], 6, Vector3(-0.22, 0, 0.06), Vector3(0.1, 2.0, 0.4)]], 620, 0.02)
	var claro: StandardMaterial3D = hielo.duplicate()
	claro.emission = Color("7fd8ff")
	claro.emission_energy_multiplier = 0.8  # el que se recoge brilla
	bloque.surface_set_material(0, claro)
	_plantas["hielo"] = bloque

	var metal := _mate(Color("9a78c8"))
	metal.metallic = 0.85
	metal.roughness = 0.28
	metal.emission_enabled = true
	metal.emission = Color("7a4ad0")
	metal.emission_energy_multiplier = 0.5
	var chapa := func(ancho: float, alto: float) -> Array:
		return [[0.0, ancho], [alto, ancho * 0.85]]
	var aleacion := Ruinas.racimo([[chapa.call(0.34, 0.07), 6, Vector3(0, 0.02, 0), Vector3(0.12, 0, 0.18)],
		[chapa.call(0.24, 0.06), 6, Vector3(0.08, 0.14, 0), Vector3(-0.5, 1.0, -0.35)],
		[chapa.call(0.18, 0.05), 3, Vector3(-0.12, 0.2, 0.05), Vector3(0.9, 2.0, 0.3)]], 630, 0.01)
	aleacion.surface_set_material(0, metal)
	_plantas["aleacion"] = aleacion


# Un grupo de setas altas con el sombrero encendido.
func _hongos() -> ArrayMesh:
	var pies := SurfaceTool.new()
	var sombreros := SurfaceTool.new()
	var pie := CylinderMesh.new()
	pie.top_radius = 0.6
	pie.bottom_radius = 1.0
	pie.height = 1.0
	pie.radial_segments = 6
	pie.rings = 1
	var domo := SphereMesh.new()
	domo.radius = 1.0
	domo.height = 1.0
	domo.is_hemisphere = true
	domo.radial_segments = 9
	domo.rings = 4
	for s in [[Vector2(0, 0), 0.75, 0.24], [Vector2(0.27, 0.1), 0.45, 0.15], [Vector2(-0.16, 0.24), 0.3, 0.11]]:
		var p := Vector3(s[0].x, 0, s[0].y)
		var alto: float = s[1]
		var ancho: float = s[2]
		pies.append_from(pie, 0, Transform3D(Basis.from_scale(Vector3(ancho * 0.2, alto, ancho * 0.2)), p + Vector3(0, alto / 2.0, 0)))
		sombreros.append_from(domo, 0, Transform3D(Basis.from_scale(Vector3(ancho, ancho * 0.9, ancho)), p + Vector3(0, alto - 0.02, 0)))
	var malla := pies.commit()
	malla.surface_set_material(0, _mate(Color("9aa89c")))
	sombreros.commit(malla)
	malla.surface_set_material(1, _luz(Color("7a5cf0")))
	return malla


# Tallos curvados con una gota de luz turquesa en la punta.
func _flores() -> ArrayMesh:
	var tallos := SurfaceTool.new()
	var gotas := SurfaceTool.new()
	var tallo := CylinderMesh.new()
	tallo.top_radius = 0.008
	tallo.bottom_radius = 0.018
	tallo.height = 1.0
	tallo.radial_segments = 4
	tallo.rings = 1
	var gota := SphereMesh.new()
	gota.radius = 0.055
	gota.height = 0.13
	gota.radial_segments = 6
	gota.rings = 3
	for k in 5:
		var giro := k * TAU / 5.0 + 0.4
		var alto := 0.4 + (k % 3) * 0.17
		var base := Basis(Vector3(cos(giro), 0, sin(giro)), 0.35)
		tallos.append_from(tallo, 0, Transform3D(base * Basis.from_scale(Vector3(1, alto, 1)), base.y * alto / 2.0))
		gotas.append_from(gota, 0, Transform3D(Basis.IDENTITY, base.y * alto))
	var malla := tallos.commit()
	malla.surface_set_material(0, _mate(Color("2f6b52")))
	gotas.commit(malla)
	malla.surface_set_material(1, _luz(Color("35e0c0")))
	return malla


func _mate(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	return m


func _luz(color: Color) -> StandardMaterial3D:
	var m := _mate(color.darkened(0.35))
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.35
	_brillan.append(m)
	return m


func vestible(x: float, z: float) -> bool:
	return not (_terreno.en_pantano(x, z) or _terreno.en_desierto(x, z) or _terreno.en_montana(x, z) or _terreno.en_cumbres(x, z))


func en_costa(x: float, z: float) -> bool:
	return z > Trozo.LUMEN_Z and vestible(x, z)


func en_lumen(x: float, z: float) -> bool:
	return z <= Trozo.LUMEN_Z and vestible(x, z)


# 0 de día, 1 de noche.
func encender(cuanto: float) -> void:
	for bulto in _algas:
		bulto.material.emission_energy_multiplier = 2.6 * cuanto
	for m in _brillan:
		m.emission_energy_multiplier = lerpf(0.35, 2.8, cuanto)
	for arboles in [_torcidos_lumen, _pinos_lumen]:
		arboles[0][0].surface_get_material(1).set_shader_parameter("brillo", 1.4 * cuanto)


# Dónde va cada planta decorativa de un trozo: nombre -> números para un MultiMesh (respecto al centro del trozo).
func preparar(d: Dictionary) -> Dictionary:
	var ox: int = d["cx"] * Trozo.N
	var oz: int = d["cz"] * Trozo.N
	var alturas: PackedFloat32Array = d["alturas"]
	var recs: PackedFloat32Array = d["rec"]
	var azar := RandomNumberGenerator.new()
	azar.seed = hash(Vector3i(_terreno.semilla, d["cx"], d["cz"]))
	var listas := {"helecho": PackedFloat32Array(), "arbusto": PackedFloat32Array(), "hongo": PackedFloat32Array(), "flor": PackedFloat32Array(),
		"junco": PackedFloat32Array(), "nenufar": PackedFloat32Array(), "nenufar_flor": PackedFloat32Array(), "laja": PackedFloat32Array(),
		"agujas": PackedFloat32Array(), "placa": PackedFloat32Array(), "seca": PackedFloat32Array(),
		"monton": PackedFloat32Array(), "carambano": PackedFloat32Array(), "nevada": PackedFloat32Array()}

	for i in 12:
		listas["mata%d#%d" % [i / 4, i % 4]] = PackedFloat32Array()
	var cosas := {}  # casilla de 2 m -> posiciones de lo recogible
	for k in recs.size() / Trozo.PASO:
		var b := k * Trozo.PASO
		if int(recs[b]) != Trozo.T_ARBOL and int(recs[b]) != Trozo.T_ROCA:
			var p := Vector2(recs[b + 1] - ox, recs[b + 3] - oz)
			var casilla := Vector2i((p / 2.0).floor())
			if not cosas.has(casilla):
				cosas[casilla] = []
			cosas[casilla].append(p)

	# Hierba: alrededor de cada mata que ya ponía el juego, unas cuantas más.
	var antes: PackedFloat32Array = d["hierba"]
	for i in int(d["n_hierba"]):
		var origen := Vector2(antes[i * 16 + 3], antes[i * 16 + 11])
		if _terreno.en_cumbres(ox + origen.x, oz + origen.y):
			continue
		var velo: bool = _terreno.en_pantano(ox + origen.x, oz + origen.y)
		var monte: bool = _terreno.en_montana(ox + origen.x, oz + origen.y)
		for j in (3 if velo or monte else (14 if en_lumen(ox + origen.x, oz + origen.y) else 8)):
			var p := origen + Vector2(azar.randfn(0.0, 1.4), azar.randfn(0.0, 1.4))
			var h := _suelo(alturas, p)
			if h < (0.15 if velo else 0.95) or not _libre(p, ox, oz, cosas, HUECO_HIERBA):
				continue
			if monte and h > 17.0:  # arriba ya no crece nada
				continue
			var clase := 2 if velo or monte or h < 1.75 else azar.randi() % 2
			_planta(listas["mata%d#%d" % [clase, _cuarto(p.x, p.y)]], p, h, azar.randf() * TAU, azar.randf_range(0.7, 1.3))

	# Helechos y arbustos al pie de los árboles.
	for k in recs.size() / Trozo.PASO:
		var b := k * Trozo.PASO
		if int(recs[b]) != Trozo.T_ARBOL:
			continue
		var bosque := en_lumen(recs[b + 1], recs[b + 3])
		var velo: bool = _terreno.en_pantano(recs[b + 1], recs[b + 3])
		for j in (azar.randi_range(2, 5) if bosque else azar.randi_range(0, 2)):
			var p := Vector2(recs[b + 1] - ox + azar.randf_range(-3.0, 3.0), recs[b + 3] - oz + azar.randf_range(-3.0, 3.0))
			var h := _suelo(alturas, p)
			if h > (0.3 if velo else 1.8) and _libre(p, ox, oz, cosas, HUECO_PLANTA):
				_planta(listas["helecho" if velo or azar.randf() < 0.65 else "arbusto"], p, h, azar.randf() * TAU, azar.randf_range(0.6, 1.2))
		if velo and azar.randf() < 0.4:  # setas pálidas al pie de los árboles del pantano
			var p := Vector2(recs[b + 1] - ox, recs[b + 3] - oz) + Vector2.from_angle(azar.randf() * TAU) * azar.randf_range(0.5, 1.2)
			var h := _suelo(alturas, p)
			if h > 0.1 and _libre(p, ox, oz, cosas, HUECO_PLANTA):
				_planta(listas["hongo"], p, h, azar.randf() * TAU, azar.randf_range(0.35, 0.7))
		if bosque and azar.randf() < 0.45:
			var p := Vector2(recs[b + 1] - ox, recs[b + 3] - oz) + Vector2.from_angle(azar.randf() * TAU) * azar.randf_range(0.8, 2.0)
			var h := _suelo(alturas, p)
			if h > 1.8 and _libre(p, ox, oz, cosas, HUECO_PLANTA):
				_planta(listas["hongo" if azar.randf() < 0.55 else "flor"], p, h, azar.randf() * TAU, azar.randf_range(0.6, 1.3))

	# Las luces que ya ponía el juego en el bosque toman forma de flores y setas.
	var luces: PackedFloat32Array = d["lumen"]
	for i in int(d["n_lumen"]):
		var p := Vector2(luces[i * 16 + 3], luces[i * 16 + 11])
		if not _terreno.en_cumbres(ox + p.x, oz + p.y) and _libre(p, ox, oz, cosas, HUECO_HIERBA):
			_planta(listas["flor" if azar.randf() < 0.65 else "hongo"], p, _suelo(alturas, p), azar.randf() * TAU, luces[i * 16])

	var algas := []

	# Lajas de roca asomando del suelo de la montaña: bajas, se pisan sin más.
	for i in 90:
		var p := Vector2(azar.randf() * Trozo.N, azar.randf() * Trozo.N)
		if _terreno.en_montana(ox + p.x, oz + p.y) and _libre(p, ox, oz, cosas, HUECO_PLANTA):
			_planta(listas["laja"], p, _suelo(alturas, p), azar.randf() * TAU, azar.randf_range(0.4, 1.5))

	# El desierto no tiene hierba del juego: matas secas, agujas de vidrio y placas a ras de arena.
	var medio := Vector2(ox + Trozo.N / 2.0, oz + Trozo.N / 2.0)
	if medio.distance_to(Vector2(_terreno.desierto.x, _terreno.desierto.y)) < _terreno.desierto.z + Trozo.N:
		for adorno in [["seca", 70, 0.7, 1.5], ["agujas", 30, 0.6, 1.4], ["placa", 14, 0.6, 1.8]]:
			for i in adorno[1]:
				var p := Vector2(azar.randf() * Trozo.N, azar.randf() * Trozo.N)
				var h := _suelo(alturas, p)
				if h > 0.5 and _terreno.en_desierto(ox + p.x, oz + p.y) and _libre(p, ox, oz, cosas, HUECO_PLANTA):
					_planta(listas[adorno[0]], p, h, azar.randf() * TAU, azar.randf_range(adorno[2], adorno[3]))

	# Las Cumbres: montones de nieve, rocas nevadas asomando y carámbanos.
	if medio.distance_to(Vector2(_terreno.cumbres.x, _terreno.cumbres.y)) < _terreno.cumbres.z + Trozo.N:
		for adorno in [["monton", 45, 0.5, 2.2], ["nevada", 45, 0.5, 1.6], ["carambano", 22, 0.6, 1.3]]:
			for i in adorno[1]:
				var p := Vector2(azar.randf() * Trozo.N, azar.randf() * Trozo.N)
				var h := _suelo(alturas, p)
				if h > 8.0 and _terreno.en_cumbres(ox + p.x, oz + p.y) and _libre(p, ox, oz, cosas, HUECO_PLANTA):
					_planta(listas[adorno[0]], p, h, azar.randf() * TAU, azar.randf_range(adorno[2], adorno[3]))

	# Los juncos del juego, con forma de espadaña.
	var juncos: PackedFloat32Array = d["junco"]
	for i in int(d["n_junco"]):
		var p := Vector2(juncos[i * 16 + 3], juncos[i * 16 + 11])
		if _libre(p, ox, oz, cosas, HUECO_HIERBA):
			_planta(listas["junco"], p, juncos[i * 16 + 7], azar.randf() * TAU, azar.randf_range(0.8, 1.25))

	# Nenúfares en el agua del pantano.
	var centro := Vector2(ox + Trozo.N / 2.0, oz + Trozo.N / 2.0)
	if centro.distance_to(Vector2(_terreno.pantano.x, _terreno.pantano.y)) < _terreno.pantano.z + Trozo.N:
		for i in 500:
			var p := Vector2(azar.randf() * Trozo.N, azar.randf() * Trozo.N)
			var h := _suelo(alturas, p)
			if h < -0.12 and h > -1.3 and _terreno.en_pantano(ox + p.x, oz + p.y):
				_planta(listas["nenufar_flor" if azar.randf() < 0.18 else "nenufar"], p, 0.04, azar.randf() * TAU, azar.randf_range(0.6, 1.3))

	# Fuegos fatuos: de noche flotan luces turquesas sobre el barro y el agua.
	for i in 24:
		var p := Vector2(azar.randf() * Trozo.N, azar.randf() * Trozo.N)
		if _terreno.en_pantano(ox + p.x, oz + p.y):
			var t := Transform3D(Basis.from_scale(Vector3.ONE * azar.randf_range(0.6, 1.2)),
				Vector3(p.x - Trozo.N / 2.0, maxf(_suelo(alturas, p), 0.0) + azar.randf_range(0.4, 1.8), p.y - Trozo.N / 2.0))
			algas.append([-1, 1, t])

	# Algas luminosas al pie de las rocas de la orilla: cada una es de su roca y se va con ella.
	for k in recs.size() / Trozo.PASO:
		var b := k * Trozo.PASO
		if int(recs[b]) != Trozo.T_ROCA or recs[b + 2] > 0.9 or not en_costa(recs[b + 1], recs[b + 3]):
			continue
		for j in azar.randi_range(4, 12):
			var ang := azar.randf() * TAU
			var p := Vector2(recs[b + 1] - ox, recs[b + 3] - oz) + Vector2.from_angle(ang) * recs[b + 4] * azar.randf_range(0.8, 1.15)
			var t := Transform3D(Basis(Vector3.UP, ang).scaled(Vector3(1, 0.35, 1) * azar.randf_range(0.5, 1.4)),
				Vector3(p.x - Trozo.N / 2.0, _suelo(alturas, p) + 0.02, p.y - Trozo.N / 2.0))
			algas.append([k, azar.randi() % 2, t])
	return {"plantas": listas, "algas": algas}


# Altura del suelo en un punto del trozo, sacada de su rejilla (mucho más rápido que volver a calcularla).
func _suelo(alturas: PackedFloat32Array, p: Vector2) -> float:
	var x := clampf(p.x, 0.0, Trozo.N - 0.001)
	var z := clampf(p.y, 0.0, Trozo.N - 0.001)
	var i := int(x)
	var j := int(z)
	var a := j * Trozo.V + i
	return lerpf(lerpf(alturas[a], alturas[a + 1], x - i), lerpf(alturas[a + Trozo.V], alturas[a + Trozo.V + 1], x - i), z - j)


func _libre(p: Vector2, ox: int, oz: int, cosas: Dictionary, hueco: float) -> bool:
	if p.x < 0.0 or p.y < 0.0 or p.x >= Trozo.N or p.y >= Trozo.N:
		return false
	var x := ox + p.x
	var z := oz + p.y
	if _terreno.en_claro(x, z):
		return false
	for c in _terreno.despejes:
		if Vector2(x - c.x, z - c.y).length() < c.z:
			return false
	var casilla := Vector2i((p / 2.0).floor())
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for q in cosas.get(casilla + Vector2i(dx, dz), []):
				if p.distance_squared_to(q) < hueco * hueco:
					return false
	return true


func _planta(lista: PackedFloat32Array, p: Vector2, h: float, giro: float, escala: float) -> void:
	var c := cos(giro) * escala
	var s := sin(giro) * escala
	lista.append_array([c, 0.0, s, p.x - Trozo.N / 2.0, 0.0, escala, 0.0, h, -s, 0.0, c, p.y - Trozo.N / 2.0])


func vestir(trozo, d: Dictionary) -> void:
	var recs: PackedFloat32Array = trozo.recolectables
	var medio := Vector3(Trozo.N / 2.0, 0.0, Trozo.N / 2.0)
	var nulo := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var primera: int = posmod(trozo.cx + trozo.cz, 4)  # dos formas de cada árbol por trozo, distintas entre vecinos
	var grupos := {}  # clave -> {"malla", "lista": [[k, transformada]]}
	for k in recs.size() / Trozo.PASO:
		var b := k * Trozo.PASO
		var tipo := int(recs[b])
		if tipo not in [Trozo.T_ARBOL, Trozo.T_ROCA, Trozo.T_FIBRA, Trozo.T_CRISTAL, Trozo.T_HIERRO, Trozo.T_VIDRIO, Trozo.T_SAVIA, Trozo.T_HIELO, Trozo.T_ALEACION]:
			continue
		var p := Vector3(recs[b + 1], recs[b + 2], recs[b + 3])
		var velo: bool = _terreno.en_pantano(p.x, p.z)
		var monte: bool = _terreno.en_montana(p.x, p.z)
		var mineral := tipo in [Trozo.T_CRISTAL, Trozo.T_HIERRO, Trozo.T_VIDRIO, Trozo.T_SAVIA, Trozo.T_HIELO, Trozo.T_ALEACION]
		var nieve: bool = _terreno.en_cumbres(p.x, p.z)
		var dunas: bool = _terreno.en_desierto(p.x, p.z)
		if not (vestible(p.x, p.z) or velo or monte or mineral or dunas or nieve):
			continue
		var bosque := p.z <= Trozo.LUMEN_Z
		var s := recs[b + 4]
		var i1 := int(recs[b + 5])
		# El sorteo sale de la posición: igual en cada carga y en el ordenador de cada jugador.
		var sorteo := posmod(int(p.x * 31.0) + int(p.z * 17.0), 628)
		var local: Vector3 = p - trozo.position - medio
		if mineral:
			var nombre: String = {Trozo.T_CRISTAL: "cristal", Trozo.T_HIERRO: "hierro", Trozo.T_VIDRIO: "vidrio", Trozo.T_SAVIA: "savia", Trozo.T_HIELO: "hielo", Trozo.T_ALEACION: "aleacion"}[tipo]
			trozo.multis[nombre].set_instance_transform(i1, nulo)
			_apuntar(grupos, nombre, _plantas[nombre], k, Transform3D(Basis(Vector3.UP, sorteo / 100.0), local))
		elif tipo == Trozo.T_FIBRA:
			trozo.multis["fibra"].set_instance_transform(i1, nulo)
			_apuntar(grupos, "fibra", _plantas["fibra"], k, Transform3D(Basis(Vector3.UP, sorteo / 100.0), local))
		elif tipo == Trozo.T_ARBOL:
			var pino := int(recs[b + 8]) == 0
			trozo.multis["tronco"].set_instance_transform(i1, nulo)
			trozo.multis["cono" if pino else "copa"].set_instance_transform(int(recs[b + 6]), nulo)
			var forma := (primera + 2 * (sorteo % 2)) % 4
			if velo:  # los de cono quedan secos y los redondos, con musgo
				forma = (0 if pino else 2) + sorteo % 2
				var girado := Transform3D(Basis(Vector3.UP, sorteo / 100.0).scaled(Vector3.ONE * s), local - Vector3(0, 0.1, 0))
				for lejos in 2:
					_apuntar(grupos, "seco%d_%d" % [forma, lejos], _secos[forma][lejos], k, girado)
				continue
			if nieve:  # pinos escarchados
				var girado := Transform3D(Basis(Vector3.UP, sorteo / 100.0).scaled(Vector3.ONE * s), local - Vector3(0, 0.1, 0))
				for lejos in 2:
					_apuntar(grupos, "nieve%d_%d" % [forma, lejos], _pinos_nieve[forma][lejos], k, girado)
				continue
			if monte:  # arriba solo aguantan los pinos
				var girado := Transform3D(Basis(Vector3.UP, sorteo / 100.0).scaled(Vector3.ONE * s), local - Vector3(0, 0.1, 0))
				for lejos in 2:
					_apuntar(grupos, "pino%d_%d" % [forma, lejos], _pinos[forma][lejos], k, girado)
				continue
			# El torcido siempre se inclina tierra adentro; el pino puede girar entero.
			var giro := sorteo / 100.0 if pino or bosque else sorteo / 628.0 - 0.5
			var t := Transform3D(Basis(Vector3.UP, giro).scaled(Vector3.ONE * s * (ALTO_LUMEN if bosque else 1.0)), local - Vector3(0, 0.1, 0))
			var formas: Array = (_pinos_lumen if pino else _torcidos_lumen) if bosque else (_pinos if pino else _torcidos)
			for lejos in 2:
				_apuntar(grupos, "%s%s%d_%d" % ["lumen" if bosque else "", "pino" if pino else "torcido", forma, lejos], formas[forma][lejos], k, t)
		elif nieve:
			trozo.multis["roca"].set_instance_transform(i1, nulo)
			var n := sorteo % _penascos.size()
			var t := Transform3D(Basis(Vector3.UP, sorteo / 100.0).scaled(Vector3.ONE * s * 0.95), local)
			_apuntar(grupos, "penascon%d" % n, _penascos[n], k, t)
		elif dunas:
			trozo.multis["roca"].set_instance_transform(i1, nulo)
			var n := sorteo % _erosionadas.size()
			var t := Transform3D(Basis(Vector3.UP, sorteo / 100.0).scaled(Vector3.ONE * s * 0.95), local)
			_apuntar(grupos, "penascod%d" % n, _erosionadas[n], k, t)
		elif monte:
			trozo.multis["roca"].set_instance_transform(i1, nulo)
			var n := sorteo % _penascos.size()
			var t := Transform3D(Basis(Vector3.UP, sorteo / 100.0).scaled(Vector3.ONE * s * 0.95), local)
			_apuntar(grupos, "penasco%d" % n, _penascos[n], k, t)
		else:
			trozo.multis["roca"].set_instance_transform(i1, nulo)
			var n := sorteo % _rocas.size()
			var caja: AABB = _rocas[n].get_aabb()
			var ancho := 1.9 * s / maxf(caja.size.x, caja.size.z)  # el mismo ancho que su choque
			var medidas := Vector3(ancho, ancho * 1.4, ancho)
			var base := Basis(Vector3.UP, sorteo / 100.0) * Basis.from_scale(medidas)
			var t := Transform3D(base, local - Vector3(0, (caja.position.y + caja.size.y * 0.25) * medidas.y, 0))
			_apuntar(grupos, "roca%d" % n, _rocas[n], k, t)

	# Las luces y la hierba antiguas dejan su sitio a las nuevas.
	var luces: PackedFloat32Array = d["lumen"]
	for i in int(d["n_lumen"]):
		var donde := Vector2(trozo.position.x + luces[i * 16 + 3], trozo.position.z + luces[i * 16 + 11])
		if vestible(donde.x, donde.y) or _terreno.en_montana(donde.x, donde.y) or _terreno.en_cumbres(donde.x, donde.y):
			trozo.multis["lumen"].set_instance_transform(i, nulo)
	var antes: PackedFloat32Array = d["hierba"]
	for i in int(d["n_hierba"]):
		var x: float = trozo.position.x + antes[i * 16 + 3]
		var z: float = trozo.position.z + antes[i * 16 + 11]
		if vestible(x, z) or _terreno.en_pantano(x, z) or _terreno.en_montana(x, z) or _terreno.en_cumbres(x, z):
			trozo.multis["hierba"].set_instance_transform(i, nulo)
	if trozo.multis["junco"] != null:
		trozo.multis["junco"].visible_instance_count = 0

	var verde: Dictionary = d["verde"] if d.has("verde") else preparar(d)
	for alga in verde["algas"]:
		_apuntar(grupos, "alga%d" % alga[1], _algas[alga[1]], alga[0], alga[2])
	var listas: Dictionary = verde["plantas"]
	for nombre in listas:
		var buf: PackedFloat32Array = listas[nombre]
		if buf.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _plantas["matas"][int(nombre[4])] if nombre.begins_with("mata") else _plantas[nombre]
		mm.instance_count = buf.size() / 12
		mm.buffer = buf
		var nodo := MultiMeshInstance3D.new()
		nodo.multimesh = mm
		nodo.position = medio
		nodo.set_meta("clase", "juncos" if nombre == "junco" else "hierba" if nombre.begins_with("mata") else "planta")
		if nombre != "arbusto":
			nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trozo.add_child(nodo)

	for clave in grupos:
		var grupo: Dictionary = grupos[clave]
		clave = clave.get_slice("#", 0)
		var lista: Array = grupo["lista"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = grupo["malla"]
		mm.instance_count = lista.size()
		for i in lista.size():
			mm.set_instance_transform(i, lista[i][1])
			if lista[i][0] < 0:
				continue
			if not trozo.nuevos.has(lista[i][0]):
				trozo.nuevos[lista[i][0]] = []
			trozo.nuevos[lista[i][0]].append([mm, i])
		var nodo := MultiMeshInstance3D.new()
		nodo.multimesh = mm
		nodo.position = medio
		if clave.begins_with("alga") or clave in ["fibra", "cristal", "hierro", "vidrio", "savia", "hielo", "aleacion"]:
			nodo.visibility_range_end = 110.0  # la fibra se recoge: se ve igual en todas las calidades
			nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif clave.begins_with("roca"):
			nodo.material_override = _piel
			nodo.lod_bias = 0.5
		elif clave.begins_with("penasco"):
			if clave.begins_with("penascon"):  # sólidas: se ven siempre, de cerca y de lejos
				nodo.material_override = _nevada
		elif clave.ends_with("_0"):
			nodo.set_meta("clase", "cerca")
		else:
			nodo.set_meta("clase", "lejos")
			nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trozo.add_child(nodo)
	ajustar(trozo)


# Aplica la calidad elegida a un trozo ya montado.
func ajustar(trozo) -> void:
	for nodo in trozo.get_children():
		match nodo.get_meta("clase", ""):
			"cerca":
				nodo.visibility_range_end = CERCA[Ajustes.calidad]
			"lejos":
				nodo.visibility_range_begin = CERCA[Ajustes.calidad]
			"planta":
				nodo.visibility_range_end = PLANTAS[Ajustes.calidad]
			"hierba", "juncos":
				nodo.visibility_range_end = (HIERBA if nodo.get_meta("clase") == "hierba" else PLANTAS)[Ajustes.calidad]
				# En baja, la mitad de matas (son solo adorno).
				nodo.multimesh.visible_instance_count = nodo.multimesh.instance_count / 2 if Ajustes.calidad == 0 else -1


# En qué cuarto del trozo (de 32 m) está un punto, contado desde su esquina.
static func _cuarto(x: float, z: float) -> int:
	return int(x >= Trozo.N / 2.0) + 2 * int(z >= Trozo.N / 2.0)


# Árboles y rocas van por cuartos de trozo: así solo llevan detalle, y sombra, los que están cerca de verdad.
func _apuntar(grupos: Dictionary, clave: String, malla: Mesh, k: int, t: Transform3D) -> void:
	if clave[-1] in "0123456789" and not clave.begins_with("alga"):
		clave += "#%d" % _cuarto(t.origin.x + Trozo.N / 2.0, t.origin.z + Trozo.N / 2.0)
	if not grupos.has(clave):
		grupos[clave] = {"malla": malla, "lista": []}
	grupos[clave]["lista"].append([k, t])
