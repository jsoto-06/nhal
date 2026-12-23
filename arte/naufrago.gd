extends Node3D
# El cuerpo del jugador: un náufrago con traje, casco y mochila. Cuerpo y animaciones de Quaternius (CC0);
# el traje se pinta aquí, por zonas. Mira hacia -z, como el resto del juego. Solo es aspecto: el choque no cambia.

const Herramientas := preload("res://arte/herramientas.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Ruinas := preload("res://arte/ruinas.gd")
const Ropa := preload("res://arte/ropa.gd")
const BUCLES := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd", "Swim_Idle", "Swim_Fwd", "Jump"]
const OSCURO := Color("262b30")
const RAYA := Color("e8892f")

var agachado := false
var nadando := false
var en_aire := false
var golpes := 0  # cuántos ha dado: en red se envía para que los demás vean el gesto

var _ropa: Array = []          # lo que lleva puesto, y las mallas que lo enseñan
var _mallas: Array = []
var _tintes: Array = []
var _piel: Skin
var _traje_malla: MeshInstance3D
var _traje_entero: ArrayMesh
var _bolsa: Node3D             # la mochila de lona de siempre: se quita si lleva otra cosa a la espalda
var _pecho: Node3D
var _luz: OmniLight3D          # la del yelmo tejedor
var _vuelo := 0.2             # cuánto se levanta la capa
var _anim: AnimationPlayer
var _cuerpo: Node3D
var _esqueleto: Skeleton3D
var _antes := Vector3.INF
var _rapidez := 0.0
var _atacando := 0.0


static func crear(color: Color) -> Node3D:
	var yo: Node3D = load("res://arte/naufrago.gd").new()
	yo._montar(color)
	return yo


func _montar(color: Color) -> void:
	var cuerpo: Node3D = load("res://arte/modelos/naufrago/cuerpo.gltf").instantiate()
	cuerpo.rotation.y = PI
	add_child(cuerpo)
	_cuerpo = cuerpo
	_esqueleto = cuerpo.find_children("*", "Skeleton3D", true, false)[0]
	for m in cuerpo.find_children("*", "MeshInstance3D", true, false):
		if m.name == "SuperHero_Male":
			m.mesh = _traje(m.mesh, color)
			_traje_malla = m
			_traje_entero = m.mesh
		else:
			m.visible = false  # ojos y cejas: van dentro del casco

	var casco := _hueso("Head")
	var bola := SphereMesh.new()
	bola.radius = 0.175
	bola.height = 0.36
	_pieza(casco, bola, color.lightened(0.55), Vector3(0, 1.69, 0.015), 0.45)
	var visor := SphereMesh.new()
	visor.radius = 0.135
	visor.height = 0.2
	_pieza(casco, visor, Color("0d1c22"), Vector3(0, 1.69, 0.075), 0.08, 0.7)
	_pieza(casco, _caja(0.04, 0.04, 0.04), RAYA, Vector3(0.175, 1.69, 0.0))
	_bolsa = _hueso("spine_03")
	_mochila(_bolsa)
	_pecho = _hueso("spine_03")
	_pieza(_pecho, _caja(0.09, 0.09, 0.03), Color("5fe0d0"), Vector3(0.08, 1.38, 0.135))
	_piel = Ropa.preparar(_esqueleto, _traje_malla)

	_anim = AnimationPlayer.new()
	cuerpo.add_child(_anim)
	_anim.add_animation_library("", _animaciones(_esqueleto))
	_anim.playback_default_blend_time = 0.18
	_anim.play("Idle")


# Pone encima del traje las prendas de la lista (y quita las que ya no están). "tintes": el de cada una, en su orden.
func vestir(prendas: Array, tintes := []) -> void:
	if prendas == _ropa and tintes == _tintes:
		return
	_ropa = prendas.duplicate()
	_tintes = tintes.duplicate()
	for m in _mallas:
		m.queue_free()
	_mallas.clear()
	var zonas := []
	_bolsa.visible = true
	_pecho.visible = true
	for i in prendas.size():
		var id: String = prendas[i]
		if not Ropa.existe(id):
			continue
		var m := Ropa.crear(Ropa.forma(id, prendas), _piel, tintes[i] if i < tintes.size() else 0)
		_esqueleto.add_child(m)
		m.skeleton = NodePath("..")
		_mallas.append(m)
		if Ropa.TAPA.has(id):
			zonas.append_array(Ropa.TAPA[id])
		if Objetos.hueco(id) == "espalda":
			_bolsa.visible = false
		if Objetos.hueco(id) in ["torso", "espalda"]:
			_pecho.visible = false
	_traje_malla.mesh = _sin_tapado(_traje_entero, zonas)
	var alcance := Objetos.sumar(prendas, "luz")
	if alcance > 0.0 and _luz == null:
		_luz = OmniLight3D.new()
		_luz.light_color = Color("e4dcff")
		_luz.light_energy = 1.3
		_luz.position = Vector3(0, 1.85, 0.35)
		_hueso("Head").add_child(_luz)
	if _luz:
		_luz.visible = alcance > 0.0
		_luz.omni_range = alcance


# El traje sin lo que tapa del todo la ropa, para que no asome al moverse.
static func _sin_tapado(malla: ArrayMesh, zonas: Array) -> ArrayMesh:
	if zonas.is_empty():
		return malla
	var datos := malla.surface_get_arrays(0)
	var v: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
	var quedan := PackedInt32Array()
	var ind: PackedInt32Array = datos[Mesh.ARRAY_INDEX]
	for t in range(0, ind.size(), 3):
		var tapado := true
		for k in 3:  # cada esquina, bajo alguna prenda (no tiene por qué ser la misma)
			var p := v[ind[t + k]]
			tapado = tapado and zonas.any(func(z): return p.y > z[0] and p.y < z[1] and absf(p.x) >= z[2] and absf(p.x) < z[3])
		if not tapado:
			quedan.append_array(ind.slice(t, t + 3))
	if quedan.is_empty():
		return malla
	datos[Mesh.ARRAY_INDEX] = quedan
	return _con_material(datos, malla.surface_get_material(0))


static func _con_material(datos: Array, mat: Material) -> ArrayMesh:
	var nueva := ArrayMesh.new()
	var formato := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if datos[Mesh.ARRAY_BONES].size() == datos[Mesh.ARRAY_VERTEX].size() * 8 else 0
	nueva.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos, [], {}, formato)
	nueva.surface_set_material(0, mat)
	return nueva


# La capa cuelga recta, se levanta con la velocidad y descansa en la espalda si esta se inclina más.
func _mover_capa(delta: float) -> void:
	var quiere := 1.35 if nadando else 0.2 + clampf(_rapidez / 8.0, 0.0, 1.0) * 0.7 + (0.25 if agachado else 0.0)
	_vuelo = lerpf(_vuelo, quiere, minf(1.0, delta * 5.0))
	var onda := sin(Time.get_ticks_msec() * 0.001 * (2.0 + _rapidez)) * (0.02 + _vuelo * 0.06)
	for i in 2:
		var e := _esqueleto.find_bone("spine_03" if i == 0 else "spine_01")
		var espalda := _esqueleto.get_bone_global_pose(e).basis * _esqueleto.get_bone_global_rest(e).basis.inverse()
		var rumbo := atan2(espalda.z.x, espalda.z.z)
		var inclinada := atan2(espalda.y.dot(Vector3(sin(rumbo), 0, cos(rumbo))), espalda.y.y)
		var h := _esqueleto.find_bone(Ropa.HUESOS_CAPA[i])
		var padre := _esqueleto.get_bone_global_pose(_esqueleto.get_bone_parent(h)).basis.get_rotation_quaternion()
		var giro := Quaternion(Vector3.UP, rumbo) * Quaternion(Vector3.RIGHT, maxf(_vuelo * (1.0 + i * 0.25), inclinada + 0.12) + onda * (1.0 + i))
		_esqueleto.set_bone_pose_rotation(h, padre.inverse() * giro)


# Mochila de expedición: saco de lona, tapa con correas, bolsillos, cantimplora y manta enrollada arriba.
func _mochila(espalda: Node3D) -> void:
	var lona := Color("66683f")
	var cuero := Color("43301f")
	var hebilla := Color("b9b4a4")
	_pieza(espalda, Ruinas.tallado([[0.0, 0.13], [0.06, 0.185], [0.32, 0.18], [0.42, 0.13]], 8, 1500, 0.004, 0.0, 0.55), lona, Vector3(0, 1.06, -0.23))
	_pieza(espalda, Ruinas.tallado([[0.0, 0.192], [0.07, 0.185], [0.12, 0.11]], 8, 1501, 0.003, 0.0, 0.62), lona.darkened(0.22), Vector3(0, 1.38, -0.235))
	_pieza(espalda, Ruinas.tallado([[0.0, 0.08], [0.03, 0.105], [0.15, 0.1], [0.18, 0.075]], 8, 1502, 0.003, 0.0, 0.45), lona.lightened(0.1), Vector3(0, 1.09, -0.335))
	for x in [-1.0, 1.0]:
		_pieza(espalda, _caja(0.035, 0.3, 0.014), cuero, Vector3(x * 0.075, 1.33, -0.352))
		_pieza(espalda, _caja(0.055, 0.04, 0.02), hebilla, Vector3(x * 0.075, 1.29, -0.358), 0.35, 0.8)
	_pieza(espalda, Ruinas.tallado([[0.0, 0.045], [0.02, 0.06], [0.16, 0.055], [0.19, 0.03]], 6, 1503, 0.002), cuero.lightened(0.15), Vector3(-0.2, 1.11, -0.23))
	_pieza(espalda, Ruinas.tallado([[0.0, 0.05], [0.02, 0.062], [0.14, 0.062], [0.17, 0.02]], 10, 1504, 0.0), Color("7d8a86"), Vector3(0.21, 1.12, -0.23), 0.35, 0.6)
	_pieza(espalda, _caja(0.035, 0.04, 0.035), cuero, Vector3(0.21, 1.31, -0.23))
	var manta := CylinderMesh.new()
	manta.top_radius = 0.075
	manta.bottom_radius = 0.075
	manta.height = 0.42
	manta.radial_segments = 10
	var rollo := Node3D.new()
	rollo.position = Vector3(0, 1.55, -0.25)
	rollo.rotation.z = PI / 2.0
	espalda.add_child(rollo)
	_pieza(rollo, manta, RAYA.darkened(0.15), Vector3.ZERO, 0.95)
	for y in [-0.12, 0.12]:
		var cinta := manta.duplicate()
		cinta.top_radius = 0.079
		cinta.bottom_radius = 0.079
		cinta.height = 0.03
		_pieza(rollo, cinta, cuero, Vector3(0, y, 0))


# Las animaciones vienen con un maniquí algo distinto: se usan sus giros, y la altura de la cadera se ajusta.
static func _animaciones(esqueleto: Skeleton3D) -> AnimationLibrary:
	var origen: Node = load("res://arte/modelos/naufrago/animaciones.glb").instantiate()
	var fuente: AnimationPlayer = origen.find_children("*", "AnimationPlayer", true, false)[0]
	var suyo: Skeleton3D = origen.find_children("*", "Skeleton3D", true, false)[0]
	var alto := esqueleto.get_bone_rest(esqueleto.find_bone("pelvis")).origin.length() / suyo.get_bone_rest(suyo.find_bone("pelvis")).origin.length()
	var libreria := AnimationLibrary.new()
	for nombre in BUCLES + ["Sword_Attack", "Punch_Jab"]:
		var a: Animation = fuente.get_animation(nombre).duplicate()
		a.loop_mode = Animation.LOOP_LINEAR if nombre in BUCLES else Animation.LOOP_NONE
		for i in range(a.get_track_count() - 1, -1, -1):
			var cadera := str(a.track_get_path(i)).ends_with(":pelvis")
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D and cadera:
				for k in a.track_get_key_count(i):
					a.track_set_key_value(i, k, a.track_get_key_value(i, k) * alto)
			elif a.track_get_type(i) != Animation.TYPE_ROTATION_3D:
				a.remove_track(i)
		libreria.add_animation(nombre, a)
	origen.free()
	return libreria


# Copia la malla del cuerpo, la engorda un poco (es un traje) y le pinta las zonas.
static func _traje(malla: Mesh, color: Color) -> ArrayMesh:
	var datos := malla.surface_get_arrays(0)
	var v: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = datos[Mesh.ARRAY_NORMAL]
	var colores := PackedColorArray()
	colores.resize(v.size())
	for i in v.size():
		var p := v[i]
		var c := color
		if p.y < 0.3 or absf(p.x) > 0.66 or (p.y > 1.5 and absf(p.x) < 0.2):
			c = OSCURO  # botas, guantes y cuello
		elif (p.y > 0.96 and p.y < 1.03) or (absf(p.x) > 0.34 and absf(p.x) < 0.38) or (p.y > 0.5 and p.y < 0.56):
			c = RAYA
		elif p.y > 0.9 and p.y < 0.96:
			c = OSCURO
		colores[i] = c
		if p.y < 1.55:
			v[i] = p + n[i] * 0.014
	datos[Mesh.ARRAY_VERTEX] = v
	datos[Mesh.ARRAY_COLOR] = colores
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.75
	return _con_material(datos, mat)


func _hueso(nombre: String) -> Node3D:
	var enganche := BoneAttachment3D.new()
	enganche.bone_name = nombre
	_esqueleto.add_child(enganche)
	# Dentro del hueso se coloca con las medidas del cuerpo en reposo.
	var dentro := Node3D.new()
	dentro.transform = _esqueleto.get_bone_global_rest(_esqueleto.find_bone(nombre)).affine_inverse()
	enganche.add_child(dentro)
	return dentro


static func _caja(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


static func _pieza(padre: Node3D, malla: Mesh, color: Color, pos: Vector3, rugoso := 0.75, metal := 0.0) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rugoso
	mat.metallic = metal
	var m := MeshInstance3D.new()
	m.mesh = malla
	m.material_override = mat
	m.position = pos
	padre.add_child(m)


# El golpe: un tajo si lleva algo en la mano, un puñetazo si no.
func golpear() -> void:
	if _anim == null:
		return
	golpes += 1
	_atacando = 0.45
	var nombre := "Sword_Attack" if has_node(Herramientas.NOMBRE) else "Punch_Jab"
	_anim.speed_scale = 1.0
	_anim.stop()
	_anim.play(nombre, 0.08, _anim.get_animation(nombre).length / _atacando)


func _process(delta: float) -> void:
	var ahora := global_position
	if _antes != Vector3.INF and delta > 0.0:
		var andado := Vector2(ahora.x - _antes.x, ahora.z - _antes.z).length() / delta
		_rapidez = lerpf(_rapidez, minf(andado, 12.0), minf(1.0, delta * 12.0))
	_antes = ahora
	# Al nadar el cuerpo va tumbado: se sube hasta la superficie.
	_cuerpo.position.y = lerpf(_cuerpo.position.y, 0.75 if nadando else 0.0, minf(1.0, delta * 8.0))
	_atacando -= delta
	if _atacando <= 0.0:
		_animar()
	var h: Node3D = get_node_or_null(Herramientas.NOMBRE)
	if _bolsa and not _bolsa.visible:
		_mover_capa(delta)
	if h:  # la herramienta va en el puño derecho
		var mano := _esqueleto.find_bone("middle_01_r")
		h.position = to_local(_esqueleto.global_transform * _esqueleto.get_bone_global_pose(mano).origin)


func _animar() -> void:
	var quieto := _rapidez < 0.4
	var nombre := "Idle"
	var ritmo := 1.0
	if nadando:
		nombre = "Swim_Idle" if quieto else "Swim_Fwd"
	elif agachado:
		nombre = "Crouch_Idle" if quieto else "Crouch_Fwd"
		ritmo = 1.0 if quieto else clampf(_rapidez / 2.0, 0.6, 1.6)
	elif en_aire:
		nombre = "Jump"
	elif not quieto:
		# De paseo (herido o vadeando), trote o carrera, con el paso al ritmo de lo que se avanza.
		if _rapidez < 2.5:
			nombre = "Walk"
			ritmo = clampf(_rapidez / 1.5, 0.6, 1.6)
		elif _rapidez < 6.0:
			nombre = "Jog_Fwd"
			ritmo = clampf(_rapidez / 4.0, 0.7, 1.4)
		else:
			nombre = "Sprint"
			ritmo = clampf(_rapidez / 7.0, 0.8, 1.3)
	if _anim.current_animation != nombre:
		_anim.play(nombre)
	_anim.speed_scale = ritmo
