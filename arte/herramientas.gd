extends RefCounted
# Lo que se ve en la mano del personaje. Solo es aspecto: daño y desgaste siguen en objetos.json.
# El origen de cada modelo es el puño: el mango sube (+y) y el filo mira hacia delante (-z).

const Aspecto := preload("res://arte/aspecto.gd")
const NOMBRE := "herramienta"
const MADERA := Color("6b4a2e")
const CUERDA := Color("b59a6a")
const MODELOS := {"hacha_piedra": ["hacha", -PI / 2.0, 0.12, 1.0], "sable": ["sable", 0.0, 0.0, 1.0],
	"martillo": ["mazo", PI / 2.0, 0.51, 0.85]}
# Las de Superdios, de Poly Haven (CC0): lo mismo que arriba, desde qué altura del modelo está al rojo y dónde arde.
const DE_DIOS := {
	"martillo_llamas": ["martillo_dios", PI / 2.0, 0.0, 2.0, 0.4, [Vector3(0, 0.88, -0.11), Vector3(0, 0.88, 0.11)]],
	"pico_llamas": ["pico_dios", PI / 2.0, 0.1, 0.95, 0.66, [Vector3(0, 0.76, -0.2), Vector3(0, 0.82, 0.0), Vector3(0, 0.76, 0.2)]],
	"hacha_llamas": ["hacha_dios", PI, 0.0, 1.5, 0.23, [Vector3(0, 0.56, -0.13), Vector3(0, 0.6, 0.0)]]}
const PUNTAS := {"lanza": Color("8c8c90"), "lanza_hueso": Color("e6ddc4"), "lanza_concha": Color("d494a6"),
	"lanza_hierro": Color("aab2bd"), "lanza_vidrio": Color(0.66, 0.9, 0.84, 0.7), "lanza_tejedora": Color("c9a2ff")}


# Cambia lo que lleva en la mano "modelo" (nada, si ese objeto no es una herramienta).
static func poner(modelo: Node3D, id: String) -> void:
	if modelo.get_meta(NOMBRE, "") == id:
		return
	modelo.set_meta(NOMBRE, id)
	var vieja := modelo.get_node_or_null(NOMBRE)
	if vieja:
		modelo.remove_child(vieja)
		vieja.queue_free()
	var nueva := crear(id)
	if nueva:
		nueva.name = NOMBRE
		nueva.position = Vector3(0.48, 0.9, -0.12)
		modelo.add_child(nueva)
		mover(modelo, 0.0)


# "golpe" va de 1 (recién dado) a 0 (en reposo).
static func mover(modelo: Node3D, golpe: float) -> void:
	var h: Node3D = modelo.get_node_or_null(NOMBRE)
	if h:
		var reposo := -0.5 if PUNTAS.has(String(modelo.get_meta(NOMBRE, ""))) else -0.25
		h.rotation.x = reposo - 1.3 * golpe


static func crear(id: String) -> Node3D:
	var h := Node3D.new()
	if PUNTAS.has(id):
		var punta: Color = PUNTAS[id]
		_palo(h, -0.65, 1.15, 0.025)
		var cono := _cilindro(0.0, 0.065, 0.3)
		_pieza(h, cono, punta, Vector3(0, 1.3, 0), Vector3.ZERO, 0.5 if id == "lanza_tejedora" else 0.0)
		_pieza(h, _cilindro(0.036, 0.036, 0.11), CUERDA, Vector3(0, 1.12, 0))
	elif MODELOS.has(id):
		# Modelos de Poly Haven (CC0): [archivo, giro para que el filo mire delante, cuánto se sube hasta el puño, escala].
		var d: Array = MODELOS[id]
		var m: Node3D = load("res://arte/modelos/herramientas/%s/%s.gltf" % [d[0], d[0]]).instantiate()
		m.rotation.y = d[1]
		m.position.y = d[2]
		m.scale = Vector3.ONE * d[3]
		h.add_child(m)
	elif id == "pico_piedra":
		_palo(h, -0.18, 0.62, 0.03)
		for lado in [-1.0, 1.0]:
			_pieza(h, _cilindro(0.0, 0.05, 0.26), Color("80808a"), Vector3(0, 0.56, 0.13 * lado), Vector3(PI / 2.0 * lado, 0, 0))
		_pieza(h, _cilindro(0.055, 0.055, 0.09), CUERDA, Vector3(0, 0.56, 0))
	elif id in ["martillo_hierro", "martillo_tejedor"]:
		var tejedor := id == "martillo_tejedor"
		_palo(h, -0.18, 0.5, 0.03)
		var cabeza := BoxMesh.new()
		cabeza.size = Vector3(0.15, 0.17, 0.32)
		_pieza(h, cabeza, Color("b9a2e0") if tejedor else Color("7d858f"), Vector3(0, 0.52, 0), Vector3.ZERO, 0.4 if tejedor else 0.0)
	elif DE_DIOS.has(id):  # las de Superdios: no son objetos, solo se ven mientras las usas
		var d: Array = DE_DIOS[id]
		var m: Node3D = load("res://arte/modelos/herramientas/%s/%s.gltf" % [d[0], d[0]]).instantiate()
		m.rotation.y = d[1]
		m.position.y = d[2]
		m.scale = Vector3.ONE * d[3]
		var brasa := ShaderMaterial.new()
		brasa.shader = preload("res://arte/brasa.gdshader")
		brasa.set_shader_parameter("desde", d[4])
		for malla in m.find_children("*", "MeshInstance3D", true, false):
			malla.material_overlay = brasa
		h.add_child(m)
		for p in d[5]:
			var llama := Aspecto.fuego(0.13, 0.24, Vector3(0.5, 0.035, 0.01))
			llama.position = p
			h.add_child(llama)
		var luz := OmniLight3D.new()
		luz.light_color = Color("ff4020")
		luz.light_energy = 1.6
		luz.omni_range = 5.0
		luz.position.y = 0.9
		h.add_child(luz)
	else:
		h.free()
		return null
	return h


static func _palo(h: Node3D, desde: float, hasta: float, radio: float) -> void:
	_pieza(h, _cilindro(radio * 0.85, radio, hasta - desde), MADERA, Vector3(0, (desde + hasta) / 2.0, 0))


static func _cilindro(arriba: float, abajo: float, alto: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = arriba
	m.bottom_radius = abajo
	m.height = alto
	m.radial_segments = 8
	m.rings = 1
	return m


static func _pieza(h: Node3D, malla: Mesh, color: Color, pos: Vector3, giro := Vector3.ZERO, brillo := 0.0) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.1
	if brillo > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = brillo
	var m := MeshInstance3D.new()
	m.mesh = malla
	m.material_override = mat
	m.position = pos
	m.rotation = giro
	h.add_child(m)
