extends RefCounted
# Los dibujos pequeños de cada objeto de la mochila. Aquí se construye cada uno en 3D, solo para fotografiarlo:
# pruebas/hacer_iconos.tscn los guarda en arte/iconos/<id>.png y el juego carga esas imágenes.
# El origen de cada modelo es su suelo; el que hace las fotos lo centra y lo encuadra solo.

const Ruinas := preload("res://arte/ruinas.gd")
const Herramientas := preload("res://arte/herramientas.gd")
const Ropa := preload("res://arte/ropa.gd")
const Objetos := preload("res://sistemas/objetos.gd")

const HERRAMIENTAS := ["hacha_piedra", "pico_piedra", "sable", "martillo", "martillo_hierro", "martillo_tejedor", "lanza", "lanza_hueso", "lanza_concha", "lanza_hierro", "lanza_vidrio", "lanza_tejedora"]


# --- Ayudas pequeñas ---

static func _mat(color: Color, rugoso := 0.8, metal := 0.0, brillo := 0.0, alfa := 1.0) -> StandardMaterial3D:
	var m := Ruinas.liso(color, rugoso, metal, brillo)
	if alfa < 1.0:
		m.albedo_color.a = alfa
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _cil(arriba: float, abajo: float, alto: float, lados := 14) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = arriba
	m.bottom_radius = abajo
	m.height = alto
	m.radial_segments = lados
	m.rings = 1
	return m


static func _esf(radio: float, alto := -1.0) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radio
	m.height = radio * 2.0 if alto < 0.0 else alto
	m.radial_segments = 16
	m.rings = 8
	return m


static func _caja(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


static func _toro(dentro: float, fuera: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = dentro
	m.outer_radius = fuera
	m.rings = 16
	m.ring_segments = 8
	return m


# Una forma tallada: [[altura, radio], ...] de abajo arriba. "fondo" achata el eje z.
static func _t(anillos: Array, lados: int, semilla: int, desgaste := 0.02, fondo := 1.0) -> ArrayMesh:
	return Ruinas.tallado(anillos, lados, semilla, desgaste, 0.0, fondo)


static func _p(padre: Node3D, malla: Mesh, mat: Material, pos := Vector3.ZERO, giro := Vector3.ZERO, escala := Vector3.ONE) -> MeshInstance3D:
	var n := Ruinas.pieza(padre, malla, mat, pos, giro)
	n.scale = escala
	return n


# La parte de una prenda que queda a un lado (x positiva o negativa).
static func _mitad(malla: ArrayMesh, lado: float) -> ArrayMesh:
	var nueva := ArrayMesh.new()
	for s in malla.get_surface_count():
		var d := malla.surface_get_arrays(s)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var ind: PackedInt32Array = d[Mesh.ARRAY_INDEX]
		for t in ind.size():
			if d[Mesh.ARRAY_VERTEX][ind[t - t % 3]].x * lado > 0.0:
				v.append(d[Mesh.ARRAY_VERTEX][ind[t]])
				n.append(d[Mesh.ARRAY_NORMAL][ind[t]])
				c.append(d[Mesh.ARRAY_COLOR][ind[t]])
		d.fill(null)
		d[Mesh.ARRAY_VERTEX] = v
		d[Mesh.ARRAY_NORMAL] = n
		d[Mesh.ARRAY_COLOR] = c
		d[Mesh.ARRAY_CUSTOM0] = v.to_byte_array().to_float32_array()
		d[Mesh.ARRAY_CUSTOM1] = n.to_byte_array().to_float32_array()
		nueva.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d, [], {},
			(Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	return nueva


# --- Los objetos ---

static func crear(id: String) -> Node3D:
	var n := Node3D.new()
	var c := Objetos.color(id)
	if id in HERRAMIENTAS:
		var h := Herramientas.crear(id)
		if h:
			var giro := Node3D.new()
			giro.rotation.z = -0.8
			h.scale = Vector3(2.4, 1, 2.4) if id.begins_with("lanza") or id == "sable" else Vector3(1.5, 1, 1.5)  # engordadas: así se ven en una casilla pequeña
			giro.add_child(h)
			n.add_child(giro)
		return n
	match id:
		"rama":
			_p(n, _cil(0.035, 0.055, 1.3, 7), _mat(c, 0.95), Vector3(0, 0.06, 0), Vector3(0, 0, PI / 2.0 + 0.1))
			_p(n, _cil(0.02, 0.035, 0.55, 6), _mat(c.lightened(0.1), 0.95), Vector3(0.15, 0.27, 0), Vector3(0, 0, 0.8))
			_p(n, _cil(0.03, 0.05, 1.0, 7), _mat(c.darkened(0.15), 0.95), Vector3(-0.1, 0.05, 0.22), Vector3(0, 0.5, PI / 2.0 - 0.1))
		"piedra":
			_p(n, _t([[0, 0.42], [0.25, 0.56], [0.55, 0.42], [0.72, 0.14]], 7, 11, 0.07), Ruinas.piedra(Color("b0b0b8")))
			_p(n, _t([[0, 0.22], [0.15, 0.3], [0.32, 0.1]], 6, 12, 0.04), Ruinas.piedra(Color("a0a0a8")), Vector3(0.55, 0, 0.3))
		"fibra":
			for i in 8:
				_p(n, _t([[0, 0.035], [0.6, 0.03], [1.1, 0.004]], 4, 20 + i, 0.0), _mat(c.lightened(0.05 * (i % 3)).darkened(0.05 * (i % 2)), 0.9),
					Vector3(0, 0, 0), Vector3((i % 3 - 1) * 0.08, i * 0.8, (i - 3.5) * 0.1))
			_p(n, _cil(0.1, 0.11, 0.08), _mat(Color("7a5a3a"), 0.9), Vector3(0, 0.32, 0))
		"madera":
			var corteza := _mat(Color("6e4c2e"), 0.95)
			var corte := _mat(c.lightened(0.15), 0.85)
			for fila in [[Vector3(0, 0.22, 0), 1.1], [Vector3(0.05, 0.62, 0.0), 0.95]]:
				_p(n, _cil(0.22, 0.22, fila[1]), corteza, fila[0], Vector3(0, 0, PI / 2.0))
				for lado in [-1.0, 1.0]:
					_p(n, _cil(0.2, 0.2, 0.02), corte, fila[0] + Vector3(lado * fila[1] / 2.0, 0, 0), Vector3(0, 0, PI / 2.0))
		"cuerda":
			for i in 3:
				_p(n, _toro(0.24 - i * 0.012, 0.32 - i * 0.012), _mat(c, 0.95), Vector3(0, 0.07 + i * 0.1, 0))
			_p(n, _cil(0.03, 0.03, 0.6, 6), _mat(c, 0.95), Vector3(0.45, 0.07, 0.2), Vector3(0, 0, PI / 2.0), Vector3(1, 1, 1))
		"baya":
			var racimo := [[Vector3(0, 0.17, 0), 0.0], [Vector3(0.2, 0.17, 0.08), 0.1], [Vector3(-0.2, 0.17, 0.05), -0.1], [Vector3(0.08, 0.17, -0.2), 0.0],
				[Vector3(0.1, 0.4, 0.0), 0.1], [Vector3(-0.1, 0.37, -0.05), -0.1]]
			for b in racimo:
				_p(n, _esf(0.17), _mat(c.lightened(b[1]), 0.35), b[0])
			_p(n, _t([[0, 0.02], [0.4, 0.2], [0.55, 0.0]], 6, 30, 0.01, 0.25), _mat(Color("4a8a3a"), 0.8), Vector3(0, 0.55, 0), Vector3(0.3, 0.5, 0.5))
		"seta", "seta_roja", "seta_asada":
			var sombrero := c
			_p(n, _cil(0.11, 0.17, 0.5, 10), _mat(Color("e8dcc0") if id != "seta_asada" else Color("c8a878"), 0.9), Vector3(0, 0.25, 0))
			_p(n, _esf(0.5, 0.56), _mat(sombrero, 0.6), Vector3(0, 0.52, 0))
			if id == "seta_roja":
				for i in 7:
					var a := i * 2.4
					var e := 0.55 + (i % 3) * 0.2
					_p(n, _esf(0.06, 0.04), _mat(Color("f4f0e6"), 0.6), Vector3(cos(a) * 0.45 * cos(e), 0.52 + sin(e) * 0.28, sin(a) * 0.45 * cos(e)))
			if id == "seta_asada":
				for i in 4:
					_p(n, _caja(0.5, 0.02, 0.05), _mat(Color("3a2010"), 0.9), Vector3(0, 0.78, (i - 1.5) * 0.12), Vector3(0, 0, 0), Vector3(0.7 - absf(i - 1.5) * 0.18, 1, 1))
		"compota":
			_p(n, _cil(0.3, 0.3, 0.6), _mat(Color("d8ecf0"), 0.1, 0.0, 0.0, 0.35), Vector3(0, 0.3, 0))
			_p(n, _cil(0.27, 0.27, 0.46), _mat(c, 0.4, 0.0, 0.5), Vector3(0, 0.25, 0))
			_p(n, _cil(0.32, 0.32, 0.08), _mat(Color("c9a24a"), 0.5, 0.6), Vector3(0, 0.64, 0))
			_p(n, _caja(0.42, 0.34, 0.01), _mat(Color("f0e6cc"), 0.8), Vector3(0, 0.3, 0.3), Vector3.ZERO, Vector3(0.6, 1, 1))
		"cantimplora", "cantimplora_rio", "cantimplora_hervida":
			_p(n, _cil(0.3, 0.3, 0.7, 18), _mat(Color("7a8a6a"), 0.7, 0.2), Vector3(0, 0.4, 0), Vector3.ZERO, Vector3(1, 1, 0.55))
			_p(n, _cil(0.1, 0.12, 0.2), _mat(Color("6a7a5a"), 0.7, 0.2), Vector3(0, 0.85, 0))
			_p(n, _cil(0.13, 0.13, 0.1), _mat(Color("2a2a2a"), 0.6), Vector3(0, 1.0, 0))
			_p(n, _toro(0.2, 0.26), _mat(Color("5a3a22"), 0.9), Vector3(0, 0.72, 0), Vector3(PI / 2.0 - 0.2, 0, 0), Vector3(1.1, 1.1, 1.6))
			if id != "cantimplora":
				_p(n, _t([[0, 0.14], [0.2, 0.1], [0.42, 0.0]], 10, 40, 0.0), _mat(c, 0.1, 0.0, 0.5, 0.9), Vector3(0.62, 0.2, 0.1))
				_p(n, _esf(0.15), _mat(c, 0.1, 0.0, 0.5, 0.9), Vector3(0.62, 0.2, 0.1))
		"venda":
			var tela := _mat(c, 0.95)
			_p(n, _cil(0.3, 0.3, 0.42, 18), tela, Vector3(0, 0.3, 0), Vector3(PI / 2.0, 0, 0))
			_p(n, _cil(0.1, 0.1, 0.44, 12), _mat(Color("2a2420"), 0.9), Vector3(0, 0.3, 0), Vector3(PI / 2.0, 0, 0))
			_p(n, _caja(0.7, 0.02, 0.24), tela, Vector3(0.45, 0.02, 0.1), Vector3(0, 0.3, 0))
			_p(n, _caja(0.24, 0.07, 0.01), _mat(Color("c83a3a"), 0.8), Vector3(0, 0.3, 0.215))
			_p(n, _caja(0.07, 0.24, 0.01), _mat(Color("c83a3a"), 0.8), Vector3(0, 0.3, 0.215))
		"ferula":
			var tabla := _mat(c.darkened(0.2), 0.9)
			_p(n, _caja(0.14, 1.0, 0.06), tabla, Vector3(-0.1, 0.5, 0), Vector3(0, 0, 0.15))
			_p(n, _caja(0.14, 1.0, 0.06), tabla, Vector3(0.1, 0.5, 0.08), Vector3(0, 0, 0.15))
			for y in [0.22, 0.5, 0.78]:
				_p(n, _caja(0.4, 0.1, 0.2), _mat(Color("e8e2d0"), 0.95), Vector3(0.0 + (y - 0.5) * -0.15, y, 0.04), Vector3(0, 0, 0.15))
		"unguento":
			_p(n, _cil(0.3, 0.3, 0.3), _mat(Color("a8b890"), 0.5), Vector3(0, 0.15, 0))
			_p(n, _cil(0.27, 0.27, 0.03), _mat(c, 0.35, 0.0, 0.3), Vector3(0, 0.31, 0))
			_p(n, _cil(0.32, 0.32, 0.1), _mat(Color("9a7a4a"), 0.6, 0.4), Vector3(0, 0.4, 0))
		"antiseptico", "purgante":
			var vidrio := _mat(c, 0.1, 0.0, 0.2, 0.6)
			_p(n, _cil(0.25, 0.25, 0.6), vidrio, Vector3(0, 0.3, 0))
			_p(n, _cil(0.1, 0.22, 0.14), vidrio, Vector3(0, 0.67, 0))
			_p(n, _cil(0.1, 0.1, 0.24), vidrio, Vector3(0, 0.86, 0))
			_p(n, _cil(0.13, 0.13, 0.12), _mat(Color("e8e4dc") if id == "antiseptico" else Color("8a5a30"), 0.8), Vector3(0, 1.02, 0))
			_p(n, _caja(0.4, 0.26, 0.01), _mat(Color("f2eee0"), 0.9), Vector3(0, 0.3, 0.255), Vector3.ZERO, Vector3(1.0, 1, 1))
			if id == "antiseptico":
				_p(n, _caja(0.14, 0.04, 0.012), _mat(Color("3aa04a"), 0.8), Vector3(0, 0.3, 0.262))
				_p(n, _caja(0.04, 0.14, 0.012), _mat(Color("3aa04a"), 0.8), Vector3(0, 0.3, 0.262))
			else:
				_p(n, _caja(0.2, 0.05, 0.012), _mat(Color("a06820"), 0.8), Vector3(0, 0.3, 0.262))
		"carbon":
			for t in [[Vector3(0, 0, 0), 0.3], [Vector3(0.38, 0, 0.1), 0.24], [Vector3(0.1, 0.0, 0.4), 0.22]]:
				_p(n, _t([[0, t[1]], [t[1] * 0.7, t[1] * 1.2], [t[1] * 1.5, t[1] * 0.5]], 6, 50 + int(t[1] * 100), t[1] * 0.2), _mat(Color("2a2a2e"), 0.5, 0.15), t[0])
		"carne_cruda", "carne_asada":
			var cruda := id == "carne_cruda"
			var graso := Color("f0e0d0") if cruda else Color("c8905a")
			_p(n, _t([[0, 0.5], [0.12, 0.55], [0.24, 0.45]], 12, 60, 0.04, 0.75), _mat(c, 0.45 if cruda else 0.7), Vector3(0, 0, 0), Vector3.ZERO)
			_p(n, _t([[0.02, 0.5], [0.1, 0.58]], 12, 61, 0.02, 0.75), _mat(graso, 0.5), Vector3(0, 0, 0))
			if cruda:
				for i in 4:
					_p(n, _caja(0.22, 0.02, 0.04), _mat(Color("f2d8cc"), 0.5), Vector3(-0.2 + i * 0.13, 0.25, (i % 2 - 0.5) * 0.18), Vector3(0, i * 0.7, 0))
			else:
				for i in 4:
					_p(n, _caja(0.7, 0.02, 0.045), _mat(Color("2a1408"), 0.9), Vector3(0, 0.25, (i - 1.5) * 0.13), Vector3(0, -0.5, 0), Vector3(0.8, 1, 1))
			_p(n, _cil(0.06, 0.06, 0.5, 8), _mat(Color("e6dcc4"), 0.7), Vector3(0.7, 0.14, 0.0), Vector3(0, 0, PI / 2.0))
			for z in [-0.07, 0.07]:
				_p(n, _esf(0.1), _mat(Color("e6dcc4"), 0.7), Vector3(0.96, 0.14, z))
		"cuero_curtido":  # pieles enrolladas y atadas
			for q in [[-0.17, 0.16], [0.17, 0.16], [0.0, 0.45]]:
				_p(n, _cil(0.17, 0.17, 1.0, 20), _mat(c.lightened(0.05), 0.55), Vector3(0, q[1], q[0]), Vector3(0, 0, PI / 2.0))
				for x in [-0.505, 0.505]:
					_p(n, _toro(0.05, 0.08), _mat(c.lightened(0.3), 0.8), Vector3(x, q[1], q[0]), Vector3(0, 0, PI / 2.0))
				for x in [-0.25, 0.25]:
					_p(n, _cil(0.18, 0.18, 0.05, 20), _mat(Color("c8a870"), 0.9), Vector3(x, q[1], q[0]), Vector3(0, 0, PI / 2.0))
		"cuero":
			_p(n, _t([[0, 0.7], [0.05, 0.72]], 9, 70, 0.1, 0.8), _mat(c, 0.8))
			_p(n, _t([[0.03, 0.5], [0.07, 0.52]], 9, 71, 0.06, 0.8), _mat(c.lightened(0.12), 0.75), Vector3(0.05, 0.01, 0.02))
			_p(n, _t([[0, 0.14], [0.03, 0.1]], 6, 72, 0.03, 0.6), _mat(c.darkened(0.15), 0.8), Vector3(0.72, 0, 0.1))
		"hueso":
			var hueso := _mat(c, 0.6)
			_p(n, _cil(0.075, 0.075, 0.95, 10), hueso, Vector3(0, 0.12, 0), Vector3(0, 0, PI / 2.0 - 0.45))
			for extremo in [[-1.0, 1.0], [1.0, -1.0]]:
				var base := Vector3(extremo[0] * 0.43, 0.12 + extremo[0] * 0.2, 0)
				for z in [-0.08, 0.08]:
					_p(n, _esf(0.11), hueso, base + Vector3(0, 0, z))
		"concha_guardian":
			_p(n, _t([[0, 0.62], [0.25, 0.55], [0.46, 0.32], [0.58, 0.04]], 12, 80, 0.04, 0.85), _mat(c, 0.5, 0.15))
			_p(n, _t([[0, 0.66], [0.06, 0.62]], 12, 81, 0.02, 0.85), _mat(c.lightened(0.3), 0.5))
			for i in 4:
				_p(n, _t([[0, 0.07], [0.2, 0.0]], 5, 82 + i, 0.0), _mat(c.lightened(0.25), 0.5), Vector3(0, 0.5 - absf(i - 1.5) * 0.08, (i - 1.5) * 0.2), Vector3(0.2 * (i - 1.5), 0, 0))
		"corteza":
			for i in 3:
				_p(n, _caja(0.95, 0.06, 0.5), _mat(c.darkened(0.08 * i), 0.95), Vector3(0, 0.06 + i * 0.07, (i - 1) * 0.12), Vector3((i - 1) * 0.3, i * 0.15, 0))
			for i in 5:
				_p(n, _caja(0.9, 0.02, 0.025), _mat(Color("3a2812"), 0.95), Vector3(0, 0.25, -0.2 + i * 0.1), Vector3(0.3, 0.15, 0))
		"infusion":
			_p(n, _cil(0.3, 0.22, 0.4), _mat(Color("b88a58"), 0.8), Vector3(0, 0.2, 0))
			_p(n, _cil(0.27, 0.27, 0.02), _mat(c, 0.2, 0.0, 0.3), Vector3(0, 0.39, 0))
			_p(n, _toro(0.07, 0.15), _mat(Color("b88a58"), 0.8), Vector3(0.33, 0.22, 0), Vector3(PI / 2.0, 0, 0))
			_p(n, _t([[0, 0.02], [0.2, 0.12], [0.4, 0.0]], 6, 95, 0.0, 0.3), _mat(Color("5a9a3a"), 0.8), Vector3(0.0, 0.4, 0), Vector3(0.1, 0.4, 0.5))
		"corazon_ahogado", "corazon_gorm", "corazon_espejismo":
			var carne := _mat(c, 0.3, 0.0, 1.0)
			_p(n, _esf(0.42, 0.7), carne, Vector3(0, 0.4, 0), Vector3(0, 0, 0.3))
			_p(n, _esf(0.28, 0.46), _mat(c.lightened(0.2), 0.3, 0.0, 1.2), Vector3(0.28, 0.5, 0.1))
			for x in [-1.0, 1.0]:
				_p(n, _cil(0.07, 0.1, 0.45, 8), carne, Vector3(x * 0.12, 0.85, 0), Vector3(0, 0, -x * 0.35))
			match id:
				"corazon_ahogado":
					for i in 5:
						_p(n, _t([[0, 0.05], [0.5, 0.03], [0.9, 0.0]], 5, 100 + i, 0.0), _mat(Color("2a7a50"), 0.8), Vector3(-0.3 + i * 0.15, 0.05, 0.2), Vector3(0.9, i, (i - 2) * 0.4))
				"corazon_gorm":
					for i in 3:
						_p(n, _t([[0, 0.22], [0.2, 0.26], [0.4, 0.12]], 6, 110 + i, 0.05), Ruinas.piedra(Color("8a8690")), Vector3(-0.3 + i * 0.3, 0.0, 0.3 - i * 0.05))
				_:
					for i in 3:
						_p(n, _t([[0, 0.1], [0.6, 0.06], [1.0, 0.0]], 4, 120 + i, 0.0, 0.3), _mat(Color("e8d8f4"), 0.05, 0.4, 0.3, 0.7), Vector3(0.2 - i * 0.25, 0.65, -0.1), Vector3(0.3, i, 0.4 - i * 0.4))
		"hierro":
			_p(n, _t([[0, 0.45], [0.25, 0.58], [0.55, 0.44], [0.7, 0.14]], 7, 130, 0.08), Ruinas.piedra(Color("9a6a52")))
			_p(n, _t([[0, 0.24], [0.15, 0.32], [0.34, 0.1]], 6, 131, 0.05), Ruinas.piedra(Color("8a5a44")), Vector3(0.58, 0, 0.3))
			for i in 5:
				_p(n, _caja(0.2, 0.03, 0.06), _mat(Color("d8631f"), 0.7, 0.2, 0.3), Vector3(-0.2 + i * 0.1, 0.2 + (i % 3) * 0.12, 0.43 - (i % 3) * 0.08), Vector3(0.3, 0, i * 0.5))
			_p(n, _caja(0.06, 0.06, 0.06), _mat(Color("c8ccd4"), 0.25, 0.9), Vector3(0.1, 0.5, 0.3), Vector3(0.5, 0.5, 0.3))
		"cristal", "hielo_eterno":
			var hielo := id == "hielo_eterno"
			var luz := _mat(c, 0.05 if hielo else 0.15, 0.3 if hielo else 0.1, 0.5 if hielo else 0.7, 0.88)
			_p(n, _t([[0, 0.5], [0.1, 0.45]], 7, 140, 0.06), Ruinas.piedra(Color("c0c8d0") if hielo else Color("8a8a98")))
			for i in 6:
				var a := i * 1.05
				var largo := 1.0 - 0.1 * (i % 3) + (0.35 if i == 0 else 0.0)
				_p(n, _t([[0, 0.17], [largo * 0.7, 0.15], [largo, 0.0]], 6, 141 + i, 0.0), luz,
					Vector3(cos(a) * 0.22 * (1 if i > 0 else 0), 0.08, sin(a) * 0.22 * (1 if i > 0 else 0)), Vector3(sin(a) * 0.4 * (1 if i > 0 else 0), a, -cos(a) * 0.4 * (1 if i > 0 else 0)))
		"vidrio":
			var cristal := _mat(c, 0.05, 0.3, 0.15, 0.7)
			for i in 3:
				_p(n, _t([[0, 0.34 - i * 0.05], [0.75, 0.26 - i * 0.04], [1.05 - i * 0.2, 0.01]], 4, 160 + i, 0.0, 0.12), cristal, Vector3(i * 0.28 - 0.28, 0, -0.05 * i), Vector3(0.25, i * 0.9, 0.35 * (i - 1)))
		"savia_fosil":
			var ambar := _mat(c, 0.1, 0.0, 0.7, 0.9)
			_p(n, _esf(0.36, 0.62), ambar, Vector3(0, 0.31, 0))
			_p(n, _t([[0, 0.28], [0.4, 0.09], [0.68, 0.0]], 10, 170, 0.0), ambar, Vector3(0, 0.5, 0))
			for b in [Vector3(0.5, 0.1, 0.1), Vector3(-0.45, 0.08, 0.2)]:
				_p(n, _esf(0.09), ambar, b)
		"aleacion":
			var metal := _mat(c.darkened(0.15), 0.25, 0.9, 0.3)
			_p(n, _t([[0, 0.6], [0.3, 0.46]], 4, 180, 0.0, 0.55), metal, Vector3(0, 0, 0), Vector3(0, PI / 4.0, 0))
			_p(n, _t([[0, 0.6], [0.3, 0.46]], 4, 181, 0.0, 0.55), metal, Vector3(0.25, 0.3, 0.12), Vector3(0, PI / 4.0 + 0.3, 0))
			for i in 3:
				_p(n, _caja(0.4 - i * 0.08, 0.012, 0.025), _mat(c.lightened(0.5), 0.3, 0.5, 1.2), Vector3(0.25, 0.605, 0.12 + (i - 1) * 0.1), Vector3(0, 0.3, 0))
		"tela":
			var tejido := _mat(c)
			tejido.albedo_texture = load("res://arte/texturas/rough_linen/color.jpg")
			tejido.uv1_triplanar = true
			tejido.uv1_scale = Vector3.ONE * 1.5
			for i in 4:
				_p(n, _caja(0.9 - i * 0.03, 0.07, 0.6 - i * 0.02), tejido, Vector3(0, 0.04 + i * 0.075, 0), Vector3(0, 0.05 * (i % 2), 0))
			_p(n, _caja(0.06, 0.33, 0.66), _mat(c.darkened(0.45)), Vector3(0.12, 0.155, 0))
		_ when Objetos.hueco(id) == "manos":  # cosidos con los brazos en cruz: se juntan los dos, dedos arriba
			for lado in [-1.0, 1.0]:
				var g := Ropa.crear(id, null)
				g.mesh = _mitad(g.mesh, lado)
				g.basis = Basis(Vector3.BACK, PI / 2.0 * lado)
				g.position = g.basis * Vector3(-0.72 * lado, -1.43, 0.07) + Vector3(0.09 * lado, 0, 0)
				n.add_child(g)
		_ when Ropa.existe(id):
			var prenda := Ropa.crear(id, null)
			prenda.rotation.y = PI if id in ["mochila_cuero", "capa_pieles", "manto_tejedor"] else 0.0  # lo de la espalda, por detrás
			n.add_child(prenda)
		"hoguera":
			var hoguera = load("res://entidades/estacion.gd").new()
			hoguera.iniciar("hoguera")
			n.add_child(hoguera)
		"mesa_trabajo":
			n.add_child(load("res://arte/aspecto.gd").crear("mesa_trabajo"))
		"cama":
			n.add_child(load("res://entidades/cama.gd").new())
		"cofre":
			var cofre = load("res://entidades/cofre.gd").new()
			var modelo: Node3D = cofre._aspecto()
			cofre.free()
			n.add_child(modelo)
		_:
			_p(n, _esf(0.4), _mat(c))
	return n
