extends Node3D
# Lo que se ve cuando una construcción se viene abajo: cada pieza se suelta, cae, levanta polvo y desaparece.
# Es solo para mirar: la pieza ya no existe para el juego (ni choca, ni se guarda) desde que pierde el apoyo.

const MAX_PIEZAS := 60   # a la vez; las demás desaparecen sin más
const MAX_POLVO := 12
const MAX_RUIDOS := 5
const GRAVEDAD := 11.0
const QUIETA := 1.6      # segundos en el suelo antes de hundirse
const RUIDOS := {"madera": ["impactPlank_medium_000", "impactPlank_medium_001", "impactPlank_medium_002"],
	"piedra": ["impactMining_000", "impactMining_001", "impactMining_002"]}

var cayendo := 0
var _polvos := 0
var _ruidos := 0


# "clave" dice qué clase de pieza es; "suelo", hasta dónde cae; "espera", lo que tarda en soltarse.
func soltar(n: Node3D, clave: Vector4i, material_de: String, suelo: float, espera: float) -> void:
	for h in n.find_children("*", "", true, false):
		if h is CollisionObject3D:
			h.collision_layer = 0
		elif h is Light3D:
			h.visible = false
		elif h is OccluderInstance3D:
			h.queue_free()
		elif h is MeshInstance3D:
			h.material_overlay = null
		if h.is_in_group("interactuables"):
			h.remove_from_group("interactuables")
	if cayendo >= MAX_PIEZAS or not is_inside_tree():
		n.queue_free()
		return
	n.reparent(self)
	cayendo += 1
	n.tree_exited.connect(func(): cayendo -= 1)
	# Paredes y columnas se tumban; lo demás cae casi plano.
	var alta := clave.w in [1, 2, 3]
	var vuelco := randf_range(1.35, 1.5) if alta else randf_range(0.08, 0.3)
	vuelco *= 1.0 if randf() < 0.5 else -1.0
	var destino := n.basis * Basis(Vector3.RIGHT, vuelco)
	var y := suelo + (0.12 if alta else 0.25)
	if clave.w in [5, 6]:  # la viga cuelga arriba de su base
		y -= 2.4
	var tarda := maxf(0.35, sqrt(2.0 * maxf(0.0, n.position.y - y) / GRAVEDAD))
	var t := n.create_tween()
	t.tween_interval(espera)
	t.tween_property(n, "position:y", minf(y, n.position.y), tarda).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(n, "quaternion", destino.get_rotation_quaternion(), tarda).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_golpe.bind(Vector3(n.position.x, suelo, n.position.z), material_de))
	t.tween_interval(QUIETA)
	t.tween_property(n, "position:y", minf(y, n.position.y) - 0.9, 0.8)
	t.tween_callback(n.queue_free)


func _golpe(donde: Vector3, material_de: String) -> void:
	polvo(donde)
	var ruta: String = "res://audio/sfx/%s.ogg" % RUIDOS["madera" if material_de == "madera" else "piedra"].pick_random()
	if _ruidos >= MAX_RUIDOS or not ResourceLoader.exists(ruta):
		return
	_ruidos += 1
	var s := AudioStreamPlayer3D.new()
	s.stream = load(ruta)
	s.bus = "Efectos"
	s.pitch_scale = randf_range(0.65, 0.85)  # más grave que al construir
	s.unit_size = 12.0
	s.max_distance = 80.0
	s.position = donde
	add_child(s)
	s.finished.connect(func():
		_ruidos -= 1
		s.queue_free())
	s.play()


func polvo(donde: Vector3) -> void:
	if _polvos >= MAX_POLVO or not is_inside_tree():
		return
	_polvos += 1
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 20
	p.lifetime = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.3, 0.1, 1.3)
	p.direction = Vector3.UP
	p.spread = 70.0
	p.gravity = Vector3(0, -0.4, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.8
	p.damping_min = 0.8
	p.damping_max = 1.2
	p.scale_amount_min = 0.7
	p.scale_amount_max = 2.2
	var tono := Gradient.new()
	tono.set_color(0, Color(0.78, 0.7, 0.58, 0.8))
	tono.set_color(1, Color(0.78, 0.7, 0.58, 0.0))
	p.color_ramp = tono
	var bola := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _nube()
	bola.material = mat
	p.mesh = bola
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = donde + Vector3(0, 0.2, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0, false).timeout.connect(func():
		if is_instance_valid(p):
			_polvos -= 1
			p.queue_free())


# Una mancha redonda que se difumina hacia el borde.
static var _mancha: GradientTexture2D
static func _nube() -> Texture2D:
	if _mancha == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_mancha = GradientTexture2D.new()
		_mancha.gradient = g
		_mancha.width = 64
		_mancha.height = 64
		_mancha.fill = GradientTexture2D.FILL_RADIAL
		_mancha.fill_from = Vector2(0.5, 0.5)
		_mancha.fill_to = Vector2(1.0, 0.5)
	return _mancha
