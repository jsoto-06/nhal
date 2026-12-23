extends RefCounted
# La ruina de los Tejedores, la consola de MERA y los campamentos con diario.
# Solo es el dibujo: van donde estaban las cajas de antes, sin choque, y no cambian nada del juego.

const PIEDRA := Color("e6e2ee")
const MADERA := Color("6e5138")

static var _materiales := {}
static var _color_gris: Texture2D
static var _chapa: ShaderMaterial


# La textura es marrón: se le quita casi todo el color para que la piedra tejedora sea gris violácea.
static func _gris() -> Texture2D:
	if _color_gris == null:
		var img: Image = load("res://arte/texturas/rock_face_03/color.jpg").get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGB8)
		img.adjust_bcs(1.35, 1.0, 0.15)
		img.generate_mipmaps()
		_color_gris = ImageTexture.create_from_image(img)
	return _color_gris


# Piedra con textura y relieve (rock_face_03, de Poly Haven), proyectada para que no se estire.
static func piedra(tinte := PIEDRA) -> StandardMaterial3D:
	if not _materiales.has(tinte):
		var m := StandardMaterial3D.new()
		m.albedo_color = tinte
		m.albedo_texture = _gris()
		m.normal_enabled = true
		m.normal_texture = load("res://arte/texturas/rock_face_03/normal.jpg")
		var arm: Texture2D = load("res://arte/texturas/rock_face_03/arm.jpg")
		m.ao_enabled = true
		m.ao_texture = arm
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.55
		_materiales[tinte] = m
	return _materiales[tinte]


static func liso(color: Color, rugoso := 0.8, metal := 0.0, brillo := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rugoso
	m.metallic = metal
	if brillo > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = brillo
	return m


# Cristal que brilla por dentro: las grietas de un mármol real (marble_cliff_05) dejan pasar más o menos luz.
static func cristal(color: Color, brillo: float) -> StandardMaterial3D:
	var m := liso(color, 0.08, 0.55, brillo * 0.4)  # con más brillo se queda en un color plano y no se ven las facetas
	m.albedo_texture = load("res://arte/texturas/marble_cliff_05/color.jpg")
	m.emission_texture = m.albedo_texture
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.normal_enabled = true
	m.normal_texture = load("res://arte/texturas/marble_cliff_05/normal.jpg")
	m.normal_scale = 0.35
	m.rim_enabled = true
	m.rim = 0.8
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.6
	return m


# La llanura de vidrio: agrietada, de borde irregular y con el cielo reflejado.
static func vidrio(padre: Node3D, radio: float) -> void:
	var m := liso(Color("8fc8c4"), 0.07, 0.6)
	m.albedo_texture = load("res://arte/texturas/cracked_concrete/color.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://arte/texturas/cracked_concrete/normal.jpg")
	m.normal_scale = 0.6
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.22
	pieza(padre, tallado([[-0.05, radio], [0.05, radio - 0.1]], 40, 640, 0.5), m)


static func pieza(padre: Node3D, malla: Mesh, mat: Material, pos := Vector3.ZERO, giro := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = malla
	n.material_override = mat
	n.position = pos
	n.rotation = giro
	padre.add_child(n)
	return n


static func _caja(tam: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = tam
	return m


static func _cilindro(radio: float, alto: float, arriba := -1.0) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = radio
	m.top_radius = radio if arriba < 0.0 else arriba
	m.height = alto
	m.radial_segments = 14
	m.rings = 1
	return m


# Un bloque de piedra por anillos [altura, radio]: caras planas, desgaste al azar y, si se quiere, la punta rota.
# "fondo" lo aplasta de delante atrás y "estrias" le marca acanaladuras.
static func tallado(anillos: Array, lados: int, semilla: int, desgaste := 0.05, rotura := 0.0, fondo := 1.0, estrias := 0.0) -> ArrayMesh:
	var azar := RandomNumberGenerator.new()
	azar.seed = semilla
	var filas: Array = []
	for i in anillos.size():
		var fila := PackedVector3Array()
		for k in lados:
			var a := (k + 0.5) * TAU / lados
			var r: float = anillos[i][1] * (1.0 - (estrias if k % 2 == 0 else 0.0)) + azar.randf_range(-desgaste, desgaste)
			var y: float = anillos[i][0]
			if i == anillos.size() - 1:
				y -= azar.randf() * rotura
			fila.append(Vector3(cos(a) * r, y, sin(a) * r * fondo))
		filas.append(fila)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	for i in filas.size() - 1:
		for k in lados:
			var j := (k + 1) % lados
			for v in [filas[i][j], filas[i + 1][j], filas[i + 1][k], filas[i][j], filas[i + 1][k], filas[i][k]]:
				s.add_vertex(v)
	var alta: PackedVector3Array = filas[filas.size() - 1]
	var centro := Vector3.ZERO
	for v in alta:
		centro += v / lados
	for k in lados:
		for v in [centro, alta[k], alta[(k + 1) % lados]]:
			s.add_vertex(v)
	s.generate_normals()
	return s.commit()


# --- La ruina ---

static func columna(padre: Node3D, alto: float, n: int) -> void:
	var p := piedra()
	pieza(padre, tallado([[-0.3, 0.82], [0.22, 0.8]], 8, n, 0.03), p)
	pieza(padre, tallado([[0.2, 0.62], [0.42, 0.56]], 14, n + 1, 0.02), p)
	pieza(padre, tallado([[0.4, 0.48], [alto * 0.5, 0.45], [alto, 0.42]], 16, n + 2, 0.015, 0.55, 1.0, 0.1), p)
	# Un tambor caído al pie.
	var a := n * 2.4
	pieza(padre, tallado([[-0.45, 0.4], [0.45, 0.4]], 14, n + 3, 0.02, 0.2, 1.0, 0.1), p,
		Vector3(cos(a) * 1.3, 0.3, sin(a) * 1.3), Vector3(PI / 2.0, a, 0.0))


static func losa(padre: Node3D) -> void:
	pieza(padre, tallado([[-0.1, 1.15], [0.14, 1.05]], 8, 40, 0.03, 0.0, 0.45), piedra())
	var cara := Node3D.new()
	cara.rotation.x = -0.18
	cara.position = Vector3(0, 0.1, 0)
	padre.add_child(cara)
	pieza(cara, tallado([[0.0, 0.92], [0.82, 0.9], [1.05, 0.62]], 4, 41, 0.025, 0.06, 0.2), piedra(Color("c4bdd2")))
	var tinta := liso(Color("4fe3c8"), 0.6, 0.0, 0.7)
	var azar := RandomNumberGenerator.new()
	azar.seed = 42
	for fila in 5:  # renglones de escritura tejedora
		var x := -0.5
		while x < 0.48:
			var ancho := azar.randf_range(0.03, 0.11)
			pieza(cara, _caja(Vector3(ancho, 0.025 if azar.randf() < 0.7 else 0.07, 0.01)), tinta, Vector3(x + ancho / 2.0, 0.8 - fila * 0.13, 0.135))
			x += ancho + 0.035


# Una de las tres piedras que hay que tocar en orden. Devuelve su símbolo, que es lo que se enciende.
static func monolito(padre: Node3D, nombre: String, color: Color) -> MeshInstance3D:
	pieza(padre, tallado([[-0.15, 0.7], [0.14, 0.64]], 8, nombre.hash() % 997, 0.03, 0.0, 0.8), piedra())
	pieza(padre, tallado([[0.1, 0.55], [1.2, 0.5], [1.62, 0.36], [1.8, 0.12]], 6, nombre.hash() % 991, 0.02, 0.0, 0.62), piedra(Color("c4bdd2")))
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_normal(Vector3.BACK)
	var trazos: Array = []
	match nombre:
		"Raíz":
			trazos = [[Vector2(0, 0.24), Vector2(0, -0.04)], [Vector2(0, -0.04), Vector2(-0.16, -0.24)], [Vector2(0, -0.04), Vector2(0.16, -0.24)],
				[Vector2(0, -0.04), Vector2(0, -0.26)], [Vector2(0, 0.1), Vector2(-0.14, 0.2)], [Vector2(0, 0.1), Vector2(0.14, 0.2)]]
		"Ola":
			for y in [0.09, -0.09]:
				for i in 8:
					var x0 := -0.2 + i * 0.05
					trazos.append([Vector2(x0, y + sin(i * TAU / 8.0) * 0.07), Vector2(x0 + 0.05, y + sin((i + 1) * TAU / 8.0) * 0.07)])
		"Sol":
			for i in 10:
				var a := i * TAU / 10.0
				var b := (i + 1) * TAU / 10.0
				trazos.append([Vector2(cos(a), sin(a)) * 0.11, Vector2(cos(b), sin(b)) * 0.11])
				if i % 2 == 0:
					trazos.append([Vector2(cos(a), sin(a)) * 0.16, Vector2(cos(a), sin(a)) * 0.25])
	for t in trazos:
		var lado: Vector2 = (t[1] - t[0]).orthogonal().normalized() * 0.018
		for v in [t[0] + lado, t[1] + lado, t[1] - lado, t[0] + lado, t[1] - lado, t[0] - lado]:
			s.add_vertex(Vector3(v.x, v.y, 0))
	var mat := liso(color, 0.5, 0.0, 0.4)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return pieza(padre, s.commit(), mat, Vector3(0, 0.95, 0.35))


# --- La consola de MERA ---

static func consola(padre: Node3D) -> void:
	var restos = load("res://arte/restos.gd")
	var chapa_ := restos.metal_pintado(0.0, 0.45) as ShaderMaterial
	var naranja := restos.metal_pintado(0.0, 0.5, Color("d07a3c")) as ShaderMaterial
	var hierro := restos.con_textura("metal_plate_02", 0.6, Color(1.5, 1.6, 1.75)) as StandardMaterial3D
	var goma := liso(Color("17191b"), 0.75)
	# Pie: una placa atornillada, tres patas y el poste.
	pieza(padre, _cilindro(0.3, 0.05, 0.28), hierro, Vector3(0, 0.03, 0))
	for i in 3:
		var a := i * TAU / 3.0 + PI / 6.0
		pieza(padre, _caja(Vector3(0.07, 0.05, 0.36)), hierro, Vector3(sin(a) * 0.27, 0.05, cos(a) * 0.27), Vector3(0.12, a, 0))
		pieza(padre, _cilindro(0.07, 0.03), goma, Vector3(sin(a) * 0.45, 0.02, cos(a) * 0.45))
	pieza(padre, _cilindro(0.055, 0.95), hierro, Vector3(0, 0.5, -0.06))
	pieza(padre, _cilindro(0.085, 0.1, 0.06), hierro, Vector3(0, 0.1, -0.06))
	# El instrumento de la nave, atornillado al poste.
	var aparato: Node3D = restos.INSTRUMENTO.instantiate()
	aparato.position = Vector3(0, 0.62, 0.06)
	padre.add_child(aparato)
	pieza(padre, _caja(Vector3(0.44, 0.03, 0.2)), hierro, Vector3(0, 0.475, 0.06))
	# La cabeza, con la pantalla hundida bajo una visera.
	var cabeza := Node3D.new()
	cabeza.position = Vector3(0, 1.02, 0.02)
	cabeza.rotation.x = -0.3
	padre.add_child(cabeza)
	pieza(cabeza, _caja(Vector3(0.62, 0.42, 0.13)), chapa_, Vector3(0, 0, -0.02))
	pieza(cabeza, _caja(Vector3(0.5, 0.32, 0.08)), chapa_, Vector3(0, 0, -0.11))
	for i in 5:  # rejilla de ventilación, por detrás
		pieza(cabeza, _caja(Vector3(0.36, 0.018, 0.02)), goma, Vector3(0, -0.09 + i * 0.045, -0.145))
	for y in [-0.2, 0.2]:
		pieza(cabeza, _caja(Vector3(0.66, 0.05, 0.17)), naranja if y > 0.0 else chapa_, Vector3(0, y, 0))
	for x in [-0.305, 0.305]:
		pieza(cabeza, _caja(Vector3(0.05, 0.42, 0.17)), chapa_, Vector3(x, 0, 0))
		for y in [-0.2, 0.2]:
			pieza(cabeza, _cilindro(0.013, 0.012), hierro, Vector3(x, y, 0.09), Vector3(PI / 2.0, 0, 0))
	pieza(cabeza, _caja(Vector3(0.66, 0.018, 0.14)), hierro, Vector3(0, 0.222, 0.13), Vector3(0.12, 0, 0))
	pieza(cabeza, _caja(Vector3(0.56, 0.35, 0.02)), goma, Vector3(0, 0, 0.045))
	var cristal := ShaderMaterial.new()
	cristal.shader = preload("res://arte/pantalla.gdshader")
	pieza(cabeza, _caja(Vector3(0.5, 0.29, 0.02)), cristal, Vector3(0, 0.01, 0.05))
	var texto := Label3D.new()
	texto.text = "consola.pantalla"
	texto.font_size = 48
	texto.pixel_size = 0.0008
	texto.outline_size = 0
	texto.line_spacing = -6.0
	texto.modulate = Color("8dffe6")
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	texto.position = Vector3(-0.21, 0.01, 0.062)
	cabeza.add_child(texto)
	for i in 3:
		pieza(cabeza, _cilindro(0.011, 0.02), liso([Color("4fe38a"), Color("e8b35a"), Color("e8b35a")][i], 0.4, 0.0, 1.2), Vector3(0.16 + i * 0.045, -0.2, 0.09), Vector3(PI / 2.0, 0, 0))
	# Antena, con su muelle y su piloto.
	pieza(padre, _cilindro(0.028, 0.12), goma, Vector3(0.27, 1.22, -0.07), Vector3(0, 0, -0.08))
	pieza(padre, _cilindro(0.006, 0.7, 0.009), hierro, Vector3(0.3, 1.6, -0.07), Vector3(0, 0, -0.08))
	var piloto := SphereMesh.new()
	piloto.radius = 0.022
	piloto.height = 0.044
	pieza(padre, piloto, liso(Color("d8354f"), 0.4, 0.0, 1.5), Vector3(0.328, 1.96, -0.07))
	# El cable: baja del aparato y serpentea por el suelo.
	var puntos := [Vector3(0.08, 0.95, -0.13), Vector3(0.12, 0.7, -0.16), Vector3(0.1, 0.35, -0.13), Vector3(0.14, 0.08, -0.2)]
	for i in 15:
		puntos.append(Vector3(0.2 + i * 0.14, 0.02, -0.25 - sin(i * 0.42) * 0.25))
	for i in puntos.size() - 1:
		var a: Vector3 = puntos[i]
		var b: Vector3 = puntos[i + 1]
		var tramo := pieza(padre, _cilindro(0.02, a.distance_to(b) + 0.012), goma, (a + b) / 2.0)
		tramo.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))


# --- Los campamentos abandonados ---

static func campamento(padre: Node3D, n: int) -> void:
	var madera := liso(MADERA, 0.9)
	var oscura := liso(MADERA.darkened(0.35), 0.9)
	# La caja de la expedición, con sus listones.
	var caja := Node3D.new()
	caja.position = Vector3(0.95, 0.27, -0.45)
	caja.rotation.y = 0.35 + n
	padre.add_child(caja)
	pieza(caja, _caja(Vector3(0.9, 0.54, 0.62)), madera)
	for x in [-0.36, 0.36]:
		pieza(caja, _caja(Vector3(0.1, 0.58, 0.66)), oscura, Vector3(x, 0, 0))
	pieza(caja, _caja(Vector3(0.92, 0.06, 0.2)), oscura, Vector3(0.12, 0.3, 0.1), Vector3(0, 0.3, 0))
	# Un mástil torcido con un jirón de lona.
	var mastil := Node3D.new()
	mastil.position = Vector3(-0.9, 0.0, -0.3)
	mastil.rotation.z = 0.12
	padre.add_child(mastil)
	pieza(mastil, _cilindro(0.05, 2.5, 0.035), oscura, Vector3(0, 1.15, 0))
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_normal(Vector3.BACK)
	var tela := [Vector3(0, 2.35, 0), Vector3(0.95, 2.2, 0.1), Vector3(0.6, 1.98, 0.02), Vector3(0.85, 1.72, 0.12), Vector3(0, 1.65, 0)]
	for t in [[0, 1, 2], [0, 2, 4], [2, 3, 4]]:
		for i in t:
			s.add_vertex(tela[i])
	var lona := liso(Color("b5552f"), 0.95)
	lona.cull_mode = BaseMaterial3D.CULL_DISABLED
	pieza(mastil, s.commit(), lona)
	# Un saco enrollado y las cenizas de una hoguera apagada.
	pieza(padre, _cilindro(0.17, 0.75), liso(Color("5c6b4a"), 0.95), Vector3(-0.55, 0.17, 0.55), Vector3(PI / 2.0, 0.9, 0))
	for i in 7:
		var a := i * TAU / 7.0
		pieza(padre, tallado([[-0.05, 0.12], [0.1, 0.08]], 6, 70 + i, 0.02), piedra(Color("5e5854")),  # oscuras, de hoguera: no parecen piedras para coger
			 Vector3(0.6 + cos(a) * 0.32, 0.03, 0.7 + sin(a) * 0.32))
	pieza(padre, _cilindro(0.25, 0.03), liso(Color("242120"), 1.0), Vector3(0.6, 0.02, 0.7))


# El diario: abierto sobre una piedra, con las hojas algo luminosas para encontrarlo.
static func diario(padre: Node3D) -> void:
	var cuero := liso(Color("7a4a28"), 0.7)
	var hojas := liso(Color("f0dfae"), 0.9, 0.0, 0.8)
	var tinta := liso(Color("4a3a28"), 0.9)
	pieza(padre, tallado([[-0.1, 0.36], [0.27, 0.3]], 7, 90, 0.03), piedra())
	var libro := Node3D.new()
	libro.position = Vector3(0, 0.34, 0)
	libro.rotation = Vector3(0.3, 0.4, 0)
	padre.add_child(libro)
	for lado in [-1.0, 1.0]:
		var hoja := Node3D.new()
		hoja.rotation.z = lado * 0.14
		libro.add_child(hoja)
		pieza(hoja, _caja(Vector3(0.3, 0.02, 0.44)), cuero, Vector3(lado * 0.15, -0.02, 0))
		pieza(hoja, _caja(Vector3(0.27, 0.035, 0.4)), hojas, Vector3(lado * 0.14, 0.005, 0))
		for i in 5:
			pieza(hoja, _caja(Vector3(0.2 - (i % 2) * 0.05, 0.004, 0.018)), tinta, Vector3(lado * 0.14, 0.024, -0.13 + i * 0.065))


# La piedra que zumba: un cristal violeta que asoma de la roca.
static func zumbadora(padre: Node3D) -> void:
	var cristal := liso(Color("b090ff"), 0.25, 0.2, 1.0)
	pieza(padre, tallado([[-0.1, 0.42], [0.18, 0.3]], 7, 95, 0.05), piedra())
	pieza(padre, tallado([[0.05, 0.15], [0.7, 0.17], [1.0, 0.02]], 6, 96, 0.01), cristal)
	pieza(padre, tallado([[0.0, 0.09], [0.38, 0.1], [0.55, 0.01]], 5, 97, 0.01), cristal, Vector3(0.2, 0.05, 0.05), Vector3(0, 0, -0.5))


# --- El nodo de los Tejedores y el campamento de Imani ---

# Cristales que brotan entre raíces. Devuelve su material, que es el que cambia al curar el nodo.
static func nodo(padre: Node3D, color: Color) -> StandardMaterial3D:
	var luz := cristal(color, 2.0)
	pieza(padre, tallado([[-0.3, 1.5], [0.25, 1.15], [0.55, 0.7]], 9, 200, 0.12), piedra(Color("8f8a99")))
	pieza(padre, tallado([[0.3, 0.42], [2.4, 0.5], [3.3, 0.04]], 6, 201, 0.04), luz)
	for i in 5:
		var a := i * TAU / 5.0 + 0.3
		pieza(padre, tallado([[0.0, 0.2], [1.0 + (i % 3) * 0.3, 0.22], [1.55 + (i % 3) * 0.35, 0.02]], 5, 202 + i, 0.02), luz,
			Vector3(cos(a) * 0.55, 0.3, sin(a) * 0.55), Vector3(sin(a) * 0.45, 0, -cos(a) * 0.45))
	var madera := liso(Color("3b2c24"), 0.95)
	for i in 6:
		var a := i * TAU / 6.0
		var raiz := Node3D.new()
		raiz.rotation.y = -a + PI / 2.0
		padre.add_child(raiz)
		pieza(raiz, tallado([[0.0, 0.3], [1.3, 0.2], [2.7, 0.03]], 7, 210 + i, 0.04), madera, Vector3(0, 0.22, 0.7), Vector3(PI / 2.0 + 0.06, 0, 0))
	return luz


# Una tienda de lona a dos aguas, con su palo y sus cajas.
static func tienda(padre: Node3D) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	var a := Vector3(-1.6, 0, 1.2)
	var b := Vector3(0, 1.9, 1.2)
	var c := Vector3(1.6, 0, 1.2)
	var fondo := Vector3(0, -0.15, -2.4)
	for v in [a, b, b + fondo, a, b + fondo, a + fondo, b, c, c + fondo, b, c + fondo, b + fondo, a + fondo, b + fondo, c + fondo]:
		s.add_vertex(v)
	s.generate_normals()
	var lona := liso(Color("9c8658"), 0.95)
	lona.cull_mode = BaseMaterial3D.CULL_DISABLED
	var t := Node3D.new()
	t.position = Vector3(-0.2, 0, -2.2)
	padre.add_child(t)
	pieza(t, s.commit(), lona)
	var oscura := liso(MADERA.darkened(0.3), 0.9)
	pieza(t, _cilindro(0.045, 2.05), oscura, Vector3(0, 1.0, 1.25))
	pieza(t, _caja(Vector3(0.6, 0.45, 0.5)), liso(MADERA, 0.9), Vector3(1.9, 0.22, 0.9), Vector3(0, 0.4, 0))
	pieza(t, _cilindro(0.16, 0.8), liso(Color("5c6b4a"), 0.95), Vector3(-0.4, 0.16, 0.4), Vector3(PI / 2.0, 0.2, 0))


# --- Las Montañas Hendidas ---

# Junta varios bloques tallados en una sola malla: [anillos, lados, sitio, giro].
static func racimo(bloques: Array, semilla: int, desgaste: float) -> ArrayMesh:
	var s := SurfaceTool.new()
	for i in bloques.size():
		var b: Array = bloques[i]
		s.append_from(tallado(b[0], b[1], semilla + i, desgaste), 0, Transform3D(Basis.from_euler(b[3]), b[2]))
	return s.commit()


static func estela(padre: Node3D, n: int) -> void:
	pieza(padre, tallado([[-0.2, 0.85], [0.2, 0.7]], 8, 300 + n, 0.04, 0.0, 0.55), piedra(Color("8f8a99")))
	pieza(padre, tallado([[0.1, 0.56], [1.7, 0.52], [2.35, 0.3]], 4, 310 + n, 0.04, 0.15, 0.35), piedra(Color("9d97a8")))
	var tinta := liso(Color("6af0ff"), 0.6, 0.0, 1.0)
	var azar := RandomNumberGenerator.new()
	azar.seed = 320 + n
	for fila in 9:
		var x := -0.24
		while x < 0.2:
			var ancho := azar.randf_range(0.03, 0.12)
			pieza(padre, _caja(Vector3(ancho, 0.025 if azar.randf() < 0.65 else 0.08, 0.012)), tinta, Vector3(x + ancho / 2.0, 1.75 - fila * 0.14, 0.168))
			x += ancho + 0.035


# --- El Desierto de Vidrio: los restos de la nave ---

# La misma chapa con paneles de la cápsula del principio.
static func chapa() -> ShaderMaterial:
	if _chapa == null:
		_chapa = load("res://arte/restos.gd").metal_pintado()
	return _chapa


# Un trozo curvo de casco, clavado en la arena.
static func _casco(radio: float, ancho: float, arco: float) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a := -arco / 2.0 + arco * i / 10.0
		var b := -arco / 2.0 + arco * (i + 1) / 10.0
		var p := [Vector3(sin(a) * radio, cos(a) * radio - radio, -ancho / 2.0), Vector3(sin(b) * radio, cos(b) * radio - radio, -ancho / 2.0),
			Vector3(sin(b) * radio, cos(b) * radio - radio, ancho / 2.0 - (i % 3) * 0.18), Vector3(sin(a) * radio, cos(a) * radio - radio, ancho / 2.0 - ((i + 2) % 3) * 0.18)]
		for v in [0, 1, 2, 0, 2, 3]:
			s.set_uv(Vector2(float(i + (1 if v in [1, 2] else 0)) / 10.0, 0.0 if v < 2 else 0.5))
			s.add_vertex(p[v])
	s.generate_normals()
	return s.commit()


static func pieza_nave(padre: Node3D, n: int) -> void:
	var metal := chapa()
	var oscuro := liso(Color("2b3034"), 0.5, 0.6)
	pieza(padre, _casco(0.85, 1.5, 3.0), metal, Vector3(-1.2, 0.95, 0), Vector3(0.45, 0.7 + n * 0.2, 0.75))
	pieza(padre, _cilindro(0.34, 0.5), metal, Vector3(0, 0.24, 0), Vector3(0, 0, 0.2))
	pieza(padre, _cilindro(0.2, 0.56), oscuro, Vector3(0, 0.26, 0), Vector3(0, 0, 0.2))
	pieza(padre, _cilindro(0.11, 0.1), liso(Color("ff7a30"), 0.4, 0.0, 2.5), Vector3(-0.06, 0.56, 0), Vector3(0, 0, 0.2))
	for i in 3:
		var a := i * 2.1 + n
		pieza(padre, _cilindro(0.035, 0.9), oscuro, Vector3(cos(a) * 0.55, 0.05, sin(a) * 0.55), Vector3(PI / 2.0, -a + PI / 2.0, 0))


static func campamento_teo(padre: Node3D) -> void:
	var metal := chapa()
	var oscuro := liso(Color("3a4046"), 0.5, 0.6)
	pieza(padre, _casco(2.2, 2.4, 2.4), metal, Vector3(0, 2.0, -2.6), Vector3(-0.5, 0, 0.1))
	for x in [-1.6, 1.6]:
		pieza(padre, _cilindro(0.07, 1.8), oscuro, Vector3(x, 0.8, -2.0), Vector3(0.25, 0, 0))
	pieza(padre, _cilindro(0.06, 4.0), oscuro, Vector3(2.4, 2.0, -1.0))
	pieza(padre, _cilindro(0.55, 0.14, 0.12), metal, Vector3(2.4, 3.9, -0.9), Vector3(1.0, 0.4, 0))
	pieza(padre, _cilindro(0.045, 0.08), liso(Color("d8354f"), 0.4, 0.0, 1.5), Vector3(2.4, 4.08, -1.0))
	pieza(padre, _caja(Vector3(0.8, 0.5, 0.55)), oscuro, Vector3(-1.7, 0.25, -0.5), Vector3(0, 0.5, 0))
	pieza(padre, _caja(Vector3(0.82, 0.06, 0.57)), liso(Color("c9692c"), 0.55, 0.3), Vector3(-1.7, 0.51, -0.5), Vector3(0, 0.5, 0))


# --- Las Cumbres Blancas: el sello y el campamento de la reunión ---

static func sello(padre: Node3D) -> void:
	pieza(padre, tallado([[-0.2, 2.5], [0.16, 2.3]], 12, 700, 0.03), piedra(Color("8f8a99")))
	var tinta := liso(Color("b090ff"), 0.5, 0.0, 1.4)
	for i in 24:
		var a := i * TAU / 24.0
		pieza(padre, _caja(Vector3(0.06 if i % 3 else 0.14, 0.02, 0.34)), tinta, Vector3(sin(a) * 1.75, 0.18, cos(a) * 1.75), Vector3(0, a, 0))
	pieza(padre, tallado([[0.1, 0.3], [2.1, 0.4], [3.0, 0.02]], 6, 701, 0.02), cristal(Color("b090ff"), 1.5))
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		var pie := Node3D.new()
		pie.position = Vector3(cos(a) * 2.0, 0, sin(a) * 2.0)
		pie.rotation.y = -a + PI / 2.0
		padre.add_child(pie)
		pieza(pie, tallado([[0.0, 0.3], [1.5 + (i % 2) * 0.4, 0.14]], 4, 702 + i, 0.03, 0.25), piedra(Color("9d97a8")), Vector3.ZERO, Vector3(-0.2, 0, 0))


# La hoguera (lo naranja que brillaba) y la tienda, detrás de los tres.
static func reunion(padre: Node3D, subida := 0.0) -> void:
	var madera := liso(MADERA.darkened(0.3), 0.95)
	for i in 4:
		var a := i * PI / 4.0
		pieza(padre, _cilindro(0.07, 1.0), madera, Vector3(0, 0.1, 0), Vector3(PI / 2.0, a, 0))
	for i in 5:
		var a := i * TAU / 5.0
		var r := 0.0 if i == 0 else 0.17
		pieza(padre, tallado([[0.0, 0.13], [0.18, 0.1], [0.65 - (i % 3) * 0.14, 0.01]], 5, 720 + i, 0.02), liso(Color("ff7a30") if i % 2 else Color("ffb030"), 0.5, 0.0, 2.6), Vector3(cos(a) * r, 0.08, sin(a) * r))
	for i in 8:
		var a := i * TAU / 8.0
		pieza(padre, tallado([[-0.05, 0.16], [0.14, 0.1]], 6, 730 + i, 0.02), piedra(Color("77727e")), Vector3(cos(a) * 0.68, 0.03, sin(a) * 0.68))
	var luz := OmniLight3D.new()
	luz.light_color = Color("ff9a48")
	luz.omni_range = 9.0
	luz.light_energy = 1.4
	luz.position = Vector3(0, 0.9, 0)
	padre.add_child(luz)
	var detras := Node3D.new()
	detras.position = Vector3(0, subida, -1.4)
	padre.add_child(detras)
	tienda(detras)


# --- El Corazón: la cueva de los Tejedores. Las paredes y el suelo con choque son los de siempre; esto es adorno. ---

static func cueva(sala: Node3D) -> void:
	var roca := piedra(Color("6b5f8a"))
	var tinta := liso(Color("5fd8c8"), 0.5, 0.0, 0.9)
	var azar := RandomNumberGenerator.new()
	azar.seed = 800
	# Columnas pegadas a las paredes y, entre ellas, escritura que brilla.
	for lado in [[Vector3(-21, 0, 0), PI / 2.0], [Vector3(21, 0, 0), -PI / 2.0], [Vector3(0, 0, -21), 0.0]]:
		var pared := Node3D.new()
		pared.position = lado[0]
		pared.rotation.y = lado[1]
		sala.add_child(pared)
		for i in 5:
			var x := (i - 2) * 9.0
			pieza(pared, tallado([[0.0, 1.0], [0.7, 0.85], [1.0, 0.62], [6.0, 0.5], [10.6, 0.62], [11.2, 0.95], [12.0, 1.05]], 10, 810 + i, 0.02, 0.0, 0.7, 0.12), piedra(Color("9d8fbc")), Vector3(x, 0, -0.1))
		for i in 4:
			for fila in 7:
				var x := (i - 1.5) * 9.0 - 1.6
				while x < (i - 1.5) * 9.0 + 1.4:
					var ancho := azar.randf_range(0.12, 0.5)
					pieza(pared, _caja(Vector3(ancho, 0.1 if azar.randf() < 0.65 else 0.34, 0.03)), tinta, Vector3(x + ancho / 2.0, 6.4 - fila * 0.55, 0.53))
					x += ancho + 0.16
	# Anillos en el suelo y el camino que lleva al Corazón.
	for radio in [5.0, 11.0]:
		for i in int(radio * 7):
			var a := i * TAU / int(radio * 7)
			pieza(sala, _caja(Vector3(0.45, 0.02, 0.09)), tinta, Vector3(sin(a) * radio, 0.012, cos(a) * radio - 3.0), Vector3(0, a, 0))
	for i in 12:
		for x in [-1.1, 1.1]:
			pieza(sala, _caja(Vector3(0.1, 0.02, 0.8)), tinta, Vector3(x, 0.012, 12.0 - i * 2.1))
	# Agujas de piedra colgando del techo.
	for i in 60:
		var largo := azar.randf_range(0.8, 3.4)
		pieza(sala, tallado([[0.0, largo * 0.18], [largo * 0.55, largo * 0.08], [largo, 0.01]], 6, 830 + i, 0.05), roca,
			Vector3(azar.randf_range(-19, 19), 12.05, azar.randf_range(-19, 19)), Vector3(PI, azar.randf() * TAU, 0))


static func corazon(sala: Node3D) -> void:
	var luz := cristal(Color("6fe0c0"), 2.2)
	pieza(sala, tallado([[0.0, 3.4], [0.3, 3.2]], 12, 900, 0.04), piedra(Color("9d8fbc")), Vector3(0, 0, -16))
	pieza(sala, tallado([[0.8, 0.02], [2.6, 1.25], [3.4, 1.35], [5.6, 0.02]], 8, 901, 0.06), luz, Vector3(0, 0, -16))
	for i in 7:
		var a := i * TAU / 7.0
		pieza(sala, tallado([[0.0, 0.16], [0.75, 0.24], [1.5, 0.01]], 5, 902 + i, 0.02), luz,
			Vector3(cos(a) * 2.2, 2.0 + (i % 3) * 0.7, -16.0 + sin(a) * 2.2), Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35))
	var brillo := OmniLight3D.new()
	brillo.light_color = Color("6fe0c0")
	brillo.omni_range = 20.0
	brillo.light_energy = 2.2
	brillo.position = Vector3(0, 4.0, -14.0)
	sala.add_child(brillo)


static func farol(padre: Node3D, pos: Vector3) -> void:
	pieza(padre, tallado([[0.0, 0.7], [0.5, 0.45], [1.1, 0.6]], 8, 920, 0.03), piedra(Color("9d8fbc")), pos)
	var luz := cristal(Color("8fb0ff"), 1.4)
	pieza(padre, tallado([[1.0, 0.2], [2.4, 0.34], [3.3, 0.01]], 6, 921, 0.02), luz, pos)


static func altar(padre: Node3D, color: Color) -> void:
	pieza(padre, tallado([[0.0, 0.85], [0.18, 0.8], [0.3, 0.45], [0.8, 0.4], [0.92, 0.68], [1.05, 0.66]], 8, 930, 0.02), piedra(Color("a99cc4")))
	var luz := cristal(color, 2.0)
	pieza(padre, tallado([[1.2, 0.01], [1.42, 0.2], [1.64, 0.01]], 6, 931, 0.005), luz)
	for i in 8:
		var a := i * TAU / 8.0
		pieza(padre, _caja(Vector3(0.22, 0.02, 0.06)), luz, Vector3(sin(a) * 1.15, 0.015, cos(a) * 1.15), Vector3(0, a, 0))


# El portal de salida: un arco pegado a la pared, para que la cámara nunca quede dentro.
static func portal(padre: Node3D) -> void:
	var roca := piedra(Color("a99cc4"))
	for x in [-1.35, 1.35]:
		pieza(padre, tallado([[0.0, 0.42], [0.4, 0.3], [3.0, 0.26]], 8, 940, 0.02, 0.0, 0.6), roca, Vector3(x, 0, 2.35))
	pieza(padre, _caja(Vector3(3.3, 0.5, 0.35)), roca, Vector3(0, 3.2, 2.35))
	pieza(padre, _caja(Vector3(2.3, 2.95, 0.04)), liso(Color("8a68d0"), 0.3, 0.0, 0.7), Vector3(0, 1.47, 2.46))
