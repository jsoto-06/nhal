extends MultiMeshInstance3D
# Bancos de peces que nadan cerca del jugador donde hay agua. Solo se ven: no se pescan ni se guardan,
# y cada jugador ve los suyos.

const BANCOS := 14
const POR_BANCO := 7
const LEJOS := 55.0  # un banco más lejos que esto se muda cerca del jugador

const SHADER := """
shader_type spatial;
render_mode cull_disabled;

uniform float nivel = 0.0;

void vertex() {
	// La cola se menea; la cabeza casi no.
	VERTEX.x += sin(TIME * 9.0 + float(INSTANCE_ID) * 1.7) * 0.12 * max(0.0, VERTEX.z + 0.05);
	// El agua taparía los peces: se acercan a la cámara por su misma línea de visión hasta quedar sobre la
	// superficie. En pantalla están donde estaban y el terreno de delante los sigue tapando.
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sobre = nivel + 0.2;
	if (p.y < sobre && CAMERA_POSITION_WORLD.y > sobre) {
		p = mix(p, CAMERA_POSITION_WORLD, (sobre - p.y) / (CAMERA_POSITION_WORLD.y - p.y));
		VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.35;
	METALLIC = 0.3;
	EMISSION = COLOR.rgb * 0.15;
	ALPHA = 0.7;  // se ven como a través del agua
}
"""

var mundo: Node3D
var centros: Array[Vector3] = []  # INF: ese banco aún no tiene sitio
var _azar := RandomNumberGenerator.new()  # propio: no toca el azar del mundo
var _tiempo := 0.0


func iniciar(m: Node3D) -> void:
	mundo = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _pez()
	multimesh.instance_count = BANCOS * POR_BANCO
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = 1  # después del agua
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for b in BANCOS:
		centros.append(Vector3.INF)
		var color: Color = [Color("e8a040"), Color("9fc4d8"), Color("d86a50")][b % 3]
		for i in POR_BANCO:
			multimesh.set_instance_color(b * POR_BANCO + i, color)
			_esconder(b * POR_BANCO + i)


# Un pez de unos 35 cm mirando hacia -z: cuerpo en rombo y cola.
static func _pez() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var morro := Vector3(0, 0, -0.2)
	var fin := Vector3(0, 0, 0.11)
	var aro := [Vector3(0, 0.08, -0.04), Vector3(0.045, 0, -0.04), Vector3(0, -0.07, -0.04), Vector3(-0.045, 0, -0.04)]
	for i in 4:
		for tri in [[morro, aro[(i + 1) % 4], aro[i]], [fin, aro[i], aro[(i + 1) % 4]]]:
			for v in tri:
				s.add_vertex(v)
	for v in [fin + Vector3(0, 0, -0.02), Vector3(0, 0.09, 0.2), Vector3(0, -0.09, 0.2)]:
		s.add_vertex(v)
	s.generate_normals()
	return s.commit()


func _esconder(i: int) -> void:
	multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


func _process(delta: float) -> void:
	var j = mundo.jugador if mundo else null
	if j == null:
		return
	_tiempo += delta
	(material_override as ShaderMaterial).set_shader_parameter("nivel", mundo.terreno.NIVEL_MAR + mundo.marea())
	var p: Vector3 = j.global_position
	var nivel: float = mundo.terreno.NIVEL_MAR + mundo.marea()
	for b in BANCOS:
		var c := centros[b]
		if c == Vector3.INF or Vector2(c.x - p.x, c.z - p.z).length() > LEJOS:
			# Un intento por imagen y banco: si tierra adentro no hay agua, no se gasta nada.
			var ang := _azar.randf() * TAU
			var lejos := _azar.randf_range(6.0, LEJOS - 5.0)
			var q := p + Vector3(cos(ang) * lejos, 0, sin(ang) * lejos)
			var fondo: float = mundo.terreno.altura(q.x, q.z)
			if fondo > nivel - 0.7:
				if c != Vector3.INF:
					centros[b] = Vector3.INF
					for i in POR_BANCO:
						_esconder(b * POR_BANCO + i)
				continue
			c = Vector3(q.x, fondo, q.z)
			centros[b] = c
		# Nadan en círculo, a ras de la superficie para que se vean, sin meterse en el fondo.
		for i in POR_BANCO:
			var radio := 0.8 + 0.28 * i
			var giro := 1.0 if b % 2 == 0 else -1.0
			var a := giro * _tiempo * (0.9 - 0.07 * i) + i * 0.9 + b
			var pos := Vector3(c.x + cos(a) * radio, 0, c.z + sin(a) * radio)
			pos.y = maxf(nivel - 0.22 - 0.05 * (i % 3), c.y + 0.15)
			var avance := Vector3(-sin(a), 0, cos(a)) * giro
			multimesh.set_instance_transform(b * POR_BANCO + i, Transform3D(Basis.looking_at(avance).scaled(Vector3.ONE * 1.3), pos))
	custom_aabb = AABB(p - Vector3(LEJOS, 20, LEJOS), Vector3(LEJOS, 20, LEJOS) * 2.0)
