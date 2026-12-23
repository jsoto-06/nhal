extends Node3D
# Una cama de troncos. Con E se duerme en ella (hace falta techo) y pasa a ser tu punto de despertar.

const Aspecto := preload("res://arte/aspecto.gd")

var texto := "mirar.dormir"
var con_dibujo := true  # la cama grande trae el suyo


func _ready() -> void:
	add_to_group("interactuables")
	if not con_dibujo:
		return
	_dibujar()


func acostarse(jugador) -> String:
	return jugador.dormir(self)


# Un armazón de troncos con jergón de lino, almohada y manta. Mide lo mismo que antes: 1 x 2 m.
func _dibujar() -> void:
	var corteza := _tela("bark_willow_02", 0.8)
	var tabla := _tela("weathered_plank_siding", 1.0)
	var lino := _tela("rough_linen", 0.45)
	lino.albedo_color = Color("e2d6b4")
	var manta := _tela("wool_boucle", 0.4)
	manta.albedo_color = Color("7c8a4a")
	for x in [-0.46, 0.46]:
		_palo(0.055, 1.96, Vector3(x, 0.2, 0), Vector3(PI / 2.0, 0, 0), corteza)
		for z in [-0.93, 0.93]:
			var alto := 0.62 if z < 0.0 else 0.36
			_palo(0.06, alto, Vector3(x, alto / 2.0, z), Vector3.ZERO, corteza)
	_palo(0.05, 0.98, Vector3(0, 0.5, -0.93), Vector3(0, 0, PI / 2.0), corteza)
	_palo(0.05, 0.98, Vector3(0, 0.22, 0.93), Vector3(0, 0, PI / 2.0), corteza)
	_bulto(Vector3(0.86, 0.03, 1.8), Vector3(0, 0.2, 0), tabla, 0.005)
	_bulto(Vector3(0.88, 0.17, 1.8), Vector3(0, 0.29, 0), lino, 0.07)
	_bulto(Vector3(0.97, 0.15, 1.12), Vector3(0, 0.325, 0.33), manta, 0.07)
	_bulto(Vector3(1.0, 0.07, 0.24), Vector3(0, 0.395, -0.16), lino, 0.035)  # el embozo
	_bulto(Vector3(0.66, 0.15, 0.36), Vector3(0, 0.42, -0.64), lino, 0.075).rotation.x = 0.15


func _tela(textura: String, metros: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists("res://arte/texturas/%s/arm.jpg" % textura):
		Aspecto.poner_textura(m, textura, metros)
	else:  # las cortezas solo traen color y relieve
		m.albedo_texture = load("res://arte/texturas/%s/color.jpg" % textura)
		m.albedo_color = Color(1.2, 1.1, 1.0)
		m.normal_enabled = true
		m.normal_texture = load("res://arte/texturas/%s/normal.jpg" % textura)
		m.uv1_scale = Vector3(1.0, 2.0, 1.0)
	return m


func _palo(radio: float, largo: float, pos: Vector3, giro: Vector3, mat: Material) -> void:
	var c := CylinderMesh.new()
	c.top_radius = radio * 0.92
	c.bottom_radius = radio
	c.height = largo
	c.radial_segments = 10
	_pieza(c, pos, mat).rotation = giro


# Una caja blanda, de cantos redondeados.
func _bulto(tam: Vector3, pos: Vector3, mat: Material, canto: float) -> MeshInstance3D:
	const N := 14
	var dentro := tam / 2.0 - Vector3.ONE * canto
	var bola := SphereMesh.new()
	bola.radius = 1.0
	bola.height = 2.0
	bola.radial_segments = N * 2
	bola.rings = N + 1  # impar: ningún anillo cae justo en el ecuador
	var datos := bola.get_mesh_arrays()
	var puntos: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
	for i in puntos.size():
		var d := puntos[i]
		puntos[i] = Vector3(signf(d.x) * dentro.x, signf(d.y) * dentro.y, signf(d.z) * dentro.z) + d * canto
	datos[Mesh.ARRAY_VERTEX] = puntos
	datos[Mesh.ARRAY_TANGENT] = null
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos)
	return _pieza(malla, pos, mat)


func _pieza(malla: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = malla
	m.material_override = mat
	m.position = pos
	add_child(m)
	return m
