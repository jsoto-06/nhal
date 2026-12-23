extends Node3D
# Un cofre: guarda objetos sin límite de peso. Se abre con E.

const Inventario := preload("res://sistemas/inventario.gd")
const Aspecto := preload("res://arte/aspecto.gd")
const CAJA := preload("res://arte/modelos/cofre/old_military_crate_1k.gltf")

var inventario := Inventario.new(20)
var texto := "mirar.abrir_cofre"
var militar := false  # la caja que venía en la nave
var tumba := false  # el que queda donde mueres: sale en el mapa, la flecha lleva a él y desaparece al vaciarlo


func _ready() -> void:
	add_to_group("interactuables")
	add_child(_aspecto())
	if tumba:
		add_to_group("tumbas")
		texto = "mirar.tus_cosas"
		_baliza()
	var choque := CollisionShape3D.new()
	var caja_choque := BoxShape3D.new()
	caja_choque.size = Vector3(1.1, 0.9, 0.7)
	choque.shape = caja_choque
	choque.position.y = 0.45
	var cuerpo := StaticBody3D.new()
	cuerpo.add_child(choque)
	add_child(cuerpo)


# Un haz de luz fino y alto para encontrarlo de lejos.
func _baliza() -> void:
	var haz := MeshInstance3D.new()
	var tubo := CylinderMesh.new()
	tubo.top_radius = 0.1
	tubo.bottom_radius = 0.1
	tubo.height = 12.0
	tubo.radial_segments = 8
	tubo.rings = 1
	haz.mesh = tubo
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.45, 0.95, 0.8, 0.4)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haz.material_override = mat
	haz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haz.position.y = 6.0
	add_child(haz)


# El baúl que construyes, o la caja militar (la del principio y la que deja tu muerte), las dos de Poly Haven. El archivo de la militar trae dos (cerrada "_a" y abierta "_b"): se usa la cerrada.
func _aspecto() -> Node3D:
	if not (militar or tumba):
		return Aspecto.crear("cofre")
	var modelo: Node3D = CAJA.instantiate()
	for n in modelo.find_children("*_b", "MeshInstance3D", true, false):
		n.free()
	for n in modelo.find_children("*_a", "MeshInstance3D", true, false):
		n.position.x += 0.5  # en el archivo está medio metro a un lado
	modelo.scale = Vector3.ONE * 1.4
	return modelo
