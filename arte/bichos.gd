extends Node3D
# Bichos de adorno cerca del jugador: mariposas de día, luciérnagas de noche y escarabajos por el suelo.
# Solo se ven: no se cazan ni se guardan, y cada jugador ve los suyos.

const LEJOS := 30.0  # uno más lejos que esto se muda cerca del jugador
const CUANTOS := {"mariposa": 7, "luciernaga": 70, "escarabajo": 24}

const LUZ := """
shader_type spatial;
render_mode unshaded;
varying float fase;

void vertex() {
	fase = float(INSTANCE_ID) * 4.1;
}

void fragment() {
	float brillo = smoothstep(-0.3, 0.6, sin(TIME * 2.2 + fase));
	ALBEDO = vec3(0.75, 1.0, 0.25) * (0.15 + 3.0 * brillo);
}
"""

var mundo: Node3D
var sitios := {}  # clase -> Array de Vector3 (INF: aún sin sitio)
var mallas := {}  # clase -> Node3D (las mariposas) o MultiMeshInstance3D
var _azar := RandomNumberGenerator.new()  # propio: no toca el azar del mundo
var _tiempo := 0.0


func iniciar(m: Node3D) -> void:
	mundo = m
	mallas["mariposa"] = _mariposas()
	add_child(mallas["mariposa"])
	var sin_sitio: Array[Vector3] = []
	sin_sitio.resize(CUANTOS["mariposa"])
	sin_sitio.fill(Vector3.INF)
	sitios["mariposa"] = sin_sitio
	for clase in ["luciernaga", "escarabajo"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var nodo := MultiMeshInstance3D.new()
		match clase:
			"luciernaga":
				var punto := SphereMesh.new()
				punto.radius = 0.025
				punto.height = 0.05
				punto.radial_segments = 6
				punto.rings = 3
				mm.mesh = punto
				nodo.material_override = _shader(LUZ)
			"escarabajo":
				mm.mesh = _escarabajo()
				var mat := StandardMaterial3D.new()
				mat.vertex_color_use_as_albedo = true
				mat.metallic = 0.6
				mat.roughness = 0.25
				nodo.material_override = mat
		mm.instance_count = CUANTOS[clase]
		nodo.multimesh = mm
		nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(nodo)
		mallas[clase] = nodo
		var lista: Array[Vector3] = []
		for i in CUANTOS[clase]:
			lista.append(Vector3.INF)
			var colores: Array = [Color("1f6a4a"), Color("5a3a8a"), Color("7a3a1a")]
			mm.set_instance_color(i, colores[i % colores.size()])
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
		sitios[clase] = lista


static func _shader(codigo: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = codigo
	var mat := ShaderMaterial.new()
	mat.shader = s
	return mat


# Cada mariposa es el modelo de la monarca (Animal Animator, CC BY 4.0) batiendo las alas a su aire.
# shortcut: cada una con su esqueleto, por eso son pocas; si hicieran falta cientos, hornear el aleteo.
func _mariposas() -> Node3D:
	var grupo := Node3D.new()
	var modelo: PackedScene = load("res://arte/modelos/mariposa/monarca.glb")
	for i in CUANTOS["mariposa"]:
		var una := Node3D.new()
		var m: Node3D = modelo.instantiate()
		m.rotation.y = PI / 2  # el archivo mira hacia +x
		m.scale = Vector3.ONE * 0.2
		una.add_child(m)
		for malla in m.find_children("*", "MeshInstance3D", true, false):
			malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			malla.visibility_range_end = LEJOS
		var anim: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		var vuelo := anim.get_animation("Danaus_plexippus_Flight")
		vuelo.loop_mode = Animation.LOOP_LINEAR
		anim.play("Danaus_plexippus_Flight")
		anim.seek(vuelo.length * i / float(CUANTOS["mariposa"]), true)
		una.visible = false
		grupo.add_child(una)
	return grupo


# Caparazón, cabeza y seis patas.
static func _escarabajo() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bola := SphereMesh.new()
	bola.radius = 1.0
	bola.height = 2.0
	bola.radial_segments = 8
	bola.rings = 4
	var datos := bola.get_mesh_arrays()
	var partes := [[Vector3(0, 0.035, 0.01), Vector3(0.05, 0.035, 0.07), Color.WHITE], [Vector3(0, 0.028, -0.072), Vector3(0.028, 0.022, 0.028), Color(0.35, 0.35, 0.35)]]
	for lado in [-1.0, 1.0]:
		for z in [-0.035, 0.01, 0.055]:
			partes.append([Vector3(lado * 0.062, 0.012, z), Vector3(0.032, 0.006, 0.006), Color(0.15, 0.15, 0.15)])
	for parte in partes:
		for i in datos[Mesh.ARRAY_INDEX]:
			var p: Vector3 = datos[Mesh.ARRAY_VERTEX][i]
			s.set_color(parte[2])
			s.set_normal((p / parte[1]).normalized())
			s.add_vertex(parte[0] + p * parte[1])
	return s.commit()


func _process(delta: float) -> void:
	var j = mundo.jugador if mundo else null
	if j == null:
		return
	_tiempo += delta
	var p: Vector3 = j.global_position
	var dia: bool = Reloj.es_de_dia()
	mallas["mariposa"].visible = dia
	mallas["luciernaga"].visible = not dia
	for clase in CUANTOS:
		var nodo: Node3D = mallas[clase]
		if nodo is MultiMeshInstance3D:
			nodo.custom_aabb = AABB(p - Vector3(LEJOS, 20, LEJOS), Vector3(LEJOS, 20, LEJOS) * 2.0)
		if not nodo.visible:
			continue
		var lista: Array = sitios[clase]
		for i in lista.size():
			var c: Vector3 = lista[i]
			if c == Vector3.INF or Vector2(c.x - p.x, c.z - p.z).length() > LEJOS:
				var ang := _azar.randf() * TAU
				# Las mariposas, más cerca: tan pequeñas, de lejos no se ven.
				var lejos := _azar.randf_range(2.0, 16.0 if clase == "mariposa" else LEJOS - 2.0)
				var q := p + Vector3(cos(ang) * lejos, 0, sin(ang) * lejos)
				var suelo: float = mundo.terreno.altura(q.x, q.z)
				# Ni en el agua, ni en la nieve, ni en el desierto.
				if suelo < 0.6 or suelo > 24.0 or mundo.terreno.en_desierto(q.x, q.z):
					lista[i] = Vector3.INF
					if nodo is MultiMeshInstance3D:
						nodo.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
					else:
						nodo.get_child(i).visible = false
					continue
				c = Vector3(q.x, suelo, q.z)
				lista[i] = c
			if nodo is MultiMeshInstance3D:
				nodo.multimesh.set_instance_transform(i, _donde(clase, i, c))
			else:
				nodo.get_child(i).transform = _donde(clase, i, c)
				nodo.get_child(i).visible = true


func _donde(clase: String, i: int, c: Vector3) -> Transform3D:
	var t := _tiempo + i * 7.3
	var pos := c
	var avance := Vector3.FORWARD
	match clase:
		"mariposa":
			pos += Vector3(sin(t * 0.7) * 1.6 + sin(t * 1.9) * 0.3, 0.8 + 0.4 * sin(t * 1.3), cos(t * 0.53) * 1.6)
			avance = Vector3(cos(t * 0.7) * 1.1, 0, -sin(t * 0.53) * 0.85)
		"luciernaga":
			pos += Vector3(sin(t * 0.31) * 1.2, 0.5 + (i % 5) * 0.28 + 0.2 * sin(t * 0.8), cos(t * 0.27) * 1.2)
		"escarabajo":
			var a := t * 0.25
			pos += Vector3(cos(a) * 0.9, 0, sin(a) * 0.9)
			pos.y = mundo.terreno.altura(pos.x, pos.z)
			avance = Vector3(-sin(a), 0, cos(a))
	if avance.length() < 0.001:
		avance = Vector3.FORWARD
	var base := Basis.looking_at(avance.normalized())
	return Transform3D(base, pos)
