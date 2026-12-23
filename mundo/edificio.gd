extends Node3D
# Las construcciones en el mundo: las formas y los choques de cada pieza, más el fantasma que enseña dónde irá la siguiente.
# Las reglas (qué encaja, qué se cae) están en sistemas/construccion.gd.

const Construccion := preload("res://sistemas/construccion.gd")
const Aspecto := preload("res://arte/aspecto.gd")
const Derrumbe := preload("res://mundo/derrumbe.gd")
const Puerta := preload("res://entidades/puerta.gd")
const Cofre := preload("res://entidades/cofre.gd")
const Cama := preload("res://entidades/cama.gd")
const Estacion := preload("res://entidades/estacion.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const S := Construccion.S
const H := Construccion.H
const ALTO_PARED := Construccion.H - Construccion.ESPESOR
const ALTO_VALLA := 1.1
const MAX_PUNTOS := 24
const FLOJA := 0.7        # por debajo de esto se avisa en amarillo; cerca de caerse, en rojo
const MUY_FLOJA := 0.45

var logica := Construccion.new()
signal hundido(casillas: Dictionary)  # los suelos que ya no están: Vector2i -> true

var terreno
var nodos := {}         # Vector4i -> Node3D
var _fantasma: Node3D       # la pieza que se va a poner, transparente
var _forma_fantasma := []  # de qué es el fantasma ahora, para no rehacerlo en cada imagen
var _puntos: MultiMeshInstance3D  # los otros sitios donde encaja
var _mat_fantasma: StandardMaterial3D
var derrumbe := Derrumbe.new()
var _avisos := {}         # color -> el velo que se pone encima de las piezas al construir
var _aviso_de := []       # para qué pieza y qué estado de la obra son los velos de ahora
var _con_velo := {}      # malla -> true
var _flojas := {}         # pieza -> el color de su velo por floja, sin contar lo que miras
var _miradas := []        # las que llevan velo por la pieza que miras
var _pintadas := {}       # pieza -> la vida con la que se pintó
# Formas y materiales, uno solo para todas las piezas iguales: así la tarjeta gráfica las dibuja juntas, de una vez.
# No se cambian nunca: una pieza estropeada pasa a usar otro material más oscuro.
static var _mallas_de := {}
static var _materiales := {}
var _reloj := 0.0
var _aspecto := 0.0


func iniciar(t) -> void:
	terreno = t
	_mat_fantasma = StandardMaterial3D.new()
	_mat_fantasma.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_fantasma.disable_fog = true
	_mat_fantasma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bola := SphereMesh.new()
	bola.radius = 0.12
	bola.height = 0.24
	bola.radial_segments = 8
	bola.rings = 4
	var brillo := StandardMaterial3D.new()
	brillo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brillo.albedo_color = Color("00a5ff")
	brillo.disable_fog = true
	bola.material = brillo
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bola
	mm.instance_count = MAX_PUNTOS
	mm.visible_instance_count = 0
	_puntos = MultiMeshInstance3D.new()
	_puntos.multimesh = mm
	_puntos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_puntos)
	add_child(derrumbe)


# Vuelve a levantar lo que había en una partida guardada.
func restaurar(piezas: Dictionary, puertas_abiertas: Array) -> void:
	logica.piezas = piezas
	logica.relajar()
	for k in piezas:
		_crear(k)
	for k in puertas_abiertas:
		for p in nodos[k].get_children():
			if p is Puerta:
				p.usar()


# --- Acciones sobre el mundo ---

func poner(c: Dictionary, mat: String, giro := 0) -> bool:
	if not logica.colocar(c, mat, giro):
		return false
	_crear(c["key"])
	return true


func quitar(k: Vector4i) -> Array:
	var caidas := logica.quitar(k)
	_sincronizar(caidas)
	return caidas


func mejorar(k: Vector4i, mat: String) -> bool:
	if not logica.mejorar(k, mat):
		return false
	_crear(k)
	return true


# Le pone otro tipo (pared por ventana, suelo por techo...) o, si ya es de ese, la gira.
func cambiar(k: Vector4i, tipo: String) -> void:
	if logica.piezas[k]["tipo"] == tipo:
		logica.girar(k)
	else:
		logica.cambiar(k, tipo)
	_crear(k)


func reparar(k: Vector4i) -> void:
	logica.reparar(k)
	_pintar(k)


func _sincronizar(caidas: Array) -> void:
	derrumbar(caidas)
	for k in nodos.keys():
		if not logica.piezas.has(k):
			nodos[k].queue_free()
			nodos.erase(k)


# Quita las formas de esas piezas ({"key", "material"...}) dejándolas caer, desde la primera hacia fuera.
func derrumbar(caidas: Array) -> void:
	var suelos := {}
	for p in caidas:
		if p["key"].w == 0:
			suelos[Vector2i(p["key"].x, p["key"].z)] = true
	if not suelos.is_empty():
		hundido.emit(suelos)
	var origen := Vector3.INF
	for p in caidas:
		var k: Vector4i = p["key"]
		var n: Node3D = nodos.get(k)
		if n == null:
			continue
		nodos.erase(k)
		if origen == Vector3.INF:
			origen = n.position
			if caidas.size() == 1:  # derribada a mano y sin nada encima: no hace falta más que el polvo
				derrumbe.polvo(n.position)
				n.queue_free()
				return
		derrumbe.soltar(n, k, p["material"], altura_apoyo(n.position), minf(0.7, n.position.distance_to(origen) * 0.07))


# --- Avisos al construir ---

# Tiñe lo que está flojo y, en rojo, lo que se caería al quitar la pieza "k" que miras. Vector4i.MAX: ninguna.
# Solo trabaja cuando cambias de pieza o cambia la obra. Devuelve cuántas caerían.
func avisar(k: Vector4i) -> int:
	if _aviso_de.size() == 3 and _aviso_de[0] == k and _aviso_de[1] == logica.version:
		return _aviso_de[2]
	if _aviso_de.size() == 3 and _aviso_de[1] == logica.version:  # la obra es la misma: solo cambia lo que miras
		for otra in _miradas:
			_velo(otra, _flojas.get(otra, ""))
	else:
		quitar_avisos()
		for otra in nodos:
			var est: float = logica.piezas[otra]["est"]
			if est < FLOJA:
				_flojas[otra] = "rojo" if est < MUY_FLOJA else "amarillo"
				_velo(otra, _flojas[otra])
	_miradas = []
	var caen := []
	if logica.piezas.has(k):
		caen = logica.caerian(k)
		for otra in caen:
			_velo(otra, "rojo")
		_velo(k, "claro")
		_miradas = caen + [k]
	_aviso_de = [k, logica.version, caen.size()]
	return caen.size()


func quitar_avisos() -> void:
	for n in _con_velo:
		if is_instance_valid(n):
			n.material_overlay = null
	_con_velo.clear()
	_flojas.clear()
	_miradas = []
	_aviso_de = []


func _velo(k: Vector4i, nombre: String) -> void:
	if nombre != "" and not _avisos.has(nombre):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = {"rojo": Color(0.95, 0.2, 0.15, 0.45), "amarillo": Color(1.0, 0.8, 0.15, 0.4), "claro": Color(0.6, 0.95, 1.0, 0.22)}[nombre]
		_avisos[nombre] = mat
	for m in nodos[k].find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = _avisos.get(nombre)
		_con_velo[m] = true


# El clima gasta la madera al aire libre. Se llama cada imagen con la intensidad de lluvia.
func avanzar(delta: float, lluvia: float) -> Array:
	_reloj += delta
	_aspecto += delta
	var caidas := []
	if _reloj >= 1.0:
		caidas = logica.desgastar(_reloj, lluvia)
		_reloj = 0.0
		_sincronizar(caidas)
	if _aspecto >= 3.0:
		_aspecto = 0.0
		for k in nodos:
			if logica.piezas.has(k) and logica.piezas[k]["hp"] != _pintadas.get(k):
				_pintar(k)
	return caidas


# La pieza (su clave) más cercana a un punto, a menos de "radio". Vector4i.MAX si no hay ninguna.
func pieza_cerca(punto: Vector3, radio: float) -> Vector4i:
	var mejor := Vector4i.MAX
	var mejor_d := radio
	for k in logica.en_torno(punto, radio):
		var p: Dictionary = logica.piezas[k]
		var c := Construccion.posicion(k, p["y"])
		c.y += _medio(k, p["tipo"])
		var d := c.distance_to(punto)
		if d < mejor_d:
			mejor_d = d
			mejor = k
	return mejor


# A qué altura sobre su base queda el centro de una pieza.
func _medio(k: Vector4i, tipo: String) -> float:
	match k.w:
		0:
			return 0.0
		4:
			return Construccion.H / 2.0 if tipo == "escalera" else 0.6
		5, 6:
			return ALTO_PARED - 0.15
	return 0.4 if k.w >= 10 else ALTO_PARED / 2.0


# Altura sobre la que se apoya algo que se deja en ese punto: el cimiento o suelo que haya, o el terreno.
func altura_apoyo(p: Vector3) -> float:
	var h: float = terreno.altura(p.x, p.z)
	for k in logica.piezas:
		if k.w == 0 and k.x == floori(p.x / S) and k.z == floori(p.z / S):
			var y: float = logica.piezas[k]["y"]
			if y <= p.y + 1.0:
				h = maxf(h, y)
	return h


# Si hay un suelo o un techo encima de ese punto (entre 1,5 y 8 m más arriba).
func hay_techo(p: Vector3) -> bool:
	for k in logica.piezas:
		if (k.w == 0 or logica.es_tejado(k)) and k.x == floori(p.x / S) and k.z == floori(p.z / S):
			var alto: float = logica.piezas[k]["y"] - p.y
			if logica.piezas[k]["tipo"] != "cimiento" and alto > 1.5 and alto < 8.0:
				return true
	return false


# --- Fantasma ---

# Con la forma de verdad (se ve la puerta, la ventana...). "sitios" son los demás sitios donde encaja.
func mostrar_fantasma(c: Dictionary, color: Color, giro := 0, sitios: Array = [], material_de := "") -> void:
	if c.is_empty():
		ocultar_fantasma()
		return
	var forma := [c["tipo"], material_de, _fondo(c["key"], c["y"]) - c["y"] if c["tipo"] == "cimiento" else 0.0]
	if _fantasma == null or forma != _forma_fantasma:
		if _fantasma:
			_fantasma.free()
		_forma_fantasma = forma
		var objeto := Construccion.clase_de(c["tipo"]) == "objeto"
		_fantasma = _formar_objeto(c["tipo"]) if objeto else _formar(c["key"], c["tipo"], c["y"], giro, _mat_fantasma, material_de)
		add_child(_fantasma)  # los objetos se montan al entrar
		_fantasma.set_process(false)
		for grupo in _fantasma.get_groups():
			_fantasma.remove_from_group(grupo)
		for n in _fantasma.find_children("*", "", true, false):
			if n is CollisionObject3D:
				n.collision_layer = 0  # ni choca ni para la mirada
			elif n is GeometryInstance3D:
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.material_override = _mat_fantasma
			elif n is Light3D:
				n.visible = false
			elif n is Puerta or n is Cama:
				n.remove_from_group("interactuables")
	_fantasma.position = c["centro"]
	_fantasma.rotation.y = _angulo(c["key"], giro)
	_mat_fantasma.albedo_color = Color(color, 0.55)
	_fantasma.visible = true
	var n := 0
	for s in sitios:
		if n < MAX_PUNTOS and s["key"] != c["key"] and s["motivo"] == "":
			var alto := ALTO_VALLA / 2.0 if Construccion.es_valla(s["tipo"]) else maxf(0.12, _medio(s["key"], s["tipo"]))
			_puntos.multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY, s["centro"] + Vector3.UP * alto))
			n += 1
	_puntos.multimesh.visible_instance_count = n


func ocultar_fantasma() -> void:
	if _fantasma:
		_fantasma.visible = false
	_puntos.multimesh.visible_instance_count = 0


func _angulo(k: Vector4i, giro: int) -> float:
	if not k.w in [1, 2, 5, 6]:
		return giro * PI / 2.0
	return (PI / 2.0 if k.w % 4 == 2 else 0.0) + (PI if giro >= 2 else 0.0)


func _fondo(k: Vector4i, y: float) -> float:
	var minc := y - 0.5
	for dx in 2:
		for dz in 2:
			minc = minf(minc, terreno.altura((k.x + dx) * S, (k.z + dz) * S))
	return minc - 0.3


# --- Formas ---

func _color(k: Vector4i) -> Color:
	var p: Dictionary = logica.piezas[k]
	var c := Color(Construccion.material(p["material"])["color"])
	if Aspecto.tiene_textura(p["tipo"], p["material"]) or Aspecto.tiene_modelo(p["tipo"], p["material"]):
		c = Color.WHITE  # el color lo pone la textura
	elif p["tipo"] in ["techo", "tejado", "hastial"]:
		c = c.darkened(0.25)
	var vida: float = snappedf(p["hp"] / Construccion.hp_max(p["material"]), 0.05)  # a saltos pequeños: pocos tonos y muchas piezas iguales
	return c.lerp(Color("2a2118"), (1.0 - vida) * 0.6)


func _pintar(k: Vector4i) -> void:
	var n: Node3D = nodos.get(k)
	if n == null or not logica.piezas.has(k):
		return
	_pintadas[k] = logica.piezas[k]["hp"]
	var color := _color(k)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if m.has_meta("fijo"):
			continue
		if m.material_override:
			m.material_override = _en_color(m.material_override, color)
		elif m.has_meta("modelo"):
			for i in m.mesh.get_surface_count():
				var suyo := m.mesh.surface_get_material(i) as StandardMaterial3D
				if suyo.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:  # el cristal se queda como es
					m.set_surface_override_material(i, _en_color(suyo, color))


# El mismo material en ese color.
static func _en_color(mat: StandardMaterial3D, color: Color) -> StandardMaterial3D:
	var de: StandardMaterial3D = mat.get_meta("original", mat)
	return _uno(_materiales, [de, color], func():
		var otro: StandardMaterial3D = de.duplicate()
		otro.albedo_color = color
		otro.set_meta("original", de)
		return otro)


# Lo que haya guardado con esa clave; si no hay nada, lo hace.
static func _uno(donde: Dictionary, clave: Array, hacer: Callable) -> Resource:
	if not donde.has(clave):
		donde[clave] = hacer.call()
	return donde[clave]


func _crear(k: Vector4i) -> void:
	_aviso_de = []  # la forma nueva viene sin velo
	if nodos.has(k):
		nodos[k].queue_free()
	var p: Dictionary = logica.piezas[k]
	var mat: StandardMaterial3D = _uno(_materiales, [p["material"], p["tipo"]], acabado.bind(p["material"], p["tipo"]))
	nodos[k] = _formar(k, p["tipo"], p["y"], p.get("giro", 0), mat, p["material"])
	_pintar(k)
	_tapar(k)
	add_child(nodos[k])


# Lo que es macizo tapa lo que tiene detrás: así no se dibujan los muebles de las habitaciones que no se ven.
# Algo más pequeño que la pieza, para no esconder nada que asome por el borde.
func _tapar(k: Vector4i) -> void:
	var p: Dictionary = logica.piezas[k]
	var tam := Vector3(S - 0.04, 0.1, S - 0.04)
	var y := -Construccion.ESPESOR / 2.0
	if p["tipo"] in ["pared", "pared_lisa"]:
		tam = Vector3(S - 0.04, ALTO_PARED - 0.04, 0.05)
		y = ALTO_PARED / 2.0
	elif k.w != 0:
		return
	var tapa := OccluderInstance3D.new()
	tapa.occluder = _uno(_mallas_de, ["tapa", tam], func():
		var caja := BoxOccluder3D.new()
		caja.size = tam
		return caja)
	tapa.position.y = y
	nodos[k].add_child(tapa)


# El aspecto de un material: mate la madera y la piedra, con reflejos los metales.
static func acabado(m: String, tipo := "") -> StandardMaterial3D:
	var d: Dictionary = Construccion.material(m)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(d["color"])
	mat.metallic = d.get("metal", 0.0)
	mat.roughness = 0.5 if d.has("metal") else 0.95
	if d.has("brillo"):
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = d["brillo"]
	Aspecto.vestir(mat, tipo, m)
	return mat


# La pieza, en su sitio y con sus choques, sin añadirla todavía al mundo.
func _formar(k: Vector4i, tipo: String, y: float, giro: int, mat: Material, material_de := "") -> Node3D:
	var raiz := Node3D.new()
	var base := Construccion.posicion(k, y)
	raiz.position = base
	raiz.rotation.y = _angulo(k, giro)
	match k.w:
		0:
			var grueso := y - _fondo(k, y) if tipo == "cimiento" else Construccion.ESPESOR
			_cuerpo(raiz, Vector3(S, grueso, S), Vector3(0, -grueso / 2.0, 0), mat)
		1, 2:
			_pared(raiz, tipo, mat, material_de)
		3:
			_cuerpo(raiz, Vector3(0.25, ALTO_PARED, 0.25), Vector3(0, ALTO_PARED / 2.0, 0), mat)
		4:
			if tipo == "escalera":
				_escalera(raiz, mat)
			else:
				_prisma(raiz, [Vector2(1.52, -0.33), Vector2(1.52, -0.09), Vector2(-1.5, 1.42), Vector2(-1.5, 1.18)], S, mat)
		5, 6:
			_cuerpo(raiz, Vector3(S, 0.3, 0.25), Vector3(0, ALTO_PARED - 0.15, 0), mat)
		_:
			if Aspecto.tiene_modelo(tipo, material_de):
				_mueble_con_modelo(raiz, tipo, mat, material_de)
			else:
				_mueble(raiz, tipo, mat)
	return raiz


# Un cofre, una cama... tal como quedará; el mundo pondrá otro de verdad.
func _formar_objeto(tipo: String) -> Node3D:
	match tipo:
		"cofre":
			return Cofre.new()
		"cama":
			return Cama.new()
	var n := Estacion.new()
	n.iniciar(Objetos.colocable(tipo))
	return n


# Peldaños a la vista; se pisa una rampa lisa, que empieza un poco antes para no pasar de la cuesta que se puede andar.
func _escalera(raiz: Node3D, mat: Material) -> void:
	const N := 10
	for i in N:
		_malla(raiz, Vector3(2.0, 0.1, 0.36), Vector3(0, (i + 1) * H / N - 0.05, 1.5 - (i + 0.5) * S / N), mat)
	for x in [-1.05, 1.05]:
		_prisma(raiz, [Vector2(1.5, 0), Vector2(1.5, 0.35), Vector2(-1.5, 3.0), Vector2(-1.5, 2.6), Vector2(1.1, 0)], 0.1, mat, x)
	_prisma(raiz, [Vector2(1.9, 0), Vector2(-1.5, 3.0), Vector2(-1.5, 2.65), Vector2(1.5, 0)], 2.0, null)


# Una forma alargada a lo ancho (X), con ese perfil visto de lado: (z, y). Sin material, solo choca.
func _prisma(raiz: Node3D, perfil: Array, ancho: float, mat: Material, x := 0.0) -> StaticBody3D:
	var clave := [perfil, ancho]
	var puntos := PackedVector3Array()
	for lado in [-ancho / 2.0, ancho / 2.0]:
		for p in perfil:
			puntos.append(Vector3(lado, p.y, p.x))
	var cuerpo := StaticBody3D.new()
	cuerpo.position.x = x
	var choque := CollisionShape3D.new()
	var forma := ConvexPolygonShape3D.new()
	forma.points = puntos
	choque.shape = forma
	cuerpo.add_child(choque)
	raiz.add_child(cuerpo)
	if mat == null:
		return cuerpo
	var malla := MeshInstance3D.new()
	malla.mesh = _uno(_mallas_de, clave, _malla_prisma.bind(puntos))
	malla.material_override = mat
	cuerpo.add_child(malla)
	return cuerpo


static func _malla_prisma(puntos: PackedVector3Array) -> ArrayMesh:
	var n := puntos.size() / 2
	var centro := Vector3.ZERO
	for p in puntos:
		centro += p / puntos.size()
	var caras := []
	for i in range(1, n - 1):
		caras.append([puntos[0], puntos[i], puntos[i + 1]])
		caras.append([puntos[n], puntos[n + i], puntos[n + i + 1]])
	for i in n:
		var s := (i + 1) % n
		caras.append([puntos[i], puntos[s], puntos[n + s]])
		caras.append([puntos[i], puntos[n + s], puntos[n + i]])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in caras:
		var normal: Vector3 = (c[2] - c[0]).cross(c[1] - c[0]).normalized()  # Godot dibuja las caras en el sentido del reloj
		if normal.dot(c[0] - centro) < 0.0:
			c.reverse()
			normal = -normal
		for p in c:
			st.set_normal(normal)
			st.add_vertex(p)
	return st.commit()


func _malla(padre: Node3D, tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var malla := MeshInstance3D.new()
	malla.mesh = _uno(_mallas_de, [tam], func():
		var caja := BoxMesh.new()
		caja.size = tam
		return caja)
	malla.material_override = mat
	malla.position = pos
	padre.add_child(malla)
	return malla


# Algo con su propio color, que no cambia con el desgaste.
func _detalle(padre: Node3D, tam: Vector3, pos: Vector3, color: Color, brilla := false) -> void:
	var mat: StandardMaterial3D = _uno(_materiales, [color, brilla], func():
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.1
		if brilla:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = 2.0
		return m)
	_malla(padre, tam, pos, mat).set_meta("fijo", true)


func _choque(padre: Node3D, tam: Vector3, pos: Vector3) -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.position = pos
	var choque := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	choque.shape = forma
	cuerpo.add_child(choque)
	padre.add_child(cuerpo)


# Un segundo material para las piezas que llevan más de uno.
static func _de(textura: String, metros := 1.5) -> StandardMaterial3D:
	return _uno(_materiales, [textura, metros], func():
		var mat := StandardMaterial3D.new()
		Aspecto.poner_textura(mat, textura, metros)
		return mat)


func _grifo(raiz: Node3D, y: float, z: float) -> void:
	var cromo := Color("c9ced4")
	_detalle(raiz, Vector3(0.035, 0.24, 0.035), Vector3(0, y + 0.12, z), cromo)
	_detalle(raiz, Vector3(0.03, 0.03, 0.17), Vector3(0, y + 0.24, z + 0.07), cromo)


func _mueble(raiz: Node3D, tipo: String, mat: Material) -> void:
	match tipo:
		"alfombra":  # sin choque: se pisa y se le ponen muebles encima
			_malla(raiz, Vector3(2.7, 0.025, 1.9), Vector3(0, 0.0125, 0), mat)
			for x in [-1.38, 1.38]:
				_detalle(raiz, Vector3(0.06, 0.015, 1.9), Vector3(x, 0.0075, 0), Color("cfc4ae"))
		"inodoro":
			var loza := Color("eef0ee")
			_detalle(raiz, Vector3(0.4, 0.4, 0.17), Vector3(0, 0.6, -0.3), loza)
			_detalle(raiz, Vector3(0.42, 0.03, 0.19), Vector3(0, 0.815, -0.3), loza)
			_detalle(raiz, Vector3(0.09, 0.012, 0.05), Vector3(0, 0.836, -0.3), Color("c9ced4"))
			_detalle(raiz, Vector3(0.24, 0.42, 0.5), Vector3(0, 0.21, -0.13), loza)
			for t in [[0.13, 0.19, 0.2, 0.3], [0.205, 0.205, 0.04, 0.42], [0.2, 0.2, 0.025, 0.455]]:  # taza, aro y tapa
				var pieza := MeshInstance3D.new()
				pieza.mesh = _uno(_mallas_de, t, func():
					var redondo := CylinderMesh.new()
					redondo.bottom_radius = t[0]
					redondo.top_radius = t[1]
					redondo.height = t[2]
					redondo.radial_segments = 24
					return redondo)
				pieza.material_override = _uno(_materiales, ["loza"], func():
					var m := StandardMaterial3D.new()
					m.albedo_color = loza
					m.roughness = 0.25
					return m)
				pieza.scale.z = 1.25
				pieza.position = Vector3(0, t[3], 0.03)
				pieza.set_meta("fijo", true)
				raiz.add_child(pieza)
			_choque(raiz, Vector3(0.42, 0.83, 0.66), Vector3(0, 0.415, -0.06))
		"nevera":
			_malla(raiz, Vector3(0.74, 1.86, 0.6), Vector3(0, 0.95, -0.1), mat)
			for p in [[0.62, 1.16], [1.56, 0.64]]:
				_detalle(raiz, Vector3(0.72, p[1], 0.05), Vector3(0, p[0], 0.225), Color("b9bec2"))
			for p in [[0.85, 0.5], [1.5, 0.36]]:
				_detalle(raiz, Vector3(0.03, p[1], 0.03), Vector3(-0.29, p[0], 0.275), Color("24282c"))
			_choque(raiz, Vector3(0.74, 1.88, 0.68), Vector3(0, 0.94, -0.06))
		"cama_grande":
			var lino := _de("rough_linen", 0.5)
			var manta := _en_color(_de("wool_boucle", 0.5), Color("5f7480"))
			_malla(raiz, Vector3(1.6, 0.16, 2.0), Vector3(0, 0.2, 0.02), mat)
			_detalle(raiz, Vector3(1.4, 0.12, 1.8), Vector3(0, 0.06, 0.02), Color("1c1f22"))
			_malla(raiz, Vector3(1.7, 0.95, 0.09), Vector3(0, 0.475, -1.0), mat)
			for x in [-0.4, 0.4]:
				_malla(raiz, Vector3(0.76, 0.42, 0.07), Vector3(x, 0.68, -0.93), manta).set_meta("fijo", true)
			_malla(raiz, Vector3(1.5, 0.2, 1.9), Vector3(0, 0.38, 0.03), lino)
			_malla(raiz, Vector3(1.6, 0.17, 1.3), Vector3(0, 0.43, 0.35), lino)
			_malla(raiz, Vector3(1.64, 0.18, 0.5), Vector3(0, 0.435, 0.65), manta).set_meta("fijo", true)
			for x in [-0.37, 0.37]:
				var almohada := MeshInstance3D.new()
				almohada.mesh = _uno(_mallas_de, ["bola"], func(): return SphereMesh.new())  # de 1 m (sin la función, el juego exportado no arranca)
				almohada.material_override = lino
				almohada.scale = Vector3(0.68, 0.2, 0.42)
				almohada.position = Vector3(x, 0.55, -0.62)
				almohada.rotation.x = 0.25
				raiz.add_child(almohada)
			_choque(raiz, Vector3(1.6, 0.52, 2.0), Vector3(0, 0.26, 0.02))
			_choque(raiz, Vector3(1.7, 0.95, 0.09), Vector3(0, 0.475, -1.0))
			var sitio := Cama.new()
			sitio.con_dibujo = false
			raiz.add_child(sitio)
		"encimera", "fregadero":
			var tapa := _de("concrete_wall_004")
			_detalle(raiz, Vector3(1.0, 0.09, 0.5), Vector3(0, 0.045, -0.13), Color("1c1f22"))
			for x in [-0.25, 0.25]:
				_malla(raiz, Vector3(0.49, 0.76, 0.56), Vector3(x, 0.47, -0.12), mat)
				_detalle(raiz, Vector3(0.22, 0.02, 0.02), Vector3(x, 0.77, 0.17), Color("24282c"))
			_detalle(raiz, Vector3(0.98, 0.74, 0.54), Vector3(0, 0.47, -0.12), Color("1c1f22"))
			if tipo == "encimera":
				_malla(raiz, Vector3(1.0, 0.05, 0.64), Vector3(0, 0.875, -0.08), tapa)
			else:
				for x in [-0.385, 0.385]:
					_malla(raiz, Vector3(0.23, 0.05, 0.64), Vector3(x, 0.875, -0.08), tapa)
				for z in [-0.35, 0.19]:
					_malla(raiz, Vector3(0.54, 0.05, 0.1), Vector3(0, 0.875, z), tapa)
				_detalle(raiz, Vector3(0.54, 0.02, 0.44), Vector3(0, 0.85, -0.08), Color("8d949b"))
				_grifo(raiz, 0.9, -0.34)
			_choque(raiz, Vector3(1.0, 0.9, 0.64), Vector3(0, 0.45, -0.08))
		"chimenea":
			var ladrillo := _de("red_brick")
			var piedra := _de("concrete_layers_02")
			for x in [-0.7, 0.7]:
				_malla(raiz, Vector3(0.5, ALTO_PARED, 0.55), Vector3(x, ALTO_PARED / 2.0, -0.125), mat)
			_malla(raiz, Vector3(0.9, ALTO_PARED - 1.15, 0.55), Vector3(0, 1.15 + (ALTO_PARED - 1.15) / 2.0, -0.125), mat)
			_malla(raiz, Vector3(0.9, 1.15, 0.05), Vector3(0, 0.575, -0.375), ladrillo)
			_malla(raiz, Vector3(2.1, 0.28, 0.85), Vector3(0, 0.14, 0.025), piedra)
			_malla(raiz, Vector3(2.1, 0.1, 0.72), Vector3(0, 1.25, -0.04), _de("weathered_plank_siding"))
			var corteza := _de("metasequoia_bark", 0.5)
			for l in [[-0.13, 0.36, 0.12, 0.25], [0.13, 0.36, -0.12, -0.2], [0.0, 0.48, 0.0, 0.5]]:
				var tronco := _malla(raiz, Vector3(0.6, 0.12, 0.12), Vector3(0, l[1], l[2] - 0.1), corteza)
				tronco.rotation.y = l[3]
			var llama := Aspecto.fuego(0.62, 0.62)
			llama.position = Vector3(0, 0.44, -0.08)
			llama.set_meta("fijo", true)
			raiz.add_child(llama)
			_luz_farol(raiz, 0.9)
			(raiz.get_child(-1) as OmniLight3D).position.z = 0.5
			_choque(raiz, Vector3(2.1, ALTO_PARED, 0.62), Vector3(0, ALTO_PARED / 2.0, -0.09))
			_choque(raiz, Vector3(2.1, 0.28, 0.85), Vector3(0, 0.14, 0.025))
		"banera":
			for z in [-0.35, 0.39]:
				_malla(raiz, Vector3(1.7, 0.56, 0.1), Vector3(0, 0.28, z), mat)
			for x in [-0.8, 0.8]:
				_malla(raiz, Vector3(0.1, 0.56, 0.64), Vector3(x, 0.28, 0.02), mat)
			_detalle(raiz, Vector3(1.5, 0.05, 0.64), Vector3(0, 0.12, 0.02), Color("e8ebea"))
			_detalle(raiz, Vector3(1.5, 0.02, 0.64), Vector3(0, 0.42, 0.02), Color(0.45, 0.78, 0.82, 0.6))
			_grifo(raiz, 0.56, -0.35)
			_choque(raiz, Vector3(1.7, 0.56, 0.84), Vector3(0, 0.28, 0.02))
		"lavabo":
			_malla(raiz, Vector3(0.86, 0.5, 0.44), Vector3(0, 0.52, -0.18), _de("laminate_floor_02", 1.0))
			_malla(raiz, Vector3(0.92, 0.06, 0.5), Vector3(0, 0.8, -0.15), mat)
			for x in [-0.25, 0.25]:
				_detalle(raiz, Vector3(0.03, 0.12, 0.34), Vector3(x, 0.89, -0.12), Color("f2f3f1"))
			for z in [-0.28, 0.04]:
				_detalle(raiz, Vector3(0.53, 0.12, 0.03), Vector3(0, 0.89, z), Color("f2f3f1"))
			_detalle(raiz, Vector3(0.5, 0.02, 0.32), Vector3(0, 0.85, -0.12), Color("dfe3e2"))
			_grifo(raiz, 0.83, -0.34)
			_detalle(raiz, Vector3(0.86, 0.96, 0.03), Vector3(0, 1.62, -0.385), Color("24282c"))
			var luna: StandardMaterial3D = _uno(_materiales, ["luna"], func():
				var m := StandardMaterial3D.new()
				m.metallic = 1.0
				m.roughness = 0.04
				m.albedo_color = Color("dfe8ea")
				return m)
			_malla(raiz, Vector3(0.8, 0.9, 0.03), Vector3(0, 1.62, -0.375), luna).set_meta("fijo", true)
			_choque(raiz, Vector3(0.92, 0.9, 0.5), Vector3(0, 0.5, -0.15))
		"banco":
			_cuerpo(raiz, Vector3(1.0, 0.09, 0.36), Vector3(0, 0.43, 0), mat)
			for x in [-0.38, 0.38]:
				_cuerpo(raiz, Vector3(0.09, 0.39, 0.3), Vector3(x, 0.195, 0), mat)
		"mesa_comer":
			_cuerpo(raiz, Vector3(1.0, 0.09, 1.0), Vector3(0, 0.76, 0), mat)
			for x in [-0.4, 0.4]:
				for z in [-0.4, 0.4]:
					_malla(raiz, Vector3(0.1, 0.72, 0.1), Vector3(x, 0.36, z), mat)
		"estanteria":
			for x in [-0.46, 0.46]:
				_malla(raiz, Vector3(0.07, 1.9, 0.34), Vector3(x, 0.95, -0.2), mat)
			for i in 4:
				_malla(raiz, Vector3(0.86, 0.06, 0.34), Vector3(0, 0.2 + i * 0.55, -0.2), mat)
			_malla(raiz, Vector3(0.86, 1.7, 0.03), Vector3(0, 1.0, -0.355), mat)
			_detalle(raiz, Vector3(0.22, 0.2, 0.2), Vector3(-0.2, 0.88, -0.18), Color("7a8a6a"))
			_detalle(raiz, Vector3(0.3, 0.14, 0.22), Vector3(0.15, 1.4, -0.18), Color("9a6a3a"))
			_choque(raiz, Vector3(1.0, 1.9, 0.36), Vector3(0, 0.95, -0.2))
		"farol":
			_cuerpo(raiz, Vector3(0.34, 0.08, 0.34), Vector3(0, 0.04, 0), mat)
			_cuerpo(raiz, Vector3(0.1, 1.5, 0.1), Vector3(0, 0.8, 0), mat)
			_detalle(raiz, Vector3(0.2, 0.26, 0.2), Vector3(0, 1.68, 0), Color("ffb45a"), true)
			_malla(raiz, Vector3(0.3, 0.06, 0.3), Vector3(0, 1.84, 0), mat)
			_luz_farol(raiz)
		"luz_tejedora":
			_cuerpo(raiz, Vector3(0.4, 0.16, 0.4), Vector3(0, 0.08, 0), mat)
			for x in [-0.17, 0.17]:
				_malla(raiz, Vector3(0.05, 1.1, 0.05), Vector3(x, 0.7, 0), mat)
			_detalle(raiz, Vector3(0.14, 0.4, 0.14), Vector3(0, 0.95, 0), Color("a8ecff"), true)
			var claro := OmniLight3D.new()
			claro.light_color = Color("b8e8ff")
			claro.light_energy = 2.2
			claro.omni_range = 14.0
			claro.distance_fade_enabled = true
			claro.position.y = 1.4
			raiz.add_child(claro)
		"maceta":
			_cuerpo(raiz, Vector3(0.44, 0.4, 0.44), Vector3(0, 0.2, 0), mat)
			_detalle(raiz, Vector3(0.36, 0.03, 0.36), Vector3(0, 0.405, 0), Color("3a2a1c"))
			_planta(raiz)


func _planta(raiz: Node3D) -> void:
	for i in 5:
		_detalle(raiz, Vector3(0.12, 0.3 + 0.07 * (i % 3), 0.12), Vector3(cos(i * 1.3) * 0.1, 0.6, sin(i * 1.3) * 0.1), Color("4a8a45").lightened(i * 0.05))


func _luz_farol(raiz: Node3D, y := 1.7) -> void:
	var luz := OmniLight3D.new()
	luz.light_color = Color("ffb56a")
	luz.light_energy = 1.6
	luz.omni_range = 7.0
	luz.distance_fade_enabled = true
	luz.position.y = y
	raiz.add_child(luz)


func _modelo(padre: Node3D, tipo: String, material_de: String) -> Node3D:
	var modelo := Aspecto.crear(tipo, material_de)
	padre.add_child(modelo)
	for m: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		m.set_meta("modelo", true)
	return modelo


# Algunos muebles usan un modelo; el choque sigue siendo una caja sencilla.
func _mueble_con_modelo(raiz: Node3D, tipo: String, mat: Material, material_de: String) -> void:
	var modelo := _modelo(raiz, tipo, material_de)
	var ficha: Array = Aspecto.MODELOS[material_de][tipo]
	if ficha.size() > 3:
		modelo.position = ficha[3]
	match tipo:
		"farol":
			if material_de == "hierro":  # una farola de brazo: cuelga de un poste algo retrasado
				_cuerpo(raiz, Vector3(0.34, 0.08, 0.34), Vector3(0, 0.04, -0.2), mat)
				_cuerpo(raiz, Vector3(0.12, 2.06, 0.12), Vector3(0, 1.11, -0.2), mat)
				modelo.position = Vector3(0, 1.2, -0.14)
				_detalle(raiz, Vector3(0.06, 0.08, 0.06), Vector3(0, 1.67, 0.29), Color("ffb45a"), true)
				_luz_farol(raiz)
				return
			_cuerpo(raiz, Vector3(0.34, 0.08, 0.34), Vector3(0, 0.04, 0), mat)
			_cuerpo(raiz, Vector3(0.1, 1.42, 0.1), Vector3(0, 0.79, 0), mat)
			modelo.position.y = 1.5
			_detalle(raiz, Vector3(0.05, 0.09, 0.05), Vector3(0, 1.68, 0), Color("ffb45a"), true)
			_luz_farol(raiz)
			return
		"maceta":
			_planta(raiz)
		"lampara_techo":
			_luz_farol(raiz, 2.1)
		"lampara_moderna":
			_luz_farol(raiz, 2.05)
		"aplique":
			_detalle(raiz, Vector3(0.09, 0.22, 0.04), Vector3(0, 1.75, -0.33), Color("ffb45a"), true)
			_luz_farol(raiz, 1.75)
	var tam: Vector3 = ficha[2]
	_choque(raiz, tam, ficha[4] if ficha.size() > 4 else Vector3(0, tam.y / 2.0, modelo.position.z))


# Una caja con su forma y su choque.
func _cuerpo(padre: Node3D, tam: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	cuerpo.position = pos
	_malla(cuerpo, tam, Vector3.ZERO, mat)
	var choque := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	choque.shape = forma
	cuerpo.add_child(choque)
	padre.add_child(cuerpo)
	return cuerpo


func _pared(raiz: Node3D, tipo: String, mat: Material, material_de := "") -> void:
	const E := 0.2
	match tipo:
		"valla":
			# Dos postes y dos travesaños; los postes bajan un poco para tapar los desniveles.
			for x in [-S / 2.0 + 0.08, 0.0, S / 2.0 - 0.08]:
				_cuerpo(raiz, Vector3(0.14, ALTO_VALLA + 0.4, 0.14), Vector3(x, (ALTO_VALLA - 0.4) / 2.0, 0), mat)
			for y in [0.45, 0.9]:
				_cuerpo(raiz, Vector3(S, 0.12, 0.07), Vector3(0, y, 0), mat)
		"valla_puerta":
			for x in [-S / 2.0 + 0.08, S / 2.0 - 0.08]:
				_cuerpo(raiz, Vector3(0.16, ALTO_VALLA + 0.5, 0.16), Vector3(x, (ALTO_VALLA - 0.3) / 2.0, 0), mat)
			var cancela := Puerta.new()
			cancela.position = Vector3(-S / 2.0 + 0.18, 0, 0)
			raiz.add_child(cancela)
			var hoja := _cuerpo(cancela, Vector3(2.6, 0.12, 0.07), Vector3(1.31, 0.9, 0), mat)
			_malla(hoja, Vector3(2.6, 0.12, 0.07), Vector3(0, -0.55, 0), mat)
			for i in 5:
				_malla(hoja, Vector3(0.09, 0.85, 0.05), Vector3(-1.24 + i * 0.62, -0.28, 0), mat)
			cancela.choque = hoja.get_child(1)
			(cancela.choque.shape as BoxShape3D).size.y = 1.0
			cancela.choque.position.y = -0.35
		"pared_baja":
			_cuerpo(raiz, Vector3(S, 1.35, E), Vector3(0, 0.675, 0), mat)
		"pared_cristal":
			for x in [-1.42, 0.0, 1.42]:
				_malla(raiz, Vector3(0.16, ALTO_PARED, E), Vector3(x, ALTO_PARED / 2.0, 0), mat)
			for y in [0.1, ALTO_PARED - 0.1]:
				_malla(raiz, Vector3(S, 0.2, E), Vector3(0, y, 0), mat)
			_detalle(raiz, Vector3(S - 0.1, ALTO_PARED - 0.2, 0.04), Vector3(0, ALTO_PARED / 2.0, 0), Color(0.66, 0.9, 0.86, 0.28))
			_choque(raiz, Vector3(S, ALTO_PARED, E), Vector3(0, ALTO_PARED / 2.0, 0))
		"barandilla":
			for x in [-1.47, 0.0, 1.47]:
				_malla(raiz, Vector3(0.06, 1.0, 0.06), Vector3(x, 0.5, 0), mat)
			_malla(raiz, Vector3(S, 0.05, 0.08), Vector3(0, 1.02, 0), mat)
			_detalle(raiz, Vector3(S - 0.06, 0.82, 0.02), Vector3(0, 0.53, 0), Color(0.66, 0.9, 0.86, 0.28))
			_choque(raiz, Vector3(S, 1.05, 0.1), Vector3(0, 0.525, 0))
		"ventanal_puerta":
			var vidrio := Color(0.66, 0.9, 0.86, 0.28)
			for x in [-1.42, -0.66, 0.66, 1.42]:
				_malla(raiz, Vector3(0.16 if absf(x) > 1.0 else 0.1, ALTO_PARED, E), Vector3(x, ALTO_PARED / 2.0, 0), mat)
			_malla(raiz, Vector3(S, 0.2, E), Vector3(0, ALTO_PARED - 0.1, 0), mat)
			_malla(raiz, Vector3(1.24, 0.1, E), Vector3(0, 2.15, 0), mat)
			_detalle(raiz, Vector3(1.22, 0.34, 0.04), Vector3(0, 2.34, 0), vidrio)
			for x in [-1.03, 1.03]:
				_malla(raiz, Vector3(0.64, 0.2, E), Vector3(x, 0.1, 0), mat)
				_detalle(raiz, Vector3(0.62, ALTO_PARED - 0.4, 0.04), Vector3(x, ALTO_PARED / 2.0, 0), vidrio)
				_choque(raiz, Vector3(0.92, ALTO_PARED, E), Vector3(signf(x) * 1.04, ALTO_PARED / 2.0, 0))
			_choque(raiz, Vector3(1.24, ALTO_PARED - 2.1, E), Vector3(0, 2.4, 0))
			var entrada := Puerta.new()
			entrada.position = Vector3(-0.6, 0, 0)
			raiz.add_child(entrada)
			_choque(entrada, Vector3(1.18, 2.08, 0.07), Vector3(0.6, 1.05, 0))
			entrada.choque = entrada.get_child(0).get_child(0)
			for x in [0.05, 1.15]:
				_malla(entrada, Vector3(0.09, 2.08, 0.07), Vector3(x, 1.05, 0), mat)
			for y in [0.07, 2.04]:
				_malla(entrada, Vector3(1.18, 0.1, 0.07), Vector3(0.6, y, 0), mat)
			_detalle(entrada, Vector3(1.04, 1.9, 0.03), Vector3(0.6, 1.05, 0), vidrio)
			for z in [-0.07, 0.07]:
				_detalle(entrada, Vector3(0.03, 0.5, 0.03), Vector3(1.08, 1.1, z), Color("c9ced4"))
		"hastial":
			_prisma(raiz, [Vector2(1.5, -0.3), Vector2(-1.5, 1.2), Vector2(-1.5, -0.3)], E, mat).rotation.y = PI / 2.0
		"pared_puerta":
			var ancho_pilar := (S - 1.2) / 2.0
			for lado in [-1.0, 1.0]:
				_cuerpo(raiz, Vector3(ancho_pilar, ALTO_PARED, E), Vector3(lado * (0.6 + ancho_pilar / 2.0), ALTO_PARED / 2.0, 0), mat)
			_cuerpo(raiz, Vector3(1.2, ALTO_PARED - 2.1, E), Vector3(0, 2.1 + (ALTO_PARED - 2.1) / 2.0, 0), mat)
			var puerta := Puerta.new()
			puerta.position = Vector3(-0.6, 0, 0)
			raiz.add_child(puerta)
			var hoja := _cuerpo(puerta, Vector3(1.15, 2.1, 0.08), Vector3(0.575, 1.05, 0), mat)
			puerta.choque = hoja.get_child(1)
			if Aspecto.tiene_modelo(tipo, material_de):
				hoja.get_child(0).free()  # en vez de la hoja lisa, la reja
				var reja := _modelo(puerta, tipo, material_de)
				reja.position.x = 0.03
				for parte in reja.get_children():
					if parte.name != "large_iron_gate_right_door":
						parte.free()
		"porton":
			for lado in [-1.0, 1.0]:
				_cuerpo(raiz, Vector3(0.5, ALTO_PARED, E), Vector3(lado * 1.25, ALTO_PARED / 2.0, 0), mat)
			_cuerpo(raiz, Vector3(2.0, ALTO_PARED - 2.28, E), Vector3(0, 2.28 + (ALTO_PARED - 2.28) / 2.0, 0), mat)
			for lado in [-1.0, 1.0]:  # las esquinas que deja el arco
				_prisma(raiz, [Vector2(lado, 1.8), Vector2(lado, 2.28), Vector2(lado * 0.4, 2.28)], 0.06, mat).rotation.y = PI / 2.0
			var marco := _modelo(raiz, tipo, material_de)
			marco.position.x = 0.045
			var bisagra := Puerta.new()
			bisagra.otra = Node3D.new()
			for par in [[bisagra, "large_castle_door_left", 1.0], [bisagra.otra, "large_castle_door_right", -1.0]]:
				var gira: Node3D = par[0]
				var parte: Node3D = marco.get_node(par[1])
				gira.position = Vector3(parte.position.x + 0.045, 0, 0)
				raiz.add_child(gira)
				marco.remove_child(parte)
				parte.owner = null
				gira.add_child(parte)
				parte.transform = Transform3D(Basis.from_scale(marco.scale), Vector3(0, parte.position.y * marco.scale.y, 0))
				_choque(gira, Vector3(0.93, 2.2, 0.1), Vector3(par[2] * 0.47, 1.1, 0))
			bisagra.choque = bisagra.get_child(1).get_child(0)
			bisagra.choque_otra = bisagra.otra.get_child(1).get_child(0)
		"pared_ventana":
			for lado in [-1.0, 1.0]:
				_cuerpo(raiz, Vector3(0.7, ALTO_PARED, E), Vector3(lado * 1.15, ALTO_PARED / 2.0, 0), mat)
			_cuerpo(raiz, Vector3(1.6, 1.0, E), Vector3(0, 0.5, 0), mat)
			_cuerpo(raiz, Vector3(1.6, ALTO_PARED - 2.0, E), Vector3(0, 2.0 + (ALTO_PARED - 2.0) / 2.0, 0), mat)
		_:
			_cuerpo(raiz, Vector3(S, ALTO_PARED, E), Vector3(0, ALTO_PARED / 2.0, 0), mat)
