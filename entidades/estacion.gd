extends Node3D
# Una estación de fabricación colocada en el mundo: "hoguera" o "mesa". Se usa estando cerca (a 4 m o menos).

const Aspecto := preload("res://arte/aspecto.gd")
const Ruinas := preload("res://arte/ruinas.gd")
const ALCANCE := 4.0

var tipo := "mesa"
var _luz: OmniLight3D


func iniciar(t: String) -> void:
	tipo = t


func _ready() -> void:
	add_to_group("estaciones")
	if tipo == "hoguera":
		_hoguera()
	else:
		_mesa()


func _mesa() -> void:
	add_child(Aspecto.crear("mesa_trabajo"))
	var cuerpo := StaticBody3D.new()
	var choque := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(1.6, 1.0, 0.9)
	choque.shape = forma
	choque.position.y = 0.5
	cuerpo.add_child(choque)
	add_child(cuerpo)


func _hoguera() -> void:
	add_child(Aspecto.crear("hoguera", "piedra"))
	var corteza := StandardMaterial3D.new()
	corteza.albedo_texture = load("res://arte/texturas/pine_bark/color.jpg")
	corteza.albedo_color = Color(0.7, 0.62, 0.58)  # medio quemada
	corteza.normal_enabled = true
	corteza.normal_texture = load("res://arte/texturas/pine_bark/normal.jpg")
	corteza.uv1_scale = Vector3(1.0, 2.0, 1.0)
	for i in 5:  # apoyados unos en otros, en punta
		var l := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.045
		c.bottom_radius = 0.07
		c.height = 0.75
		c.radial_segments = 9
		l.mesh = c
		l.material_override = corteza
		var a := i * TAU / 5.0 + 0.3
		l.basis = Basis(Vector3(-sin(a), 0, cos(a)), 0.85)
		l.position = Vector3(cos(a) * 0.24, 0.26, sin(a) * 0.24)
		add_child(l)
	var brasas := MeshInstance3D.new()
	var monton := SphereMesh.new()
	monton.radius = 0.24
	monton.height = 0.1
	brasas.mesh = monton
	var ascua := Ruinas.cristal(Color("ff3a08"), 2.2)
	ascua.uv1_scale = Vector3.ONE * 3.0
	ascua.albedo_color = Color("2a1810")
	ascua.metallic = 0.0
	ascua.roughness = 1.0
	ascua.rim_enabled = false
	brasas.material_override = ascua
	brasas.position.y = 0.04
	add_child(brasas)
	var llama := Aspecto.fuego(0.75, 1.05)
	llama.position.y = 0.08
	add_child(llama)
	_luz = OmniLight3D.new()
	_luz.light_color = Color("ff9a4d")
	_luz.omni_range = 12.0
	_luz.position.y = 1.0
	add_child(_luz)


func _process(_delta: float) -> void:
	if _luz:
		_luz.light_energy = 2.2 + 0.5 * sin(Time.get_ticks_msec() / 90.0) + 0.3 * sin(Time.get_ticks_msec() / 37.0)
