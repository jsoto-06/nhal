extends RefCounted
# El aspecto de lo pequeño que se recoge: la mata de bayas y el montoncito de piedras.
# El color de cada una lo pone Trozo en la instancia; aquí solo cambia la forma y el detalle.

const BAYAS := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 tinte;

void vertex() {
	tinte = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	bool fruto = UV.x > 0.5;
	ALBEDO = fruto ? tinte * 1.3 : mix(vec3(0.03, 0.09, 0.02), vec3(0.09, 0.22, 0.04), UV.y);
	ROUGHNESS = fruto ? 0.25 : 0.8;
}
"""

const PIEDRAS := """
shader_type spatial;
varying vec3 tinte;
varying vec3 punto;

float azar(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	punto = VERTEX;
	tinte = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	// Motas y vetas, para que no parezca plástico liso.
	ALBEDO = tinte * (0.65 + 0.25 * azar(punto * 14.0) + 0.3 * azar(punto * 45.0));
	ROUGHNESS = 0.95;
}
"""


# Una mata baja de hojas con racimos de bayas por encima. El origen queda 25 cm sobre el suelo.
static func bayas() -> ArrayMesh:
	var azar := RandomNumberGenerator.new()
	azar.seed = 7
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 90:  # hojas: un rombo cada una, repartidas en una cúpula
		var dir := Vector3(azar.randf_range(-1, 1), azar.randf_range(0.0, 1.0), azar.randf_range(-1, 1)).normalized()
		var centro := Vector3(0, -0.2, 0) + dir * Vector3(0.34, 0.36, 0.34) * azar.randf_range(0.6, 1.0)
		var largo := dir.cross(Vector3(azar.randf_range(-1, 1), 0.3, azar.randf_range(-1, 1))).normalized() * 0.11
		var ancho := dir.cross(largo).normalized() * 0.055
		var tono := azar.randf()
		for v in [centro - largo, centro + ancho, centro + largo, centro - largo, centro + largo, centro - ancho]:
			s.set_uv(Vector2(0.0, tono))
			s.set_normal(dir)
			s.add_vertex(v)
	for racimo in 9:
		var ang := racimo * 2.4
		var alto := 0.05 + 0.13 * azar.randf()
		var lejos := 0.34 * sqrt(maxf(0.0, 1.0 - pow((alto + 0.2) / 0.38, 2.0))) + 0.03
		var sitio := Vector3(cos(ang) * lejos, alto, sin(ang) * lejos)
		for i in 3:
			_bola(s, sitio + Vector3(azar.randf_range(-0.05, 0.05), azar.randf_range(-0.04, 0.03), azar.randf_range(-0.05, 0.05)), Vector3.ONE * 0.042, 0.0, azar, 1.0)
	return _con_detalles(s)


# Tres piedras de cantos irregulares. El origen queda unos 8 cm sobre el suelo.
static func piedras() -> ArrayMesh:
	var azar := RandomNumberGenerator.new()
	azar.seed = 3
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)  # caras planas: se ven como piedra partida
	_bola(s, Vector3(0, 0.02, 0), Vector3(0.2, 0.15, 0.17), 0.3, azar, 0.0)
	_bola(s, Vector3(0.24, -0.04, 0.08), Vector3(0.11, 0.08, 0.1), 0.3, azar, 0.0)
	_bola(s, Vector3(-0.1, -0.05, 0.22), Vector3(0.08, 0.06, 0.09), 0.3, azar, 0.0)
	s.generate_normals()
	return _con_detalles(s)


# La misma forma con versiones más sencillas para cuando se ve de lejos; el motor elige según lo que ocupa en pantalla.
static func _con_detalles(s: SurfaceTool) -> ArrayMesh:
	s.index()
	var malla := ImporterMesh.new()
	malla.add_surface(Mesh.PRIMITIVE_TRIANGLES, s.commit_to_arrays())
	malla.generate_lods(60.0, 25.0, [])
	return malla.get_mesh()


static func _bola(s: SurfaceTool, centro: Vector3, radio: Vector3, rugoso: float, azar: RandomNumberGenerator, marca: float) -> void:
	var forma := SphereMesh.new()
	forma.radius = 1.0
	forma.height = 2.0
	forma.radial_segments = 8
	forma.rings = 4
	var datos := forma.get_mesh_arrays()
	var hechos := {}  # el mismo punto se mueve igual en todas sus caras, para que no se abra
	var puntos := PackedVector3Array()
	for p in datos[Mesh.ARRAY_VERTEX]:
		var clave := Vector3i((p * 100.0).round())
		if not hechos.has(clave):
			hechos[clave] = 1.0 + azar.randf_range(-rugoso, rugoso)
		puntos.append(centro + p * radio * hechos[clave])
	for i in datos[Mesh.ARRAY_INDEX]:
		s.set_uv(Vector2(marca, 0.0))
		if marca > 0.5:
			s.set_normal((datos[Mesh.ARRAY_VERTEX][i] as Vector3).normalized())
		s.add_vertex(puntos[i])


static func material(codigo: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = codigo
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat
