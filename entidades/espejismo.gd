extends "res://entidades/guardian.gd"
# Espejismo, el guardián del desierto. No se le ve: solo su reflejo en el vidrio que rodea el nodo.
# Fuera del vidrio no hay reflejo. Tras cada carga se desvanece y aparece en otro sitio.

const VIDRIO := 16.0   # radio del suelo de vidrio

var _reflejo: Node3D
var _mat: StandardMaterial3D
var _vidrio: StandardMaterial3D
var _sombra: Monstruo
var _visto := 0.0      # lo que le queda de dejarse ver


func puede_salir() -> bool:
	return mundo.historia.misiones.hechos.has("nodo3")


func cambiar(nuevo: String) -> void:
	var cargaba := estado == "embestir"
	if nuevo == "concha":  # no se esconde: ya es invisible
		nuevo = "aviso"
	super.cambiar(nuevo)
	if cargaba and nuevo == "perseguir":
		var salto := Vector3(randf_range(6.0, 11.0), 0, 0).rotated(Vector3.UP, randf() * TAU)
		global_position = hogar + salto


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_visto = 0.8 if _rojo > 0.0 else _visto - delta  # al golpearle se deja ver un instante
	_modelo.visible = _visto > 0.0
	_vidrio.albedo_color = Color(1.0, 0.35, 0.25, 0.4) if _rojo > 0.0 else Color(0.75, 0.93, 1.0, 0.16)
	var v: Vector3 = global_position - hogar
	_reflejo.visible = estado != "escondido" and Vector2(v.x, v.z).length() < VIDRIO
	if _reflejo.visible:
		_reflejo.rotation.y = rotation.y
		_sombra.mover(delta, estado, info["andar"], tiempo)
		_reflejo.global_position = Vector3(global_position.x, hogar.y - 0.15, global_position.z)
		_mat.albedo_color = Color(1.0, 0.3, 0.2, 0.85) if estado == "aviso" else Color(0.05, 0.08, 0.22, 0.9)


func morir() -> void:
	mundo.fauna.espejismo_vencido = true
	mundo.fauna.retirar(self)
	var i := 0
	for id in info["botin"]:
		mundo.tirar(id, info["botin"][id], global_position + Vector3(i * 0.8, 0, 0))
		i += 1


static func vidrio() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.93, 1.0, 0.16)
	m.roughness = 0.02
	m.metallic = 0.0
	m.metallic_specular = 1.0
	m.rim_enabled = true
	m.rim = 0.4
	m.refraction_enabled = true
	m.refraction_scale = 0.06
	return m


func _crear_modelo() -> void:
	_vidrio = vidrio()
	_cuerpo = Monstruo.new(especie, _vidrio)
	_modelo.add_child(_cuerpo)
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# El reflejo: su misma figura, aplastada y tumbada sobre el vidrio hacia -z.
	_reflejo = Node3D.new()
	add_child(_reflejo)
	_reflejo.top_level = true
	_sombra = Monstruo.new(especie, _mat)
	_sombra.basis = Basis(Vector3.RIGHT, -PI / 2.0) * Basis.from_scale(Vector3(1.0, 1.0, 0.03))
	_sombra.position.z = 1.5
	_reflejo.add_child(_sombra)
	_reflejo.visible = false
