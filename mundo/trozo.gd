extends Node3D
# Un trozo del mundo: un cuadrado de 64 x 64 m con su suelo, su choque y su vegetación.
# generar() hace todo el cálculo y no toca la escena, así que se puede ejecutar en segundo plano;
# montar() construye los nodos y tiene que ejecutarse en el hilo principal.

const N := 64   # metros por lado
const V := 65   # vértices por lado
const PASO := 9 # números por cada cosa recolectable en "recolectables"

# Tipos de cosas que se pueden recoger o romper
const T_RAMA := 0
const T_PIEDRA := 1
const T_FIBRA := 2
const T_ARBOL := 3
const T_ROCA := 4
const T_BAYA := 5
const T_SETA := 6
const T_SETA_ROJA := 7
const T_CORTEZA := 8
const T_HIERRO := 9
const T_CRISTAL := 10
const T_VIDRIO := 11
const T_SAVIA := 12
const T_HIELO := 13
const T_ALEACION := 14
const LUMEN_Z := 420  # al norte de esta línea el bosque brilla

static var _indices := PackedInt32Array()

var cx := 0
var cz := 0
var obstaculos := PackedFloat32Array()  # de tres en tres: x, z, radio (en coordenadas del mundo)
# De nueve en nueve: tipo, x, y, z (mundo), escala, instancia 1, instancia 2, obstáculo (-1 si no tiene), tipo de copa.
var recolectables := PackedFloat32Array()
var multis := {}                        # nombre -> MultiMesh, para poder esconder lo que se retira
var _suelo: MeshInstance3D
var _forma: HeightMapShape3D
var _pelado := {}                       # casillas de 1 m donde ya se ha quitado la hierba por picar
var nuevos := {}                        # número -> [[MultiMesh, instancia]] del aspecto nuevo de la Costa


# Los triángulos son iguales en todos los trozos. Se llama una vez antes de lanzar hilos.
static func indices() -> PackedInt32Array:
	if _indices.is_empty():
		var ix := PackedInt32Array()
		ix.resize(N * N * 6)
		var k := 0
		for j in N:
			for i in N:
				var a := j * V + i
				ix[k] = a
				ix[k + 1] = a + 1
				ix[k + 2] = a + V
				ix[k + 3] = a + 1
				ix[k + 4] = a + V + 1
				ix[k + 5] = a + V
				k += 6
		_indices = ix
	return _indices


static func generar(t, tx: int, tz: int) -> Dictionary:
	var ox := tx * N
	var oz := tz * N
	var W := V + 2  # un borde de más a cada lado, para calcular las normales sin costuras entre trozos
	var g := PackedFloat32Array()
	g.resize(W * W)
	for j in W:
		for i in W:
			g[j * W + i] = t.natural(ox + i - 1, oz + j - 1)

	var verts := PackedVector3Array()
	var normales := PackedVector3Array()
	var colores := PackedColorArray()
	var alturas := PackedFloat32Array()
	verts.resize(V * V)
	normales.resize(V * V)
	colores.resize(V * V)
	alturas.resize(V * V)
	for j in V:
		for i in V:
			var c := (j + 1) * W + i + 1
			var h := g[c]
			var n := Vector3(g[c - 1] - g[c + 1], 2.0, g[c - W] - g[c + W]).normalized()
			var k := j * V + i
			verts[k] = Vector3(i, h, j)
			normales[k] = n
			colores[k] = _color(h, n.y, (ox + i) * 73856093 ^ (oz + j) * 19349663)
			if t.en_pantano(ox + i, oz + j):
				colores[k] = colores[k].lerp(Color("3a3a26"), 0.7)
			var dd := Vector2(ox + i - t.desierto.x, oz + j - t.desierto.y).length()
			if dd < t.desierto.z:
				colores[k] = colores[k].lerp(Color("c9a567"), smoothstep(t.desierto.z, t.desierto.z - 40.0, dd))
			alturas[k] = h

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(t.semilla, tx, tz))
	var tronco := PackedFloat32Array()
	var cono := PackedFloat32Array()
	var copa := PackedFloat32Array()
	var roca := PackedFloat32Array()
	var hierba := PackedFloat32Array()
	var obst := PackedFloat32Array()
	var recs := PackedFloat32Array()
	var rama := PackedFloat32Array()
	var piedra := PackedFloat32Array()
	var fibra := PackedFloat32Array()
	var n_rama := 0
	var n_piedra := 0
	var n_fibra := 0
	var n_tronco := 0
	var n_cono := 0
	var n_copa := 0
	var n_roca := 0
	var n_hierba := 0

	for k in 130:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var azar := rng.randf()
		var s := rng.randf_range(0.8, 1.7)
		var tipo := rng.randf()
		var giro := rng.randf() * TAU
		var tono := rng.randf()
		var h: float = t.natural(ox + lx, oz + lz)
		if h < 1.4 or h > 26.0 or azar > t.densidad_bosque(ox + lx, oz + lz) or _ny(t, ox + lx, oz + lz) < 0.82 or t.en_claro(ox + lx, oz + lz) or t.en_desierto(ox + lx, oz + lz):
			continue
		var pos := Vector3(lx, h - 0.1, lz)
		var b := Basis(Vector3.UP, giro).scaled(Vector3(s, s, s))
		_inst(tronco, b, pos + Vector3(0, 1.5 * s, 0), Color("5a4331").darkened(tono * 0.25))
		var i_tronco := n_tronco
		n_tronco += 1
		var i_copa: int
		var copa_tipo: int
		if h > 12.0 or tipo < 0.45:
			_inst(cono, b, pos + Vector3(0, 3.6 * s, 0), Color("2f5a3a").lightened(tono * 0.2))
			i_copa = n_cono
			copa_tipo = 0
			n_cono += 1
		else:
			_inst(copa, b, pos + Vector3(0, 3.4 * s, 0), Color("4a8a3c").lightened(tono * 0.25))
			i_copa = n_copa
			copa_tipo = 1
			n_copa += 1
		recs.append_array([T_ARBOL, ox + lx, h, oz + lz, s, i_tronco, i_copa, obst.size() / 3, copa_tipo])
		obst.append_array([ox + lx, oz + lz, 0.3 * s])

	for k in 16:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var s := rng.randf_range(0.5, 2.2)
		var giro := rng.randf() * TAU
		var azar := rng.randf()
		var tono := rng.randf()
		var h: float = t.natural(ox + lx, oz + lz)
		if h < -0.4:
			continue
		var steep := _ny(t, ox + lx, oz + lz) < 0.88
		if not ((steep and azar < 0.7) or azar < 0.12) or t.en_claro(ox + lx, oz + lz):
			continue
		var b := Basis(Vector3.UP, giro).scaled(Vector3(s * 1.2, s * 0.8, s))
		_inst(roca, b, Vector3(lx, h + 0.25 * s, lz), Color("7d7b82").lightened(tono * 0.2))
		recs.append_array([T_ROCA, ox + lx, h, oz + lz, s, n_roca, -1, obst.size() / 3, 0])
		n_roca += 1
		obst.append_array([ox + lx, oz + lz, 0.95 * s])

	for k in 380:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var azar := rng.randf()
		var s := rng.randf_range(0.7, 1.5)
		var giro := rng.randf() * TAU
		var tono := rng.randf()
		var h: float = t.natural(ox + lx, oz + lz)
		if h < 1.1 or h > 20.0 or azar > 0.35 + 0.5 * (1.0 - t.densidad_bosque(ox + lx, oz + lz)) or t.en_desierto(ox + lx, oz + lz):
			continue
		if _ny(t, ox + lx, oz + lz) < 0.85:
			continue
		_inst(hierba, Basis(Vector3.UP, giro).scaled(Vector3(s, s, s)), Vector3(lx, h, lz), Color("6f9a4a").lightened(tono * 0.3).darkened((1.0 - tono) * 0.1))
		n_hierba += 1

	for k in 40:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var azar := rng.randf()
		var giro := rng.randf() * TAU
		var largo := rng.randf_range(0.6, 1.3)
		var h: float = t.natural(ox + lx, oz + lz)
		if h < 1.4 or h > 26.0 or azar > t.densidad_bosque(ox + lx, oz + lz) * 0.7 + 0.05 or t.en_desierto(ox + lx, oz + lz):
			continue
		var b := Basis(Vector3.UP, giro) * Basis(Vector3(0, 0, 1), PI / 2.0) * Basis.from_scale(Vector3(1, largo, 1))
		_inst(rama, b, Vector3(lx, h + 0.07, lz), Color("6b4a30").lightened(rng.randf() * 0.2))
		recs.append_array([T_RAMA, ox + lx, h + 0.07, oz + lz, 1.0, n_rama, -1, -1, 0])
		n_rama += 1

	for k in 24:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var azar := rng.randf()
		var giro := rng.randf() * TAU
		var s := rng.randf_range(0.7, 1.3)
		var h: float = t.natural(ox + lx, oz + lz)
		if h < 0.6 or h > 26.0 or azar > 0.5 or _ny(t, ox + lx, oz + lz) < 0.8:
			continue
		_inst(piedra, Basis(Vector3.UP, giro).scaled(Vector3(s, s * 0.7, s)), Vector3(lx, h + 0.08, lz), Color("8a8a92").lightened(rng.randf() * 0.25))
		recs.append_array([T_PIEDRA, ox + lx, h + 0.08, oz + lz, 1.0, n_piedra, -1, -1, 0])
		n_piedra += 1

	for k in 60:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var azar := rng.randf()
		var giro := rng.randf() * TAU
		var h: float = t.natural(ox + lx, oz + lz)
		if h < 1.3 or h > 18.0 or azar > 0.25 or _ny(t, ox + lx, oz + lz) < 0.85 or t.en_desierto(ox + lx, oz + lz):
			continue
		_inst(fibra, Basis(Vector3.UP, giro).scaled(Vector3(1.8, 1.8, 1.8)), Vector3(lx, h, lz), Color("c9b45a").lightened(rng.randf() * 0.2))
		recs.append_array([T_FIBRA, ox + lx, h, oz + lz, 1.0, n_fibra, -1, -1, 0])
		n_fibra += 1

	var baya := PackedFloat32Array()
	var seta := PackedFloat32Array()
	var n_baya := 0
	var n_seta := 0
	for k in 50:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var azar := rng.randf()
		var clase := rng.randf()
		var h: float = t.natural(ox + lx, oz + lz)
		if h < 1.3 or h > 20.0 or azar > 0.3 or _ny(t, ox + lx, oz + lz) < 0.85 or t.en_desierto(ox + lx, oz + lz):
			continue
		if clase < 0.55:
			_inst(baya, Basis.IDENTITY, Vector3(lx, h + 0.25, lz), Color("8a2f5c"))
			recs.append_array([T_BAYA, ox + lx, h, oz + lz, 1.0, n_baya, -1, -1, 0])
			n_baya += 1
		else:
			var roja := clase > 0.85
			_inst(seta, Basis.IDENTITY, Vector3(lx, h + 0.12, lz), Color("d23a2a") if roja else Color("b08a5a"))
			recs.append_array([T_SETA_ROJA if roja else T_SETA, ox + lx, h, oz + lz, 1.0, n_seta, -1, -1, 0])
			n_seta += 1

	# El Bosque de Lumen, al norte: plantas que brillan de noche.
	var lumen := PackedFloat32Array()
	var n_lumen := 0
	for k in 90:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var azar := rng.randf()
		var s := rng.randf_range(0.6, 1.6)
		var h: float = t.natural(ox + lx, oz + lz)
		if oz + lz > LUMEN_Z or t.en_desierto(ox + lx, oz + lz) or h < 1.3 or h > 24.0 or azar > t.densidad_bosque(ox + lx, oz + lz):
			continue
		_inst(lumen, Basis.from_scale(Vector3(s, s, s)), Vector3(lx, h + 0.25 * s, lz), Color("3ac8b0") if azar < 0.2 else Color("7a7ae0"))
		n_lumen += 1

	# El pantano: juncos y cortezas amargas. Van los últimos para no cambiar lo que ya había.
	var junco := PackedFloat32Array()
	var corteza := PackedFloat32Array()
	var n_junco := 0
	var n_corteza := 0
	for k in 260:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var azar := rng.randf()
		var giro := rng.randf() * TAU
		var h: float = t.natural(ox + lx, oz + lz)
		if not t.en_pantano(ox + lx, oz + lz) or h < -0.5 or h > 22.0:
			continue
		if azar < 0.05:
			_inst(corteza, Basis(Vector3.UP, giro), Vector3(lx, h + 0.35, lz), Color("8a5a2a"))
			recs.append_array([T_CORTEZA, ox + lx, h, oz + lz, 1.0, n_corteza, -1, -1, 0])
			n_corteza += 1
		else:
			_inst(junco, Basis(Vector3.UP, giro).scaled(Vector3(1.2, 2.2 + azar, 1.2)), Vector3(lx, h, lz), Color("8a8a4a").darkened(azar * 0.3))
			n_junco += 1

	# Las montañas: vetas de hierro y cristales, también al final.
	var hierro := PackedFloat32Array()
	var cristal := PackedFloat32Array()
	var n_hierro := 0
	var n_cristal := 0
	for k in 120:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var azar := rng.randf()
		var giro := rng.randf() * TAU
		var h: float = t.natural(ox + lx, oz + lz)
		if not t.en_montana(ox + lx, oz + lz) or h < 6.0 or azar > 0.07:
			continue
		if azar < 0.04:
			_inst(hierro, Basis(Vector3.UP, giro), Vector3(lx, h + 0.2, lz), Color("a0603a"))
			recs.append_array([T_HIERRO, ox + lx, h, oz + lz, 1.0, n_hierro, -1, -1, 0])
			n_hierro += 1
		else:
			_inst(cristal, Basis(Vector3.UP, giro), Vector3(lx, h + 0.45, lz), Color("9ae0f0"))
			recs.append_array([T_CRISTAL, ox + lx, h, oz + lz, 1.0, n_cristal, -1, -1, 0])
			n_cristal += 1

	# El desierto: vidrio y savia fósil.
	var vidrio := PackedFloat32Array()
	var savia := PackedFloat32Array()
	var n_vidrio := 0
	var n_savia := 0
	for k in 100:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var azar := rng.randf()
		var giro := rng.randf() * TAU
		var h: float = t.natural(ox + lx, oz + lz)
		if not t.en_desierto(ox + lx, oz + lz) or h < 0.5 or h > 22.0 or azar > 0.08:
			continue
		if azar < 0.05:
			_inst(vidrio, Basis(Vector3.UP, giro) * Basis(Vector3(0, 0, 1), 0.5), Vector3(lx, h + 0.25, lz), Color("a8e0d0"))
			recs.append_array([T_VIDRIO, ox + lx, h, oz + lz, 1.0, n_vidrio, -1, -1, 0])
			n_vidrio += 1
		else:
			_inst(savia, Basis(Vector3.UP, giro), Vector3(lx, h + 0.15, lz), Color("e09a30"))
			recs.append_array([T_SAVIA, ox + lx, h, oz + lz, 1.0, n_savia, -1, -1, 0])
			n_savia += 1

	# Las Cumbres: hielo eterno y aleación de los Tejedores.
	var hielo := PackedFloat32Array()
	var aleacion := PackedFloat32Array()
	var n_hielo := 0
	var n_aleacion := 0
	for k in 100:
		var lx := rng.randf() * N
		var lz := rng.randf() * N
		var azar := rng.randf()
		var giro := rng.randf() * TAU
		var h: float = t.natural(ox + lx, oz + lz)
		if not t.en_cumbres(ox + lx, oz + lz) or h < 16.0 or azar > 0.07 or t.en_claro(ox + lx, oz + lz):
			continue
		if azar < 0.04:
			_inst(hielo, Basis(Vector3.UP, giro), Vector3(lx, h + 0.45, lz), Color("c8ecff"))
			recs.append_array([T_HIELO, ox + lx, h, oz + lz, 1.0, n_hielo, -1, -1, 0])
			n_hielo += 1
		else:
			_inst(aleacion, Basis(Vector3.UP, giro), Vector3(lx, h + 0.2, lz), Color("d8b8ff"))
			recs.append_array([T_ALEACION, ox + lx, h, oz + lz, 1.0, n_aleacion, -1, -1, 0])
			n_aleacion += 1

	return {
		"hielo": hielo, "n_hielo": n_hielo, "aleacion": aleacion, "n_aleacion": n_aleacion,
		"vidrio": vidrio, "n_vidrio": n_vidrio, "savia": savia, "n_savia": n_savia,
		"hierro": hierro, "n_hierro": n_hierro, "cristal": cristal, "n_cristal": n_cristal,
		"junco": junco, "n_junco": n_junco, "corteza": corteza, "n_corteza": n_corteza,
		"lumen": lumen, "n_lumen": n_lumen,
		"baya": baya, "n_baya": n_baya, "seta": seta, "n_seta": n_seta,
		"rec": recs, "rama": rama, "n_rama": n_rama, "piedra": piedra, "n_piedra": n_piedra, "fibra": fibra, "n_fibra": n_fibra,
		"cx": tx, "cz": tz, "verts": verts, "normales": normales, "colores": colores, "alturas": alturas,
		"tronco": tronco, "n_tronco": n_tronco, "cono": cono, "n_cono": n_cono, "copa": copa, "n_copa": n_copa,
		"roca": roca, "n_roca": n_roca, "hierba": hierba, "n_hierba": n_hierba, "obst": obst,
	}


# Cuánto "mira hacia arriba" el suelo: 1 es llano, 0 es una pared.
static func _ny(t, x: float, z: float) -> float:
	var l: float = t.natural(x - 1.0, z)
	var r: float = t.natural(x + 1.0, z)
	var a: float = t.natural(x, z - 1.0)
	var b: float = t.natural(x, z + 1.0)
	return Vector3(l - r, 2.0, a - b).normalized().y


static func _color(h: float, ny: float, mezcla: int) -> Color:
	var v := float(posmod(mezcla, 7)) / 7.0
	var c: Color
	if h < -0.2:
		c = Color("7d7a62")
	elif h < 1.0:
		c = Color("cdbd8e")
	elif h < 1.8:
		c = Color("cdbd8e").lerp(Color("507d3b"), (h - 1.0) / 0.8)
	else:
		c = Color("507d3b").lerp(Color("3f6a34"), v)
	c = c.lerp(Color("7d7b82"), smoothstep(0.86, 0.70, ny))
	c = c.lerp(Color("7d7b82"), smoothstep(22.0, 28.0, h))
	c = c.lerp(Color("aab4c4").lerp(Color("8f98a8"), v), smoothstep(33.0, 37.0, h))  # nieve
	return c.darkened(v * 0.10)


# Añade una instancia a un MultiMesh: 12 números de la transformación y 4 del color.
static func _inst(buf: PackedFloat32Array, b: Basis, o: Vector3, c: Color) -> void:
	buf.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, c.r, c.g, c.b, c.a])


func montar(d: Dictionary, rec: Dictionary, retirados: Dictionary, terreno) -> void:
	empezar(d, rec)
	acabar(d, rec, retirados, terreno)


# En dos partes, para poder repartirlas en dos imágenes y no dar un tirón al explorar.
func empezar(d: Dictionary, rec: Dictionary) -> void:
	cx = d["cx"]
	cz = d["cz"]
	position = Vector3(cx * N, 0.0, cz * N)
	obstaculos = d["obst"]
	recolectables = d["rec"]

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = d["verts"]
	arrays[Mesh.ARRAY_NORMAL] = d["normales"]
	arrays[Mesh.ARRAY_COLOR] = d["colores"]
	arrays[Mesh.ARRAY_INDEX] = indices()
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var suelo := MeshInstance3D.new()
	suelo.mesh = malla
	suelo.material_override = rec["suelo"]
	add_child(suelo)
	_suelo = suelo

	var forma := HeightMapShape3D.new()
	forma.map_width = V
	forma.map_depth = V
	forma.map_data = d["alturas"]
	_forma = forma
	var choque := CollisionShape3D.new()
	choque.shape = forma
	var cuerpo := StaticBody3D.new()
	cuerpo.position = Vector3(N / 2.0, 0.0, N / 2.0)  # el choque está centrado en su punto medio
	cuerpo.add_child(choque)
	add_child(cuerpo)

	multis["tronco"] = _multi(d["tronco"], d["n_tronco"], rec["tronco"], rec["mat_color"], true, 0.0)
	multis["cono"] = _multi(d["cono"], d["n_cono"], rec["cono"], rec["mat_color"], true, 0.0)
	multis["copa"] = _multi(d["copa"], d["n_copa"], rec["copa"], rec["mat_color"], true, 0.0)
	multis["roca"] = _multi(d["roca"], d["n_roca"], rec["roca"], rec["mat_color"], true, 0.0)
	multis["hierba"] = _multi(d["hierba"], d["n_hierba"], rec["hierba"], rec["mat_hierba"], false, 90.0)
	multis["rama"] = _multi(d["rama"], d["n_rama"], rec["rama"], rec["mat_color"], true, 0.0)
	multis["piedra"] = _multi(d["piedra"], d["n_piedra"], rec["piedra"], rec["mat_piedra"], true, 0.0)
	multis["fibra"] = _multi(d["fibra"], d["n_fibra"], rec["hierba"], rec["mat_hierba"], false, 0.0)
	multis["baya"] = _multi(d["baya"], d["n_baya"], rec["baya"], rec["mat_baya"], true, 0.0)
	multis["seta"] = _multi(d["seta"], d["n_seta"], rec["seta"], rec["mat_seta"], true, 0.0)
	multis["lumen"] = _multi(d["lumen"], d["n_lumen"], rec["lumen"], rec["mat_lumen"], false, 140.0)
	multis["hielo"] = _multi(d["hielo"], d["n_hielo"], rec["cristal"], rec["mat_color"], true, 0.0)
	multis["aleacion"] = _multi(d["aleacion"], d["n_aleacion"], rec["hierro"], rec["mat_color"], true, 0.0)
	multis["vidrio"] = _multi(d["vidrio"], d["n_vidrio"], rec["vidrio"], rec["mat_color"], true, 0.0)
	multis["savia"] = _multi(d["savia"], d["n_savia"], rec["savia"], rec["mat_color"], true, 0.0)
	multis["hierro"] = _multi(d["hierro"], d["n_hierro"], rec["hierro"], rec["mat_color"], true, 0.0)
	multis["cristal"] = _multi(d["cristal"], d["n_cristal"], rec["cristal"], rec["mat_color"], true, 0.0)
	multis["junco"] = _multi(d["junco"], d["n_junco"], rec["hierba"], rec["mat_hierba"], false, 110.0)
	multis["corteza"] = _multi(d["corteza"], d["n_corteza"], rec["corteza"], rec["mat_color"], true, 0.0)


func acabar(d: Dictionary, rec: Dictionary, retirados: Dictionary, terreno) -> void:
	if rec.has("vestido"):
		rec["vestido"].vestir(self, d)
	for k in recolectables.size() / PASO:
		for c in terreno.despejes:
			if Vector2(recolectables[k * PASO + 1] - c.x, recolectables[k * PASO + 3] - c.y).length() < c.z:
				retirados[Vector3i(cx, cz, k)] = true
	# Lo que el jugador ya retiró de este trozo sigue retirado cuando vuelve a cargarse.
	for k in recolectables.size() / PASO:
		if retirados.has(Vector3i(cx, cz, k)):
			ocultar(k)
	remover(terreno, terreno.cambios)


# Pone el suelo como lo ha dejado el pico: su forma, su choque y su color (tierra a la vista, en la transparencia).
func remover(terreno, parte: Dictionary) -> void:
	var ox := cx * N
	var oz := cz * N
	var mios := parte.keys().filter(func(v): return v.x >= ox - 1 and v.y >= oz - 1 and v.x <= ox + N + 1 and v.y <= oz + N + 1)
	if mios.is_empty():
		return
	var datos := _suelo.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
	var normales: PackedVector3Array = datos[Mesh.ARRAY_NORMAL]
	var colores: PackedColorArray = datos[Mesh.ARRAY_COLOR]
	var alturas := _forma.map_data
	var rehacer := {}
	var pelar := {}
	for v in mios:
		var i: int = v.x - ox
		var j: int = v.y - oz
		if i >= 0 and j >= 0 and i <= N and j <= N:
			var k := j * V + i
			var h: float = terreno.altura(v.x, v.y)
			verts[k].y = h
			alturas[k] = h
			colores[k].a = 1.0 - clampf(absf(parte[v]) * 5.0, 0.0, 1.0)
		for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = Vector2i(i, j) + d
			if q.x >= 0 and q.y >= 0 and q.x <= N and q.y <= N:
				rehacer[q] = true
		for d in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
			if not _pelado.has(v + d):
				_pelado[v + d] = true
				pelar[v + d] = true
	var h_en := func(i: int, j: int) -> float:
		return alturas[j * V + i] if i >= 0 and j >= 0 and i <= N and j <= N else terreno.altura(ox + i, oz + j)
	for q in rehacer:
		normales[q.y * V + q.x] = Vector3(h_en.call(q.x - 1, q.y) - h_en.call(q.x + 1, q.y), 2.0, h_en.call(q.x, q.y - 1) - h_en.call(q.x, q.y + 1)).normalized()
	datos[Mesh.ARRAY_VERTEX] = verts
	datos[Mesh.ARRAY_NORMAL] = normales
	datos[Mesh.ARRAY_COLOR] = colores
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos)
	_suelo.mesh = malla
	_forma.map_data = alturas
	if not pelar.is_empty():
		segar(pelar, 1.0)


# Esconde una cosa recolectable (árbol talado, rama cogida...) y quita su obstáculo.
func ocultar(k: int) -> void:
	var b := k * PASO
	var nulo := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var i1 := int(recolectables[b + 5])
	var i2 := int(recolectables[b + 6])
	for par in nuevos.get(k, []):
		par[0].set_instance_transform(par[1], nulo)
	match int(recolectables[b]):
		T_ARBOL:
			multis["tronco"].set_instance_transform(i1, nulo)
			multis["cono" if int(recolectables[b + 8]) == 0 else "copa"].set_instance_transform(i2, nulo)
		T_ROCA:
			multis["roca"].set_instance_transform(i1, nulo)
		T_RAMA:
			multis["rama"].set_instance_transform(i1, nulo)
		T_PIEDRA:
			multis["piedra"].set_instance_transform(i1, nulo)
		T_FIBRA:
			multis["fibra"].set_instance_transform(i1, nulo)
		T_BAYA:
			multis["baya"].set_instance_transform(i1, nulo)
		T_SETA, T_SETA_ROJA:
			multis["seta"].set_instance_transform(i1, nulo)
		T_HIELO:
			multis["hielo"].set_instance_transform(i1, nulo)
		T_ALEACION:
			multis["aleacion"].set_instance_transform(i1, nulo)
		T_VIDRIO:
			multis["vidrio"].set_instance_transform(i1, nulo)
		T_SAVIA:
			multis["savia"].set_instance_transform(i1, nulo)
		T_HIERRO:
			multis["hierro"].set_instance_transform(i1, nulo)
		T_CRISTAL:
			multis["cristal"].set_instance_transform(i1, nulo)
		T_CORTEZA:
			multis["corteza"].set_instance_transform(i1, nulo)
	var o := int(recolectables[b + 7])
	if o >= 0:
		obstaculos[o * 3 + 2] = 0.0


# Quita la hierba y las matas que asomarían por el suelo de una obra. Vuelven si se quita la obra y el trozo se carga otra vez.
func segar(casillas: Dictionary, lado: float) -> void:
	for nodo in get_children():
		var mio: bool = nodo is MultiMeshInstance3D and multis.get("hierba") == nodo.multimesh
		if not mio and not nodo.get_meta("clase", "") in ["hierba", "juncos", "planta"]:
			continue
		var mm: MultiMesh = nodo.multimesh
		var origen: Vector3 = position + nodo.position
		var buf := mm.buffer
		for b in range(0, buf.size(), buf.size() / mm.instance_count):
			if casillas.has(Vector2i(floori((origen.x + buf[b + 3]) / lado), floori((origen.z + buf[b + 11]) / lado))):
				for i in [0, 1, 2, 4, 5, 6, 8, 9, 10]:
					buf[b + i] = 0.0
		mm.buffer = buf


func _multi(buf: PackedFloat32Array, n: int, malla: Mesh, mat: Material, sombra: bool, vista_max: float) -> MultiMesh:
	if n == 0:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = malla
	mm.instance_count = n
	mm.buffer = buf
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vista_max > 0.0:
		inst.visibility_range_end = vista_max
	add_child(inst)
	return mm
