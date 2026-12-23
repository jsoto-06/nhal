extends Node3D
# La cápsula de escape estrellada y sus restos (etapa 1C). Todo se fabrica aquí.
# Lo usan el juego (mundo.gd, que pone el choque y el cofre) y la escena de referencia.

const SITIO := Vector3(5.0, 0.0, -8.0)  # respecto al punto donde se despierta
const INCLINACION := Vector3(72.0, 25.0, 0.0)
# Perfil del casco: x = radio, y = altura a lo largo del eje. Los 4 primeros puntos son el escudo de calor.
const PERFIL := [Vector2(0.0, -2.1), Vector2(0.75, -2.02), Vector2(1.2, -1.78), Vector2(1.34, -1.5), Vector2(1.26, -1.3),
	Vector2(1.24, -0.8), Vector2(1.21, -0.2), Vector2(1.17, 0.5), Vector2(1.12, 0.9), Vector2(0.88, 1.55), Vector2(0.52, 1.95), Vector2(0.0, 2.1)]
const LADOS := 36
const Aspecto := preload("res://arte/aspecto.gd")
const Ruinas := preload("res://arte/ruinas.gd")
const INSTRUMENTO := preload("res://arte/modelos/vintage_spacecraft_instrument/vintage_spacecraft_instrument_1k.gltf")

var _terreno
var _pegados: Array = []  # [pieza, sus datos con el suelo sin picar, si hay que rehacer su luz]
var _azar := RandomNumberGenerator.new()
var _baliza: OmniLight3D
var _piloto: StandardMaterial3D
var _interior: OmniLight3D
var _noche := 0.0


func crear(terreno, centro: Vector3, planta: Shader) -> void:
	_terreno = terreno
	_azar.seed = 2391
	var p := _en_suelo(centro + SITIO)
	_despejar(p)

	var casco := metal_pintado(1.0, 0.62)
	var escudo := _material(Color("574338"), 0.0, 0.85)  # quemado y cuarteado
	escudo.albedo_texture = load("res://arte/texturas/cracked_concrete/color.jpg")
	escudo.normal_enabled = true
	escudo.normal_scale = 1.6
	escudo.normal_texture = load("res://arte/texturas/cracked_concrete/normal.jpg")
	escudo.uv1_triplanar = true
	escudo.uv1_scale = Vector3.ONE * 0.8
	var dentro := con_textura("green_metal_rust", 0.8, Color("9aa39a"))
	var oscuro := con_textura("metal_plate_02", 0.7, Color(1.5, 1.6, 1.75))

	var nave := Node3D.new()
	nave.position = p + Vector3.UP * 0.9
	nave.rotation_degrees = INCLINACION
	add_child(nave)
	# Escudo, casco (con el hueco de la escotilla arrancada) e interior.
	_pieza(nave, _torno(0, 3, 0.0, TAU, 1.0), escudo)
	var hueco := Rect2i(21, 4, 6, 3)  # columnas y filas que faltan
	_pieza(nave, _torno(3, PERFIL.size() - 1, 0.0, TAU, 1.0, hueco), casco)
	_pieza(nave, _torno(3, PERFIL.size() - 1, 0.0, TAU, 0.92, hueco), dentro)
	_crear_cabina(nave, hueco, oscuro)
	# Aros que refuerzan el casco.
	for aro in [[1.33, -1.42], [0.98, 1.38]]:
		var toro := TorusMesh.new()
		toro.inner_radius = aro[0] - 0.05
		toro.outer_radius = aro[0] + 0.07
		_pieza(nave, toro, oscuro).position.y = aro[1]
	_crear_detalles(nave, casco, oscuro)
	# Ojo de buey encendido.
	var ang := deg_to_rad(213.0)
	var fuera := Vector3(sin(ang), 0.0, cos(ang))
	var giro := Basis(Quaternion(Vector3.UP, fuera))
	var marco := TorusMesh.new()
	marco.inner_radius = 0.26
	marco.outer_radius = 0.36
	var m := _pieza(nave, marco, oscuro)
	m.transform = Transform3D(giro, fuera * 1.15 + Vector3.UP * 0.9)
	for i in 10:  # los tornillos del marco
		var a := TAU * i / 10.0
		_pieza(nave, _tornillo(0.022), oscuro).transform = Transform3D(giro, fuera * 1.19 + Vector3.UP * 0.9 + giro * Vector3(cos(a) * 0.31, 0, sin(a) * 0.31))
	var cristal := _material(Color("e8b35a"), 0.0, 0.2)
	cristal.emission_enabled = true
	cristal.emission = Color("ffb455")
	cristal.emission_energy_multiplier = 1.2
	var disco := CylinderMesh.new()
	disco.top_radius = 0.28
	disco.bottom_radius = 0.28
	disco.height = 0.05
	_pieza(nave, disco, cristal).transform = Transform3D(giro, fuera * 1.14 + Vector3.UP * 0.9)
	_interior = OmniLight3D.new()
	_interior.light_color = Color("ffb455")
	_interior.omni_range = 4.0
	_interior.position = Vector3(-0.85, -0.3, -0.35)
	nave.add_child(_interior)

	_crear_baliza(p, oscuro)
	_crear_surco(p)
	_crear_trozos(p, casco, oscuro)
	_crear_paracaidas(p)
	_crear_humo(p + Vector3(-0.8, 1.6, -1.6))


func _tornillo(radio: float) -> CylinderMesh:
	var t := CylinderMesh.new()
	t.top_radius = radio * 0.8
	t.bottom_radius = radio
	t.height = 0.04
	t.radial_segments = 6
	return t


# Motores de maniobra, tubos y bisagras: lo que rompe la silueta lisa del casco.
func _crear_detalles(nave: Node3D, casco: Material, oscuro: Material) -> void:
	var quemado := _material(Color("14110f"), 0.4, 0.8)
	for grados in [20.0, 110.0, 290.0]:
		var a := deg_to_rad(grados)
		var fuera := Vector3(sin(a), 0, cos(a))
		var giro := Basis(Vector3.UP, a)  # +z local = hacia fuera
		var caja := BoxMesh.new()
		caja.size = Vector3(0.42, 0.5, 0.2)
		_pieza(nave, caja, casco_liso()).transform = Transform3D(giro, fuera * 1.2 + Vector3.UP * 0.62)
		for y in [0.48, 0.74]:
			var tobera := CylinderMesh.new()
			tobera.top_radius = 0.085
			tobera.bottom_radius = 0.04
			tobera.height = 0.13
			var t := Transform3D(giro * Basis(Vector3.RIGHT, PI / 2.0), fuera * 1.35 + Vector3.UP * y)
			_pieza(nave, tobera, oscuro).transform = t
			var boca := CylinderMesh.new()
			boca.top_radius = 0.07
			boca.bottom_radius = 0.07
			boca.height = 0.01
			_pieza(nave, boca, quemado).transform = t.translated_local(Vector3.UP * 0.063)
	for grados in [62.0, 67.0, 150.0]:  # conductos a lo largo
		var a := deg_to_rad(grados)
		var tubo := CylinderMesh.new()
		tubo.top_radius = 0.028
		tubo.bottom_radius = 0.028
		tubo.height = 1.5
		_pieza(nave, tubo, oscuro).position = Vector3(sin(a) * 1.25, -0.45, cos(a) * 1.25)
		for y in [-1.0, -0.45, 0.1]:
			var brida := BoxMesh.new()
			brida.size = Vector3(0.11, 0.05, 0.1)
			_pieza(nave, brida, oscuro).transform = Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 1.24, y, cos(a) * 1.24))
	for i in 24:  # pernos que sujetan el escudo
		var a := TAU * i / 24.0
		var fuera := Vector3(sin(a), 0, cos(a))
		_pieza(nave, _tornillo(0.035), oscuro).transform = Transform3D(Basis(Quaternion(Vector3.UP, fuera)), fuera * 1.4 + Vector3.UP * -1.42)


var _liso: ShaderMaterial


func casco_liso() -> ShaderMaterial:
	if _liso == null:
		_liso = metal_pintado(0.0, 0.75)
	return _liso


# Marco de la escotilla arrancada y lo que se ve por ella: el asiento y una pantalla que sigue encendida.
func _crear_cabina(nave: Node3D, hueco: Rect2i, oscuro: Material) -> void:
	var a0 := TAU * hueco.position.x / LADOS
	var a1 := TAU * hueco.end.x / LADOS
	var y0: float = PERFIL[hueco.position.y].y
	var y1: float = PERFIL[hueco.end.y].y
	var radio := 1.22
	for a in [a0, a1]:  # los dos lados
		var jamba := CylinderMesh.new()
		jamba.top_radius = 0.07
		jamba.bottom_radius = 0.07
		jamba.height = y1 - y0
		_pieza(nave, jamba, oscuro).position = Vector3(sin(a) * radio, (y0 + y1) / 2.0, cos(a) * radio)
	for y in [y0, y1]:  # arriba y abajo, siguiendo la curva
		for k in hueco.size.x:
			var p := Vector3(sin(a0 + TAU * k / LADOS) * radio, y, cos(a0 + TAU * k / LADOS) * radio)
			var q := Vector3(sin(a0 + TAU * (k + 1) / LADOS) * radio, y, cos(a0 + TAU * (k + 1) / LADOS) * radio)
			var tramo := CylinderMesh.new()
			tramo.top_radius = 0.07
			tramo.bottom_radius = 0.07
			tramo.height = p.distance_to(q) + 0.05
			_pieza(nave, tramo, oscuro).transform = Transform3D(Basis(Quaternion(Vector3.UP, (q - p).normalized())), p.lerp(q, 0.5))
	var hacia := Basis(Vector3.UP, (a0 + a1) / 2.0)  # +z local = hacia la escotilla
	var tela := con_textura("leather_white", 0.4, Color("b0653a"))
	var cojin := CapsuleMesh.new()  # los rollos del asiento
	cojin.radius = 0.1
	cojin.height = 0.6
	var tumbado := Basis(Vector3.FORWARD, PI / 2.0)
	for i in 6:
		_pieza(nave, cojin, tela).transform = Transform3D(hacia * tumbado, hacia * Vector3(0, -0.8 + i * 0.17, 0.22))
	for i in 4:
		_pieza(nave, cojin, tela).transform = Transform3D(hacia * tumbado, hacia * Vector3(0, -0.92, 0.34 + i * 0.15))
	for x in [-0.33, 0.33]:  # reposabrazos
		var brazo := BoxMesh.new()
		brazo.size = Vector3(0.07, 0.07, 0.55)
		_pieza(nave, brazo, oscuro).transform = Transform3D(hacia, hacia * Vector3(x, -0.62, 0.52))
	var pantalla := BoxMesh.new()
	pantalla.size = Vector3(0.55, 0.3, 0.04)
	var luz := ShaderMaterial.new()
	luz.shader = preload("res://arte/pantalla.gdshader")
	_pieza(nave, pantalla, luz).transform = Transform3D(hacia, hacia * Vector3(0.0, 0.32, 0.15))
	for x in [-0.52, 0.52]:  # los instrumentos, a los lados del asiento
		var aparato: Node3D = INSTRUMENTO.instantiate()
		nave.add_child(aparato)
		aparato.transform = Transform3D(hacia * Basis(Vector3.UP, -x * 0.7), hacia * Vector3(x, 0.05, 0.35))


# Esconde los restos sueltos (y los devuelve si se desmonta) donde alguno de esos puntos los pisaría.
func apartar(ocupado: PackedVector3Array) -> void:
	for n in get_tree().get_nodes_in_group("resto_suelto"):
		var caja: AABB = (n.global_transform * n.mesh.get_aabb()).grow(1.5)
		var libre := true
		for q in ocupado:
			if q.x > caja.position.x and q.x < caja.end.x and q.z > caja.position.z and q.z < caja.end.z:
				libre = false
				break
		n.visible = libre


func _pegar(n: MeshInstance3D, luz: bool) -> void:
	_pegados.append([n, n.mesh.surface_get_arrays(0), luz])


# El suelo ha cambiado (lo han picado, o se ha cargado una partida): la marca, el paracaídas y los restos bajan o suben con él.
# "donde" son los puntos que han cambiado; sin él se repasa todo.
func seguir_suelo(donde := []) -> void:
	var zona := Rect2()
	for i in donde.size():
		zona = Rect2(donde[i], Vector2.ZERO) if i == 0 else zona.expand(donde[i])
	zona = zona.grow(1.0)
	var fijos := {}
	for d in _pegados:
		var n: MeshInstance3D = d[0]
		fijos[n] = true
		var caja := n.mesh.get_aabb()
		if not donde.is_empty() and not zona.intersects(Rect2(caja.position.x, caja.position.z, caja.size.x, caja.size.z)):
			continue
		var datos: Array = d[1].duplicate()
		var puntos: PackedVector3Array = datos[Mesh.ARRAY_VERTEX].duplicate()
		for i in puntos.size():
			puntos[i].y += _picado(puntos[i].x, puntos[i].z)
		datos[Mesh.ARRAY_VERTEX] = puntos
		var malla := ArrayMesh.new()
		malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos)
		if d[2]:
			var st := SurfaceTool.new()
			st.create_from(malla, 0)
			st.generate_normals()
			malla = st.commit()
		n.mesh = malla
	for n in get_children():
		if n is MeshInstance3D and n.is_in_group("resto_suelto") and not fijos.has(n):
			if not n.has_meta("alto"):
				n.set_meta("alto", n.position.y)
			var centro: Vector3 = n.transform * n.mesh.get_aabb().get_center()
			n.position.y = n.get_meta("alto") + _picado(centro.x, centro.z)


# Lo que ha subido o bajado el suelo que se ve: el mismo triángulo que dibuja mundo/trozo.gd en cada metro cuadrado.
func _picado(x: float, z: float) -> float:
	if _terreno.cambios.is_empty():
		return 0.0
	var v := Vector2i(floori(x), floori(z))
	var c: Dictionary = _terreno.cambios
	var fx := x - v.x
	var fz := z - v.y
	var b: float = c.get(v + Vector2i(1, 0), 0.0)
	var d: float = c.get(v + Vector2i(0, 1), 0.0)
	if fx + fz <= 1.0:
		var a: float = c.get(v, 0.0)
		return a + (b - a) * fx + (d - a) * fz
	var e: float = c.get(v + Vector2i(1, 1), 0.0)
	return e + (d - e) * (1.0 - fx) + (b - e) * (1.0 - fz)


func _suelto(n: MeshInstance3D) -> MeshInstance3D:
	n.add_to_group("resto_suelto")
	return n


func _en_suelo(p: Vector3) -> Vector3:
	return Vector3(p.x, _terreno.altura(p.x, p.z), p.z)


# Quita las piedras de la escena que caerían dentro de la cápsula.
func _despejar(p: Vector3) -> void:
	for n in get_parent().get_children():
		if n is MeshInstance3D and n.is_in_group("roca_costa") and Vector2(n.position.x - p.x, n.position.z - p.z).length() < 6.0:
			n.queue_free()


func _material(color: Color, metal: float, rugoso: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rugoso
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _pieza(padre: Node3D, malla: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = malla
	n.material_override = mat
	padre.add_child(n)
	return n


# La chapa pintada del casco. Sin paneles vale para cajas y piezas sueltas.
static func metal_pintado(paneles := 1.0, gastado := 0.5, color := Color("d6d7d2")) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://arte/casco.gdshader")
	for d in [["pintura", "green_metal_rust"], ["oxido", "rusty_metal_04"]]:
		m.set_shader_parameter(d[0], load("res://arte/texturas/%s/color.jpg" % d[1]))
		m.set_shader_parameter(d[0] + "_normal", load("res://arte/texturas/%s/normal.jpg" % d[1]))
	m.set_shader_parameter("paneles", paneles)
	m.set_shader_parameter("gastado", gastado)
	m.set_shader_parameter("color", color)
	return m


# Un material normal con textura real, proyectada en metros.
static func con_textura(textura: String, metros: float, tinte: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	Aspecto.poner_textura(m, textura, metros)
	m.albedo_color = tinte
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# Superficie de revolución del perfil, entre dos de sus puntos. "hueco" son los paneles que faltan.
func _torno(desde: int, hasta: int, ang0: float, ang1: float, escala: float, hueco := Rect2i()) -> ArrayMesh:
	var lados := maxi(2, roundi(LADOS * (ang1 - ang0) / TAU))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(desde, hasta + 1):
		var p: Vector2 = PERFIL[k]
		var d: Vector2 = PERFIL[mini(k + 1, PERFIL.size() - 1)] - PERFIL[maxi(k - 1, 0)]
		for s in lados + 1:
			var a := lerpf(ang0, ang1, float(s) / lados)
			st.set_normal(Vector3(sin(a) * d.y, -d.x, cos(a) * d.y).normalized())
			st.set_uv(Vector2(float(s) / lados * (ang1 - ang0) / TAU * 2.0, 1.0 - (p.y + 2.1) / 4.2))
			st.add_vertex(Vector3(sin(a) * p.x * escala, p.y * escala, cos(a) * p.x * escala))
	for k in hasta - desde:
		for s in lados:
			if hueco.has_point(Vector2i(s, k + desde)):
				continue
			var a := k * (lados + 1) + s
			var d := a + lados + 1
			for i in [a, d, d + 1, a, d + 1, a + 1]:
				st.add_index(i)
	st.generate_tangents()
	return st.commit()


func _crear_baliza(p: Vector3, poste: Material) -> void:
	var mastil := CylinderMesh.new()
	mastil.top_radius = 0.03
	mastil.bottom_radius = 0.05
	mastil.height = 1.6
	_pieza(self, mastil, poste).position = p + Vector3(0.2, 2.3, 0.3)
	_piloto = _material(Color("ff4a3a"), 0.0, 0.3)
	_piloto.emission_enabled = true
	_piloto.emission = Color("ff4a3a")
	var bola := SphereMesh.new()
	bola.radius = 0.09
	bola.height = 0.18
	_pieza(self, bola, _piloto).position = p + Vector3(0.2, 3.15, 0.3)
	_baliza = OmniLight3D.new()
	_baliza.light_color = Color("ff4a3a")
	_baliza.omni_range = 14.0
	_baliza.position = p + Vector3(0.2, 3.25, 0.3)
	add_child(_baliza)


# Manchas suaves que se repiten: las usan el surco y el paracaídas.
static func _manchas() -> NoiseTexture2D:
	var ruido := FastNoiseLite.new()
	ruido.seed = 77
	ruido.frequency = 0.02
	ruido.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = ruido
	return t


static func _poner(mat: ShaderMaterial, nombre: String, textura: String) -> void:
	mat.set_shader_parameter(nombre, load("res://arte/texturas/%s/color.jpg" % textura))
	mat.set_shader_parameter(nombre + "_normal", load("res://arte/texturas/%s/normal.jpg" % textura))


# La marca que dejó al arrastrarse: tierra quemada entre dos lomos de arena removida.
# Es solo dibujo: el terreno y su choque no cambian, por eso los lomos son bajos.
func _crear_surco(p: Vector3) -> void:
	var hacia := Vector3(-0.42, 0.0, -0.91)  # de donde venía: tierra adentro
	var lado := hacia.cross(Vector3.UP)
	var ruido := FastNoiseLite.new()
	ruido.seed = 33
	ruido.frequency = 0.45
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LARGO := 120
	const ANCHO := 28
	for i in LARGO + 1:
		var t := float(i) / LARGO
		for j in ANCHO + 1:
			var u := float(j) / ANCHO * 2.0 - 1.0
			var q := _en_suelo(p + hacia * (t * 18.0 - 0.5) + lado * u * lerpf(2.3, 0.9, t))
			var n := ruido.get_noise_2d(q.x, q.z)
			var grumo := ruido.get_noise_2d(q.x * 5.0 + 50.0, q.z * 5.0)
			var lomo := smoothstep(0.42, 0.68, absf(u) + n * 0.15) * smoothstep(1.0, 0.75, absf(u))
			var sigue := smoothstep(1.0, 0.55, t + n * 0.3)
			st.set_color(Color(1, 1, 1, smoothstep(1.0, 0.7, absf(u) + n * 0.25) * sigue))
			st.set_uv(Vector2(u, t))
			st.add_vertex(q + Vector3.UP * (0.05 + lomo * sigue * (0.1 + 0.08 * grumo)))
	for i in LARGO:
		for j in ANCHO:
			var a := i * (ANCHO + 1) + j
			var d := a + ANCHO + 1
			for k in [a, d, d + 1, a, d + 1, a + 1]:
				st.add_index(k)
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = preload("res://arte/surco.gdshader")
	_poner(m, "arena", "coast_sand_01")
	_poner(m, "grietas", "cracked_concrete")
	m.set_shader_parameter("manchas", _manchas())
	var marca := _pieza(self, st.commit(), m)
	marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pegar(marca, true)
	# Terrones que saltaron a los lados. Con su propio azar, para no mover los demás restos.
	var azar := RandomNumberGenerator.new()
	azar.seed = 512
	var tierra := con_textura("coast_sand_01", 0.5, Color(1.5, 1.3, 1.1))
	var mallas: Array = preload("res://arte/vestido_costa.gd").mallas_de_roca()
	for i in 26:
		var t := azar.randf_range(0.12, 0.9)
		var u := (1.0 if i % 2 else -1.0) * azar.randf_range(0.6, 1.25)
		var malla: Mesh = mallas[azar.randi() % mallas.size()]
		var tam := azar.randf_range(0.08, 0.3) * lerpf(1.0, 0.6, t)
		var n := _suelto(_pieza(self, malla, tierra))
		n.scale = Vector3(tam, tam * 0.7, tam) / malla.get_aabb().size
		n.rotation.y = azar.randf() * TAU
		n.position = _en_suelo(p + hacia * (t * 18.0) + lado * u * lerpf(2.3, 0.9, t)) + Vector3.UP * (0.03 - malla.get_aabb().position.y * n.scale.y - tam * 0.2)


# Chapas arrancadas, la puerta, tubos y cajas, repartidos alrededor y a lo largo del surco.
func _crear_trozos(p: Vector3, casco: Material, oscuro: Material) -> void:
	# La escotilla, caída delante de la puerta.
	var puerta := _suelto(_pieza(self, _torno(4, 7, -0.55, 0.55, 1.0), casco))
	puerta.position = _en_suelo(p + Vector3(-3.4, 0, 0.8)) + Vector3.UP * -1.05
	puerta.rotation = Vector3(-PI / 2.0 + 0.12, 0.9, 0.0)
	puerta.position.y += 0.15
	for i in 26:
		var cerca := i < 14
		var q := p + (Vector3(_azar.randf_range(-6, 6), 0, _azar.randf_range(-5, 6)) if cerca
			else Vector3(-0.42, 0, -0.91) * _azar.randf_range(3, 19) + Vector3(_azar.randf_range(-3, 3), 0, 0))
		if q.distance_to(p) < 2.6:
			continue
		q = _en_suelo(q)
		var clase := _azar.randi() % 4
		var n: MeshInstance3D
		if clase < 2:  # chapa curva
			var k := _azar.randi_range(3, 7)
			var escala := _azar.randf_range(0.35, 0.8)
			n = _suelto(_pieza(self, _torno(k, k + 2, 0.0, _azar.randf_range(0.5, 1.2), escala), casco))
			var centro := n.mesh.get_aabb().get_center()
			var base := Basis.from_euler(Vector3(_azar.randf_range(-1.6, 1.6), _azar.randf() * TAU, _azar.randf_range(-0.5, 0.5)))
			n.transform = Transform3D(base, q + Vector3.UP * 0.12 - base * centro)
		elif clase == 2:  # tubo
			var tubo := CylinderMesh.new()
			tubo.top_radius = _azar.randf_range(0.04, 0.09)
			tubo.bottom_radius = tubo.top_radius
			tubo.height = _azar.randf_range(0.6, 1.8)
			n = _suelto(_pieza(self, tubo, oscuro))
			n.position = q + Vector3.UP * 0.1
			n.rotation = Vector3(PI / 2.0 + _azar.randf_range(-0.35, 0.35), _azar.randf() * TAU, 0.0)
		else:  # pieza de equipo
			var caja := BoxMesh.new()
			caja.size = Vector3(_azar.randf_range(0.3, 0.7), _azar.randf_range(0.25, 0.45), _azar.randf_range(0.25, 0.55))
			n = _suelto(_pieza(self, caja, casco_liso()))
			for x in [-0.3, 0.3]:  # flejes
				var fleje := BoxMesh.new()
				fleje.size = Vector3(0.05, caja.size.y + 0.02, caja.size.z + 0.02)
				_pieza(n, fleje, oscuro).position.x = caja.size.x * x
			n.position = q + Vector3.UP * caja.size.y * 0.25
			n.rotation = Vector3(_azar.randf_range(-0.3, 0.3), _azar.randf() * TAU, _azar.randf_range(-0.3, 0.3))


# El paracaídas, desinflado sobre la arena, con sus cuerdas hasta la cápsula. El viento lo agita un poco.
func _crear_paracaidas(p: Vector3) -> void:
	var medio := p + Vector3(7.5, 0.0, -3.5)
	var ruido := FastNoiseLite.new()
	ruido.seed = 61
	ruido.frequency = 0.7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const GAJOS := 16
	const VUELTA := GAJOS * 10
	const ANILLOS := 44
	var borde := []
	for i in ANILLOS + 1:
		var r := lerpf(0.09, 1.0, float(i) / ANILLOS)  # en el centro queda el respiradero
		for j in VUELTA + 1:
			var a := TAU * j / VUELTA
			var gajo := absf(sin(a * GAJOS / 2.0))  # 0 en la costura, 1 en medio del gajo
			var largo := 3.4 * (1.0 + 0.25 * ruido.get_noise_2d(cos(a) * 3.0, sin(a) * 3.0)) * (1.0 + 0.05 * gajo * r)
			var q := _en_suelo(medio + Vector3(cos(a) * r * largo, 0, sin(a) * r * largo * 0.7))
			var dentro := sin(PI * minf(r * 0.9 + 0.1, 1.0))
			var bolsa := maxf(0.0, ruido.get_noise_2d(q.x * 0.9, q.z * 0.9)) * 0.7 * dentro  # aire atrapado
			var arruga := pow(1.0 - absf(ruido.get_noise_2d(q.x * 2.6 + 40.0, q.z * 2.6)) * 1.6, 3.0) * 0.09
			var fino := pow(1.0 - minf(1.0, absf(ruido.get_noise_2d(q.x * 6.0, q.z * 6.0 + 90.0)) * 2.0), 2.0) * 0.03
			var sube := bolsa + maxf(0.0, arruga) * (0.35 + 0.65 * dentro) + fino + gajo * 0.06 * r * dentro
			q.y += 0.05 + sube * smoothstep(1.0, 0.93, r)
			st.set_color(Color(clampf(sube * 3.0, 0.0, 1.0), 1, 1, bolsa * 0.5))
			st.set_uv(Vector2(float(j) / VUELTA * GAJOS, r))
			st.add_vertex(q)
			if i == ANILLOS and j % 10 == 0 and j < VUELTA:
				borde.append(q)
	for i in ANILLOS:
		for j in VUELTA:
			var a := i * (VUELTA + 1) + j
			var d := a + VUELTA + 1
			for k in [a, d, d + 1, a, d + 1, a + 1]:
				st.add_index(k)
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = preload("res://arte/paracaidas.gdshader")
	_poner(m, "trama", "rough_linen")
	m.set_shader_parameter("manchas", _manchas())
	_pegar(_suelto(_pieza(self, st.commit(), m)), true)
	# Las cuerdas, cada una de una pieza.
	var cuerda := _material(Color("b9ab8c"), 0.0, 0.9)
	var tramo := CylinderMesh.new()
	tramo.top_radius = 0.011
	tramo.bottom_radius = 0.011
	tramo.height = 1.0
	tramo.radial_segments = 5
	tramo.rings = 0
	var enganche := p + Vector3(0.3, 1.4, -0.9)
	for punta in borde:
		if punta.x > medio.x + 0.5:
			continue
		var linea := SurfaceTool.new()
		linea.begin(Mesh.PRIMITIVE_TRIANGLES)
		var antes := enganche
		for s in range(1, 15):
			var f := s / 14.0
			var q: Vector3 = enganche.lerp(punta, f)
			q += Vector3(1, 0, 2).normalized() * sin(f * 9.0 + punta.z * 3.0) * 0.12 * sin(PI * f)  # no caen rectas
			q.y = maxf(_terreno.altura(q.x, q.z) + 0.03, q.y - sin(PI * f) * 1.2)
			var va: Vector3 = q - antes
			var base := Basis(Quaternion(Vector3.UP, va.normalized())) * Basis.from_scale(Vector3(1, va.length() + 0.01, 1))
			linea.append_from(tramo, 0, Transform3D(base, antes.lerp(q, 0.5)))
			antes = q
		var cabo := _suelto(_pieza(self, linea.commit(), cuerda))
		cabo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pegar(cabo, false)


func _crear_humo(p: Vector3) -> void:
	var degradado := Gradient.new()
	degradado.set_color(0, Color(1, 1, 1, 0.55))
	degradado.set_color(1, Color(1, 1, 1, 0.0))
	var bola := GradientTexture2D.new()
	bola.gradient = degradado
	bola.fill = GradientTexture2D.FILL_RADIAL
	bola.fill_from = Vector2(0.5, 0.5)
	bola.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = bola
	mat.albedo_color = Color("5a5754")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	var cara := QuadMesh.new()
	cara.material = mat
	var proceso := ParticleProcessMaterial.new()
	proceso.direction = Vector3.UP
	proceso.spread = 12.0
	proceso.initial_velocity_min = 0.5
	proceso.initial_velocity_max = 0.9
	proceso.gravity = Vector3(0.05, 0.08, -0.22)  # el viento del mar
	proceso.scale_min = 0.8
	proceso.scale_max = 1.2
	var crece := Curve.new()
	crece.max_value = 4.0
	crece.add_point(Vector2(0, 0.4))
	crece.add_point(Vector2(1, 3.5))
	var curva := CurveTexture.new()
	curva.curve = crece
	proceso.scale_curve = curva
	var se_va := Gradient.new()
	se_va.set_color(0, Color(1, 1, 1, 0.8))
	se_va.set_color(1, Color(1, 1, 1, 0.0))
	var rampa := GradientTexture1D.new()
	rampa.gradient = se_va
	proceso.color_ramp = rampa
	var humo := GPUParticles3D.new()
	humo.amount = 40
	humo.lifetime = 8.0
	humo.preprocess = 8.0
	humo.process_material = proceso
	humo.draw_pass_1 = cara
	humo.visibility_aabb = AABB(Vector3(-8, -1, -14), Vector3(16, 14, 18))
	humo.position = p
	add_child(humo)


# 0 de día, 1 de noche.
func encender(cuanto: float) -> void:
	_noche = cuanto
	_interior.light_energy = 0.3 + 1.4 * cuanto


func _process(_delta: float) -> void:
	# La baliza parpadea como la de un aparato pidiendo ayuda.
	var on := 1.0 if fmod(Time.get_ticks_msec() / 1000.0, 1.6) < 0.25 else 0.08
	_piloto.emission_energy_multiplier = 4.0 * on
	_baliza.light_energy = on * (0.6 + 3.0 * _noche)
