extends Node3D
# Árboles, plantas, hierba, rocas del juego y algas luminosas de la escena de referencia (etapa 1B).
# Las formas y las hojas se fabrican aquí. Los árboles y las rocas van exactamente donde los pone el juego
# (lee Trozo.generar, sin cambiarlo), para poder sustituirlos más adelante sin mover nada.

const Trozo := preload("res://mundo/trozo.gd")
const ALCANCE := 420.0  # hasta dónde se ven árboles en las colinas
const CERCA_ARBOL := 70.0

var _terreno
var _centro: Vector3
var _azar := RandomNumberGenerator.new()
var algas: StandardMaterial3D

# Geometría que se está construyendo. Los colores por punto van en lineal: los escritos a mano se convierten.
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _c := PackedColorArray()
var _t := PackedFloat32Array()  # hacia dónde corre la textura; solo en los troncos, para su relieve
var _i := PackedInt32Array()


func crear(terreno, centro: Vector3, roca_mallas: Array, roca_piel: Material) -> void:
	_terreno = terreno
	_centro = centro
	_azar.seed = 1847
	var shader: Shader = preload("res://arte/planta.gdshader")

	var arboles := crear_arboles(shader)
	var torcidos: Array = arboles[0]
	var pinos: Array = arboles[1]
	var plantas := crear_plantas(shader)
	var matas: Array = plantas["matas"]
	var helecho: Mesh = plantas["helecho"]
	var arbusto: Mesh = plantas["arbusto"]

	_poner_del_juego(torcidos, pinos, helecho, arbusto, roca_mallas, roca_piel)
	_poner_hierba(matas)
	_poner_algas()


# Cuatro formas de cada árbol, en dos niveles de detalle: [torcidos, pinos], cada uno [forma][cerca, lejos].
func crear_arboles(shader: Shader, verde_torcido := Color("5f7c3e"), verde_pino := Color("3f6444"), tronco := "bark_willow_02") -> Array:
	var hoja_torcido := _material(shader, _textura_hojas(verde_torcido, 46, 0.34, 1), 0.35, 0.025)
	var hoja_pino := _material(shader, _textura_hojas(verde_pino, 90, 0.2, 2), 0.25, 0.015)
	var corteza := _corteza(tronco, Color(1.25, 1.2, 1.12))
	var corteza_pino := _corteza("pine_bark", Color(1.35, 1.25, 1.2))
	var torcidos := []
	var pinos := []
	for k in 4:
		torcidos.append([_torcido(k, true, corteza, hoja_torcido), _torcido(k, false, corteza, hoja_torcido)])
		pinos.append([_pino(k, true, corteza_pino, hoja_pino), _pino(k, false, corteza_pino, hoja_pino)])
	return [torcidos, pinos]


# Hierba (dos de pradera y una de duna), helecho, arbusto y la mata dorada que da fibra.
func crear_plantas(shader: Shader) -> Dictionary:
	var hierba := _material(shader, null, 0.45, 0.03)
	hierba.set_shader_parameter("se_apaga_desde", 45.0)
	hierba.set_shader_parameter("se_apaga_hasta", 62.0)
	var matas := [_mata_hierba(hierba, 0.42, Color("4d6b2c"), Color("a5b866")), _mata_hierba(hierba, 0.34, Color("556f30"), Color("b9c272")),
		_mata_hierba(hierba, 0.6, Color("56644a"), Color("93a076"))]
	var hoja_mata := _material(shader, _textura_hojas(Color("6b8a45"), 55, 0.3, 3), 0.35, 0.02)
	return {"matas": matas, "helecho": _helecho(_material(shader, null, 0.4, 0.02)), "arbusto": _arbusto(hoja_mata),
		"fibra": _mata_fibra(_material(shader, null, 0.5, 0.02))}


# La fibra se recoge: tallos altos y dorados con espiga, que no se confunden con la hierba.
func _mata_fibra(mat: Material) -> ArrayMesh:
	_azar.seed = 913
	for k in 16:
		var ang := _azar.randf() * TAU
		var dir := Vector3(cos(ang), 0, sin(ang))
		var pie := dir * _azar.randf_range(0.0, 0.14)
		var cima := pie + Vector3(0, _azar.randf_range(0.6, 0.95), 0) + dir * _azar.randf_range(0.08, 0.32)
		var lado := dir.cross(Vector3.UP) * 0.014
		var base := _v.size()
		var abajo := Color("8a6a1e").srgb_to_linear()
		abajo.a = 0.0
		var arriba := Color("e8b82c").srgb_to_linear()
		arriba.a = 0.7
		_vertice(pie - lado, Vector3.UP, Vector2.ZERO, abajo)
		_vertice(pie + lado, Vector3.UP, Vector2.ZERO, abajo)
		_vertice(cima + lado * 0.5, Vector3.UP, Vector2.ZERO, arriba)
		_vertice(cima - lado * 0.5, Vector3.UP, Vector2.ZERO, arriba)
		_cuadro(base)
		var espiga := Color("ffd84a").srgb_to_linear()
		espiga.a = 0.8
		base = _v.size()
		_vertice(cima, Vector3.UP, Vector2.ZERO, espiga)
		_vertice(cima + Vector3(0, 0.07, 0) + lado * 2.4, Vector3.UP, Vector2.ZERO, espiga)
		_vertice(cima + Vector3(0, 0.18, 0), Vector3.UP, Vector2.ZERO, espiga)
		_vertice(cima + Vector3(0, 0.07, 0) - lado * 2.4, Vector3.UP, Vector2.ZERO, espiga)
		_cuadro(base)
	var malla := ArrayMesh.new()
	_superficie(malla, mat)
	return malla


func _material(shader: Shader, textura: Texture2D, trasluz: float, temblor: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	if textura == null:
		var blanco := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		blanco.fill(Color.WHITE)
		textura = ImageTexture.create_from_image(blanco)
	m.set_shader_parameter("textura", textura)
	m.set_shader_parameter("trasluz", trasluz)
	m.set_shader_parameter("temblor", temblor)
	return m


func _corteza(textura: String, tinte: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://arte/corteza.gdshader")
	m.set_shader_parameter("textura", load("res://arte/texturas/%s/color.jpg" % textura))
	m.set_shader_parameter("relieve", load("res://arte/texturas/%s/normal.jpg" % textura))
	m.set_shader_parameter("tinte", Vector3(tinte.r, tinte.g, tinte.b))
	return m


# --- Texturas fabricadas ---

# Un ramillete de hojas sobre fondo transparente.
func _textura_hojas(verde: Color, cuantas: int, largo: float, semilla: int) -> ImageTexture:
	const T := 256
	var a := RandomNumberGenerator.new()
	a.seed = semilla
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	img.fill(Color(verde, 0.0))
	for k in cuantas:
		var r := sqrt(a.randf()) * 0.40
		var ang := a.randf() * TAU
		var c := Vector2(0.5, 0.5) + Vector2.from_angle(ang) * r
		var dir := Vector2.from_angle(ang + a.randf_range(-0.9, 0.9))
		var l := largo * 0.5 * a.randf_range(0.7, 1.25) * T
		var ancho := l * a.randf_range(0.28, 0.42)
		var tono := verde.lightened(a.randf_range(0.0, 0.28)) if a.randf() < 0.6 else verde.darkened(a.randf_range(0.0, 0.35))
		var cp := c * T
		for y in range(maxi(0, int(cp.y - l)), mini(T, int(cp.y + l) + 1)):
			for x in range(maxi(0, int(cp.x - l)), mini(T, int(cp.x + l) + 1)):
				var d := Vector2(x, y) - cp
				var u := d.dot(dir) / l
				var w := d.dot(dir.orthogonal()) / ancho
				if absf(u) < 1.0 and absf(w) < 1.0 - u * u:  # forma de hoja, en punta por los dos lados
					var sombra := 1.0 - 0.25 * absf(w) if absf(w) > 0.06 else 1.18  # nervio central claro
					img.set_pixel(x, y, Color(tono.r * sombra, tono.g * sombra, tono.b * sombra, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- Piezas de geometría ---

func _vertice(p: Vector3, n: Vector3, uv: Vector2, color: Color) -> void:
	_v.append(p)
	_n.append(n)
	_uv.append(uv)
	_c.append(color)


func _cuadro(a: int) -> void:
	_i.append_array([a, a + 1, a + 2, a, a + 2, a + 3])


# Cuánto mueve el viento un punto según su altura en el árbol.
func _viento(y: float) -> float:
	return clampf(pow(maxf(y, 0.0) / 6.0, 2.0), 0.0, 1.0)


func _tubo(puntos: Array, radios: Array, lados: int) -> void:
	var base := _v.size()
	var largo := 0.0
	var vuelta := maxf(TAU * radios[0], 0.7)  # la corteza da una vuelta al tubo; así no sale estirada
	for k in puntos.size():
		var p: Vector3 = puntos[k]
		var dir: Vector3 = (puntos[mini(k + 1, puntos.size() - 1)] - puntos[maxi(k - 1, 0)]).normalized()
		var lado := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD).normalized()
		var otro := dir.cross(lado)
		if k > 0:
			largo += p.distance_to(puntos[k - 1])
		for s in lados + 1:
			var ang := TAU * s / lados
			var n := lado * cos(ang) + otro * sin(ang)
			_vertice(p + n * radios[k], n, Vector2(float(s) / lados, -largo / vuelta), Color(1, 1, 1, _viento(p.y) * 0.6))
			var hacia := otro * cos(ang) - lado * sin(ang)
			_t.append_array([hacia.x, hacia.y, hacia.z, 1.0])
	for k in puntos.size() - 1:
		for s in lados:
			var a := base + k * (lados + 1) + s
			_i.append_array([a, a + lados + 1, a + 1, a + 1, a + lados + 1, a + lados + 2])


# Una tarjeta con hojas. "copa" es el centro de la copa: las normales salen de ahí y la luz la redondea.
func _tarjeta(c: Vector3, lado: Vector3, arriba: Vector3, copa: Vector3, tono: float) -> void:
	var n := ((c - copa).normalized() + Vector3.UP * 0.7).normalized()
	var base := _v.size()
	var esquinas := [[-lado - arriba, Vector2(0, 1)], [lado - arriba, Vector2(1, 1)], [lado + arriba, Vector2(1, 0)], [-lado + arriba, Vector2(0, 0)]]
	for e in esquinas:
		var p: Vector3 = c + e[0]
		_vertice(p, n, e[1], Color(tono, tono, tono, _viento(p.y)))
	_cuadro(base)


# Un puñado de tarjetas en una bola aplastada.
func _ramillete(c: Vector3, radio: float, plano: float, cuantas: int, tam: float, copa: Vector3) -> void:
	for k in cuantas:
		var d := Vector3(_azar.randfn(), _azar.randfn(), _azar.randfn()).normalized() * radio * pow(_azar.randf(), 0.4)
		d.y *= plano
		var lado := Vector3(_azar.randfn(), _azar.randfn() * 0.5, _azar.randfn()).normalized() * tam * 0.5
		var arriba := lado.cross(Vector3(_azar.randfn(), 1.0 + _azar.randf(), _azar.randfn()).normalized()).normalized() * tam * 0.5
		# Más oscuro por abajo y por dentro: da profundidad sin más sombras.
		var tono := clampf(0.78 + d.y / radio * 0.45 + _azar.randf_range(-0.08, 0.12), 0.45, 1.15)
		_tarjeta(c + d, lado, arriba, copa, tono)


# Cierra lo acumulado como una superficie de la malla.
func _superficie(malla: ArrayMesh, mat: Material) -> void:
	var datos := []
	datos.resize(Mesh.ARRAY_MAX)
	datos[Mesh.ARRAY_VERTEX] = _v
	datos[Mesh.ARRAY_NORMAL] = _n
	datos[Mesh.ARRAY_TEX_UV] = _uv
	datos[Mesh.ARRAY_COLOR] = _c
	datos[Mesh.ARRAY_INDEX] = _i
	if not _t.is_empty():
		datos[Mesh.ARRAY_TANGENT] = _t
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos)
	malla.surface_set_material(malla.get_surface_count() - 1, mat)
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_uv = PackedVector2Array()
	_c = PackedColorArray()
	_t = PackedFloat32Array()
	_i = PackedInt32Array()


# --- Las plantas ---

# Árbol de costa, inclinado tierra adentro por el viento. Mide unos 5,5 m con escala 1.
func _torcido(forma: int, detalle: bool, corteza: Material, hojas: Material) -> ArrayMesh:
	_azar.seed = 100 + forma
	var malla := ArrayMesh.new()
	var sesgo := _azar.randf_range(-0.5, 0.5)
	var medio := Vector3(sesgo, 1.9, -0.25)
	var cima := Vector3(sesgo * 0.3, 3.5, -1.1)
	var tronco := [Vector3(0, -0.2, 0), Vector3(sesgo * 0.55, 0.9, 0.05), medio, Vector3(sesgo * 0.8, 2.8, -0.65), cima]
	_tubo(tronco, [0.3, 0.23, 0.18, 0.13, 0.07], 8 if detalle else 4)
	var copa := Vector3(sesgo * 0.2, 3.6, -1.3)
	var racimos := []
	for k in 6:
		var ang := TAU * k / 6.0 + _azar.randf_range(-0.4, 0.4)
		var fin := copa + Vector3(cos(ang) * _azar.randf_range(0.9, 1.8), _azar.randf_range(-0.2, 0.9), sin(ang) * _azar.randf_range(0.7, 1.5) - 0.3)
		racimos.append(fin)
		if detalle:
			var sale: Vector3 = tronco[2 + k % 3]
			_tubo([sale, sale.lerp(fin, 0.55) + Vector3(0, 0.25, 0), fin], [0.09, 0.05, 0.02], 4)
	racimos.append(copa + Vector3(0, 0.7, -0.2))
	_superficie(malla, corteza)
	for r in racimos:
		if detalle:
			_ramillete(r, 1.05, 0.6, 46, 0.85, copa)
		else:
			_ramillete(r, 0.95, 0.6, 7, 1.7, copa)
	_superficie(malla, hojas)
	return malla


# Pino de costa, alto y estrecho. Unos 6,5 m con escala 1.
func _pino(forma: int, detalle: bool, corteza: Material, hojas: Material) -> ArrayMesh:
	_azar.seed = 200 + forma
	var malla := ArrayMesh.new()
	var alto := _azar.randf_range(6.0, 7.0)
	var tuerce := Vector3(_azar.randf_range(-0.2, 0.2), 0, _azar.randf_range(-0.45, -0.1))
	_tubo([Vector3(0, -0.2, 0), tuerce * 0.3 + Vector3(0, alto * 0.5, 0), tuerce + Vector3(0, alto, 0)], [0.28, 0.16, 0.03], 8 if detalle else 4)
	_superficie(malla, corteza)
	var pisos := 9 if detalle else 4
	for p in pisos:
		var f := float(p) / (pisos - 1)
		var y := lerpf(alto * 0.3, alto * 0.98, f)
		var radio := lerpf(1.9, 0.25, f)
		var eje := tuerce * (y / alto) + Vector3(0, y, 0)
		var ramas := 6 if detalle else 4
		for k in ramas:
			var ang := TAU * k / ramas + p * 0.9 + _azar.randf_range(-0.3, 0.3)
			var fin := eje + Vector3(cos(ang), _azar.randf_range(-0.35, -0.1), sin(ang)) * radio * 0.72
			var copa := eje + Vector3(0, -0.6, 0)
			if detalle:
				_ramillete(fin, radio * 0.45 + 0.15, 0.45, 8, 0.45 + radio * 0.25, copa)
			else:
				_ramillete(fin, radio * 0.5 + 0.35, 0.8, 4, 1.0 + radio * 0.6, copa)
	_superficie(malla, hojas)
	return malla


# Una mata: briznas curvas que se afinan hacia la punta.
func _mata_hierba(mat: Material, alto: float, abajo: Color, punta: Color) -> ArrayMesh:
	_azar.seed = int(alto * 1000.0)
	for k in 9:
		var ang := _azar.randf() * TAU
		var dir := Vector3(cos(ang), 0, sin(ang))
		var pie := dir * _azar.randf_range(0.0, 0.16)
		var h := alto * _azar.randf_range(0.6, 1.2)
		var cae := _azar.randf_range(0.15, 0.6) * h
		var ancho := dir.cross(Vector3.UP) * _azar.randf_range(0.012, 0.022)
		var base := _v.size()
		for s in 3:
			var t := s / 3.0
			var p := pie + Vector3(0, h * t, 0) + dir * cae * t * t
			var color := abajo.lerp(punta, t).srgb_to_linear()
			color.a = t * t
			_vertice(p - ancho * (1.0 - t), (Vector3.UP * 2.0 + dir).normalized(), Vector2(0, 1.0 - t), color)
			_vertice(p + ancho * (1.0 - t), (Vector3.UP * 2.0 + dir).normalized(), Vector2(1, 1.0 - t), color)
		var fin := Color(punta.srgb_to_linear(), 1.0)
		_vertice(pie + Vector3(0, h, 0) + dir * cae, Vector3.UP, Vector2(0.5, 0), fin)
		_i.append_array([base, base + 1, base + 3, base, base + 3, base + 2, base + 2, base + 3, base + 5, base + 2, base + 5, base + 4, base + 4, base + 5, base + 6])
	var malla := ArrayMesh.new()
	_superficie(malla, mat)
	return malla


func _helecho(mat: Material) -> ArrayMesh:
	_azar.seed = 31
	for f in 8:
		var ang := TAU * f / 8.0 + _azar.randf_range(-0.25, 0.25)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var lado := dir.cross(Vector3.UP)
		var largo := _azar.randf_range(0.7, 1.05)
		var antes := Vector3.ZERO
		for s in range(1, 10):
			var t := s / 9.0
			var p := dir * largo * t + Vector3(0, sin(t * 2.4) * 0.55 * largo, 0)
			var medio := antes.lerp(p, 0.5)
			var hoja := lado * 0.2 * sin(minf(t * 1.15, 1.0) * PI) + lado * 0.02
			for signo in [-1.0, 1.0]:
				var base := _v.size()
				var color := Color("35552a").lerp(Color("86a850"), t).srgb_to_linear()
				color.a = t * 0.5
				_vertice(antes, Vector3.UP, Vector2.ZERO, color)
				_vertice(medio + hoja * signo + dir * 0.09 - Vector3(0, 0.03, 0), Vector3.UP, Vector2.ZERO, color)
				_vertice(p, Vector3.UP, Vector2.ZERO, color)
				_i.append_array([base, base + 1, base + 2])
			antes = p
	var malla := ArrayMesh.new()
	_superficie(malla, mat)
	return malla


func _arbusto(hojas: Material) -> ArrayMesh:
	_azar.seed = 57
	var centro := Vector3(0, 0.35, 0)
	_ramillete(centro, 0.75, 0.7, 55, 0.5, Vector3(0, 0.0, 0))
	for k in _c.size():
		_c[k].a = clampf(_v[k].y * 0.45, 0.0, 0.6)
	var malla := ArrayMesh.new()
	_superficie(malla, hojas)
	return malla


# --- Dónde va cada cosa ---

# Reparte muchas copias en bloque, agrupadas por zonas para que las lejanas no cuesten.
func _sembrar(malla: Mesh, lista: Array, desde: float, hasta: float, sombra: bool, zona: float) -> void:
	var zonas := {}
	for t in lista:
		var k := Vector2i(floori(t.origin.x / zona), floori(t.origin.z / zona))
		if not zonas.has(k):
			zonas[k] = []
		zonas[k].append(t)
	for k in zonas:
		var medio := Vector3((k.x + 0.5) * zona, 0.0, (k.y + 0.5) * zona)
		medio.y = _terreno.altura(medio.x, medio.z)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malla
		mm.instance_count = zonas[k].size()
		for i in zonas[k].size():
			var t: Transform3D = zonas[k][i]
			t.origin -= medio
			mm.set_instance_transform(i, t)
		var nodo := MultiMeshInstance3D.new()
		nodo.multimesh = mm
		nodo.position = medio
		nodo.visibility_range_begin = desde
		nodo.visibility_range_end = hasta
		nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(nodo)


func _transformada(p: Vector3, giro: float, escala: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, giro).scaled(Vector3.ONE * escala), p)


# Árboles y rocas en los mismos sitios y con el mismo tamaño que en el juego.
func _poner_del_juego(torcidos: Array, pinos: Array, helecho: Mesh, arbusto: Mesh, roca_mallas: Array, roca_piel: Material) -> void:
	var arboles := []  # por tipo y forma
	for k in 8:
		arboles.append([])
	var helechos := []
	var arbustos := []
	_azar.seed = 4242
	for tz in 16:
		for tx in 16:
			var medio := Vector3(tx * 64 + 32, 0, tz * 64 + 32)
			if Vector2(medio.x - _centro.x, medio.z - _centro.z).length() > ALCANCE:
				continue
			var recs: PackedFloat32Array = Trozo.generar(_terreno, tx, tz)["rec"]
			for k in recs.size() / Trozo.PASO:
				var b := k * Trozo.PASO
				var tipo := int(recs[b])
				var p := Vector3(recs[b + 1], recs[b + 2], recs[b + 3])
				var s := recs[b + 4]
				if tipo == Trozo.T_ARBOL:
					var forma := int(recs[b + 8]) * 4 + absi(int(p.x * 7.0 + p.z * 13.0)) % 4
					# El torcido siempre se inclina tierra adentro; el pino puede girar entero.
					var giro := _azar.randf_range(-0.5, 0.5) if forma >= 4 else _azar.randf() * TAU
					arboles[forma].append(_transformada(p - Vector3(0, 0.1, 0), giro, s))
					if p.distance_to(_centro) < 150.0:
						for h in _azar.randi_range(0, 3):
							var q := p + Vector3(_azar.randf_range(-3, 3), 0, _azar.randf_range(-3, 3))
							q.y = _terreno.altura(q.x, q.z)
							if q.y > 1.8:
								(helechos if _azar.randf() < 0.6 else arbustos).append(_transformada(q, _azar.randf() * TAU, _azar.randf_range(0.6, 1.4)))
				elif tipo == Trozo.T_ROCA and p.distance_to(_centro) < 250.0:
					var roca := MeshInstance3D.new()
					var malla: Mesh = roca_mallas[absi(int(p.x + p.z)) % roca_mallas.size()]
					var caja := malla.get_aabb()
					var escala := 1.9 * s / maxf(caja.size.x, caja.size.z)
					roca.mesh = malla
					roca.material_override = roca_piel
					roca.lod_bias = 0.5
					roca.basis = Basis(Vector3.UP, _azar.randf() * TAU).scaled(Vector3.ONE * escala)
					roca.position = p + Vector3.UP * (-caja.position.y - caja.size.y * 0.25) * escala
					add_child(roca)
	# Matas sueltas donde la playa se vuelve pradera.
	for k in 500:
		var q := _centro + Vector3(_azar.randf_range(-120, 120), 0, _azar.randf_range(-130, 20))
		q.y = _terreno.altura(q.x, q.z)
		if q.y > 1.7 and q.distance_to(_centro) > 6.0:
			arbustos.append(_transformada(q, _azar.randf() * TAU, _azar.randf_range(0.4, 1.0)))

	for forma in 8:
		var par: Array = pinos[forma] if forma < 4 else torcidos[forma - 4]  # tipo 0 del juego: cono
		_sembrar(par[0], arboles[forma], 0.0, CERCA_ARBOL, true, 32.0)
		_sembrar(par[1], arboles[forma], CERCA_ARBOL, 700.0, false, 32.0)
	_sembrar(helecho, helechos, 0.0, 75.0, false, 32.0)
	_sembrar(arbusto, arbustos, 0.0, 130.0, true, 32.0)


func _poner_hierba(matas: Array) -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = 9
	ruido.frequency = 0.06
	var listas := [[], [], []]
	_azar.seed = 777
	var z := _centro.z - 150.0
	while z < _centro.z + 40.0:
		var x := _centro.x - 120.0
		while x < _centro.x + 120.0:
			var p := Vector3(x + _azar.randf_range(-0.4, 0.4), 0, z + _azar.randf_range(-0.4, 0.4))
			x += 0.75
			p.y = _terreno.altura(p.x, p.z)
			var n := ruido.get_noise_2d(p.x, p.z)
			var clase := -1
			if p.y > 1.75 + n * 0.6:
				if _azar.randf() < 0.85 + n:
					clase = 0 if n > 0.0 else 1
			elif p.y > 0.95 and n > 0.28 and _azar.randf() < 0.45:
				clase = 2  # hierba de duna, a manchones sobre la arena
			if clase >= 0:
				listas[clase].append(_transformada(p, _azar.randf() * TAU, _azar.randf_range(0.7, 1.35)))
		z += 0.75
	for k in 3:
		_sembrar(matas[k], listas[k], 0.0, 85.0, false, 16.0)


# Algas que brillan de noche, pegadas a las piedras de la orilla (no flotando sobre la arena).
func _poner_algas() -> void:
	algas = StandardMaterial3D.new()
	algas.albedo_color = Color("26463f")
	algas.emission_enabled = true
	algas.emission = Color("7d7bf0")
	algas.emission_energy_multiplier = 0.0
	var turquesa: StandardMaterial3D = algas.duplicate()
	turquesa.emission = Color("4fe3c8")
	_azar.seed = 88
	var piedras := get_parent().get_children().filter(func(n): return n is MeshInstance3D and n.is_in_group("roca_costa"))
	var listas := [[], []]
	for roca in piedras:
		if roca.position.y > 0.9 or _azar.randf() > 0.55:
			continue
		var radio: float = roca.mesh.get_aabb().size.x * roca.basis.get_scale().x * 0.45
		for k in _azar.randi_range(4, 14):
			var ang := _azar.randf() * TAU
			var p: Vector3 = roca.position + Vector3(cos(ang), 0, sin(ang)) * radio * _azar.randf_range(0.75, 1.1)
			p.y = _terreno.altura(p.x, p.z) + 0.02
			var t := Transform3D(Basis(Vector3.UP, _azar.randf() * TAU).scaled(Vector3(1, 0.35, 1) * _azar.randf_range(0.4, 1.4)), p)
			listas[_azar.randi() % 2].append(t)
	var bulto := SphereMesh.new()
	bulto.radius = 0.045
	bulto.height = 0.09
	bulto.radial_segments = 6
	bulto.rings = 3
	for k in 2:
		var malla := bulto.duplicate() as SphereMesh
		malla.material = algas if k == 0 else turquesa
		_sembrar(malla, listas[k], 0.0, 90.0, false, 32.0)
	_algas_b = turquesa


var _algas_b: StandardMaterial3D


# 0 de día, 1 de noche.
func encender(cuanto: float) -> void:
	algas.emission_energy_multiplier = 2.6 * cuanto
	_algas_b.emission_energy_multiplier = 2.6 * cuanto


# --- El Pantano del Velo ---

# Árboles retorcidos (la mitad secos, la mitad con barbas de musgo), juncos y nenúfares.
func crear_pantano(shader: Shader) -> Dictionary:
	var corteza := _corteza("jolcham_oak_bark_01", Color(1.5, 1.45, 1.35))
	var musgo := _material(shader, null, 0.5, 0.02)
	var arboles := []
	for k in 4:
		arboles.append([_retorcido(k, true, corteza, musgo), _retorcido(k, false, corteza, musgo)])
	var verde := _material(shader, null, 0.4, 0.015)
	return {"arboles": arboles, "junco": _junco(verde), "nenufar": _nenufar(verde, false), "nenufar_flor": _nenufar(verde, true)}


# Mide unos 5 m con escala 1. Las formas 2 y 3 llevan musgo colgando.
func _retorcido(forma: int, detalle: bool, corteza: Material, musgo: Material) -> ArrayMesh:
	_azar.seed = 300 + forma
	var con_musgo := forma >= 2
	var lados := 7 if detalle else 4
	var tronco := [Vector3(0, -0.3, 0)]
	for k in range(1, 6):
		tronco.append(Vector3(_azar.randf_range(-0.45, 0.45), k * 0.85, _azar.randf_range(-0.45, 0.45)))
	_tubo(tronco, [0.34, 0.26, 0.21, 0.16, 0.11, 0.03], lados)
	for k in 5:  # raíces que se hunden en el barro
		var ang := TAU * k / 5.0 + _azar.randf_range(-0.4, 0.4)
		var d := Vector3(cos(ang), 0, sin(ang))
		if detalle:
			_tubo([Vector3(0, 0.75, 0), d * 0.42 + Vector3(0, 0.22, 0), d * _azar.randf_range(0.8, 1.2) + Vector3(0, -0.15, 0)], [0.17, 0.1, 0.02], 4)
	var puntas := []
	for k in 6:
		var sale: Vector3 = tronco[2 + k % 4]
		var ang := TAU * k / 6.0 + _azar.randf_range(-0.5, 0.5)
		var d := Vector3(cos(ang), 0, sin(ang))
		var codo := sale + d * _azar.randf_range(0.6, 1.1) + Vector3(0, _azar.randf_range(0.0, 0.7), 0)
		var fin := codo + d.rotated(Vector3.UP, _azar.randf_range(-0.9, 0.9)) * _azar.randf_range(0.5, 1.0) + Vector3(0, _azar.randf_range(-0.3, 0.8), 0)
		_tubo([sale, codo, fin], [0.1, 0.06, 0.012], 4)
		puntas.append_array([codo, codo.lerp(fin, 0.6), fin])
		if detalle and not con_musgo:
			_tubo([codo, codo + Vector3(_azar.randf_range(-0.4, 0.4), _azar.randf_range(0.3, 0.8), _azar.randf_range(-0.4, 0.4))], [0.035, 0.008], 4)
	var malla := ArrayMesh.new()
	_superficie(malla, corteza)
	if con_musgo:
		for p in puntas:
			for j in (7 if detalle else 2):
				var q: Vector3 = p + Vector3(_azar.randf_range(-0.22, 0.22), 0.03, _azar.randf_range(-0.22, 0.22))
				var lado := Vector3(_azar.randfn(), 0, _azar.randfn()).normalized() * (0.05 if detalle else 0.14)
				var largo := _azar.randf_range(0.45, 1.3)
				var arriba := Color("435640").srgb_to_linear()
				arriba.a = 0.05
				var abajo := Color("6f8466").srgb_to_linear()
				abajo.a = 0.55
				var base := _v.size()
				_vertice(q - lado, Vector3.UP, Vector2.ZERO, arriba)
				_vertice(q + lado, Vector3.UP, Vector2.ZERO, arriba)
				_vertice(q - Vector3(0, largo, 0), Vector3.UP, Vector2.ZERO, abajo)
				_i.append_array([base, base + 1, base + 2])
		_superficie(malla, musgo)
	return malla


# Un puñado de hojas largas y dos espadañas con su cabeza marrón. Pocos triángulos: hay cientos.
func _junco(mat: Material) -> ArrayMesh:
	_azar.seed = 411
	for k in 9:
		var ang := _azar.randf() * TAU
		var dir := Vector3(cos(ang), 0, sin(ang))
		var pie := dir * _azar.randf_range(0.0, 0.2)
		var con_cabeza := k < 2
		var alto := _azar.randf_range(1.1, 1.5) if con_cabeza else _azar.randf_range(0.6, 1.2)
		var cima := pie + Vector3(0, alto, 0) + dir * alto * _azar.randf_range(0.05, 0.3)
		var lado := dir.cross(Vector3.UP) * (0.009 if con_cabeza else 0.026)
		var abajo := Color("2f3d1c").srgb_to_linear()
		abajo.a = 0.0
		var arriba := Color("8f9a52").srgb_to_linear()
		arriba.a = 0.6
		var base := _v.size()
		_vertice(pie - lado, Vector3.UP, Vector2.ZERO, abajo)
		_vertice(pie + lado, Vector3.UP, Vector2.ZERO, abajo)
		_vertice(cima, Vector3.UP, Vector2.ZERO, arriba)
		_i.append_array([base, base + 1, base + 2])
		if con_cabeza:
			var marron := Color("3a2415").srgb_to_linear()
			marron.a = 0.6
			for giro in 2:
				var ancho := Vector3(0.022, 0, 0) if giro == 0 else Vector3(0, 0, 0.022)
				base = _v.size()
				_vertice(cima - ancho - Vector3(0, 0.22, 0), Vector3.UP, Vector2.ZERO, marron)
				_vertice(cima + ancho - Vector3(0, 0.22, 0), Vector3.UP, Vector2.ZERO, marron)
				_vertice(cima + ancho, Vector3.UP, Vector2.ZERO, marron)
				_vertice(cima - ancho, Vector3.UP, Vector2.ZERO, marron)
				_cuadro(base)
	var malla := ArrayMesh.new()
	_superficie(malla, mat)
	return malla


# Tres hojas redondas con su muesca, flotando; algunas con una flor pálida.
func _nenufar(mat: Material, con_flor: bool) -> ArrayMesh:
	_azar.seed = 512
	for hoja in [[Vector3(0, 0, 0), 0.38], [Vector3(0.55, -0.004, 0.2), 0.27], [Vector3(-0.2, -0.008, 0.5), 0.22]]:
		var c: Vector3 = hoja[0]
		var r: float = hoja[1]
		var giro := _azar.randf() * TAU
		var centro := Color("4f7a3a").srgb_to_linear()
		centro.a = 0.0
		var borde := Color("2c4f2c").srgb_to_linear()
		borde.a = 0.0
		for k in 10:
			var a := giro + 0.5 + (TAU - 0.5) * k / 10.0
			var b := giro + 0.5 + (TAU - 0.5) * (k + 1) / 10.0
			var base := _v.size()
			_vertice(c, Vector3.UP, Vector2.ZERO, centro)
			_vertice(c + Vector3(cos(a), 0, sin(a)) * r, Vector3.UP, Vector2.ZERO, borde)
			_vertice(c + Vector3(cos(b), 0, sin(b)) * r, Vector3.UP, Vector2.ZERO, borde)
			_i.append_array([base, base + 1, base + 2])
	if con_flor:
		var claro := Color("e9d6ff").srgb_to_linear()
		claro.a = 0.0
		for k in 8:
			var a := TAU * k / 8.0
			var d := Vector3(cos(a), 0, sin(a))
			var lado := d.cross(Vector3.UP) * 0.04
			var base := _v.size()
			_vertice(Vector3(0, 0.02, 0), Vector3.UP, Vector2.ZERO, claro)
			_vertice(d * 0.08 + lado + Vector3(0, 0.07, 0), Vector3.UP, Vector2.ZERO, claro)
			_vertice(d * 0.15 + Vector3(0, 0.13, 0), Vector3.UP, Vector2.ZERO, claro)
			_vertice(d * 0.08 - lado + Vector3(0, 0.07, 0), Vector3.UP, Vector2.ZERO, claro)
			_cuadro(base)
	var malla := ArrayMesh.new()
	_superficie(malla, mat)
	return malla
