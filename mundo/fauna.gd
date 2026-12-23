extends Node3D
# Los animales del mundo: aparecen donde nadie mira y, cuando el suelo que pisan se descarga, se quedan
# "dormidos" (apuntados en una lista) hasta que alguien vuelve. No se borran por alejarse un poco. Aquí también viven el viento, las lanzas en el aire y el guardián de la costa.

const AnimalReal := preload("res://arte/animal_real.gd")
const Criatura := preload("res://entidades/criatura.gd")
const Ruinas := preload("res://arte/ruinas.gd")
const Hiemal := preload("res://entidades/hiemal.gd")
const Coro := preload("res://entidades/coro.gd")
const Espejismo := preload("res://entidades/espejismo.gd")
const Gorm := preload("res://entidades/gorm.gd")
const Ahogado := preload("res://entidades/ahogado.gd")
const Guardian := preload("res://entidades/guardian.gd")
const JEFES := {"guardian": Guardian, "ahogado": Ahogado, "gorm": Gorm, "espejismo": Espejismo, "hiemal": Hiemal, "coro": Coro}
const MANADAS := 3
const RASTRILLOS := 5
const CALMA := 150.0             # alrededor de donde se empieza no hay tigres
const CERCA := 150.0             # en este círculo alrededor de un jugador se cuenta cuántos animales hay
const APARTE := 45.0             # ninguno nuevo nace más cerca de un jugador que esto
const OLVIDO := 5400.0           # un salvaje dormido más de tres días de juego (segundos) se ha ido a otra parte

var mundo: Node3D
var automatica := true          # las pruebas la apagan para colocar animales a mano
var animales: Array = []
var dormidos: Array = []        # los salvajes de las zonas descargadas, como los guarda ficha()
var viento := Vector3(1, 0, 0)  # hacia dónde sopla
var guardian
var guardian_vencido := false
var guarida := Vector3.ZERO
var ahogado
var ahogado_vencido := false
var gorm
var gorm_vencido := false
var espejismo
var espejismo_vencido := false
var hiemal
var hiemal_vencido := false
var coro
var coro_vencido := false
var lanzas: Array = []          # {nodo, vel, id, desgaste, dano, vida}

var casas := {}                 # guardián -> dónde vive, aunque ya esté vencido

var _plazo := 0.0
var _plazo_sueno := 0.0
var _ultimo_grupo := 0
var _angulo_viento := 0.0


func iniciar(m: Node3D) -> void:
	mundo = m
	AnimalReal.preparar()
	_angulo_viento = randf() * TAU
	guarida = _buscar_guarida()
	_crear_nave()
	guardian = Guardian.new()
	guardian.iniciar(mundo, "guardian")
	add_child(guardian)
	guardian.global_position = guarida + Vector3.UP * 0.3
	guardian.hogar = guardian.global_position
	casas["guardian"] = guarida
	animales.append(guardian)


# El guardián del pantano espera junto a su nodo (lo llama la historia al preparar el lugar).
func poner_ahogado(pos: Vector3) -> void:
	casas["ahogado"] = pos
	ahogado = Ahogado.new()
	ahogado.iniciar(mundo, "ahogado")
	ahogado.position = pos + Vector3.UP * 0.3
	add_child(ahogado)
	ahogado.hogar = ahogado.global_position
	animales.append(ahogado)


func poner_gorm(pos: Vector3) -> void:
	casas["gorm"] = pos
	gorm = Gorm.new()
	gorm.iniciar(mundo, "gorm")
	gorm.position = pos + Vector3.UP * 0.3
	add_child(gorm)
	gorm.hogar = gorm.global_position
	animales.append(gorm)


func poner_espejismo(pos: Vector3) -> void:
	casas["espejismo"] = pos
	espejismo = Espejismo.new()
	espejismo.iniciar(mundo, "espejismo")
	espejismo.position = pos + Vector3.UP * 0.3
	add_child(espejismo)
	espejismo.hogar = espejismo.global_position
	animales.append(espejismo)


func poner_hiemal(pos: Vector3) -> void:
	hiemal = _jefe(Hiemal, "hiemal", pos)


func poner_coro(pos: Vector3) -> void:
	coro = _jefe(Coro, "coro", pos)


func _jefe(guion, especie: String, pos: Vector3):
	casas[especie] = pos
	var a = guion.new()
	a.iniciar(mundo, especie)
	a.position = pos + Vector3.UP * 0.3
	add_child(a)
	a.hogar = a.global_position
	animales.append(a)
	return a


func _vivo(a) -> bool:
	return is_instance_valid(a) and not a.is_queued_for_deletion()


# Vuelve a poner en su casa a un guardián ya vencido. La historia y la partida lo siguen dando por vencido.
func revivir(e: String) -> void:
	if not _vivo(get(e)):
		set(e, _jefe(JEFES[e], e, casas[e]))
	get(e).despertado = true


# El truco de Superdios: los guardianes vencidos vuelven a esperarte. Devuelve lo que hay que contarle al jugador.
func despertar_jefes() -> String:
	var hacia := Vector3.INF
	var nombre := ""
	for e in JEFES:
		if get(e + "_vencido") and casas.has(e):
			revivir(e)
			var v: Vector3 = casas[e] - mundo.jugador.global_position
			if v.length() < hacia.length():
				hacia = v
				nombre = get(e).nombre()
	if nombre == "":
		return tr("dios.sin_vencer")
	return tr("dios.vuelven").format({"quien": nombre, "n": int(hacia.length()), "rumbo": rumbo(hacia)})


# Hiemal trae la ventisca mientras pelea.
func ventisca() -> bool:
	return _vivo(hiemal) and (hiemal.despertado or not hiemal_vencido) and hiemal.estado != "escondido" \
		and mundo.jugador != null and mundo.jugador.global_position.distance_to(hiemal.hogar) < 45.0


func crear(especie: String, pos: Vector3, macho := false) -> Criatura:
	var a := Criatura.new()
	a.iniciar(mundo, especie, macho)
	a.position = Vector3(pos.x, mundo.terreno.altura(pos.x, pos.z) + 0.3, pos.z)
	add_child(a)
	animales.append(a)
	return a


# Una manada de trotones: un macho, dos hembras y una cría.
func crear_manada(centro: Vector3) -> Array:
	var grupo: Array = []
	for i in 4:
		grupo.append(crear("cria" if i == 3 else "troton", centro + Vector3((i % 2) * 2.5, 0, (i / 2) * 2.5), i == 0))
	return _agrupar(grupo)


# Un lobo macho, que es el jefe, y dos más.
func crear_jauria(centro: Vector3) -> Array:
	var grupo: Array = []
	for i in 3:
		grupo.append(crear("lobo", centro + Vector3((i % 2) * 2.5, 0, (i / 2) * 2.5), i == 0))
	return _agrupar(grupo)


func _agrupar(grupo: Array) -> Array:
	_ultimo_grupo += 1
	for a in grupo:
		a.manada = grupo.duplicate()
		a.grupo = _ultimo_grupo
	return grupo


# --- Dormir y despertar ---

# Todo lo que hace falta para volver a poner a un salvaje donde estaba. También es lo que se guarda en la partida.
func ficha(a) -> Dictionary:
	return {"especie": a.especie, "macho": a.macho, "pos": a.global_position, "giro": a.rotation.y, "vida": a.vida,
		"confianza": a.confianza, "hogar": a.hogar, "grupo": a.grupo, "queda": OLVIDO}


func es_salvaje(a) -> bool:
	return not a.domado and not a.has_method("texto_barra")  # los que tienen barra son los jefes


# Los de ahora y los dormidos, para guardar la partida.
func salvajes() -> Array:
	return animales.filter(es_salvaje).map(ficha) + dormidos


func poner_dormidos(lista: Array) -> void:
	dormidos = lista
	for f in lista:
		_ultimo_grupo = maxi(_ultimo_grupo, f["grupo"])


func _dormir(a) -> void:
	dormidos.append(ficha(a))
	for b in a.manada:
		if b != a and is_instance_valid(b):
			b.manada.erase(a)
	retirar(a)


func _despertar(f: Dictionary) -> void:
	var a := crear(f["especie"], f["pos"], f["macho"])
	a.global_position = f["pos"]
	a.rotation.y = f["giro"]
	a.vida = f["vida"]
	a.confianza = f["confianza"]
	a.hogar = f["hogar"]
	a.grupo = f["grupo"]
	if a.grupo > 0:
		var juntos := animales.filter(func(b): return es_salvaje(b) and b.grupo == a.grupo)
		for b in juntos:
			b.manada = juntos.duplicate()


# Se duermen cuando se descarga su suelo (ya no se ve) y despiertan en cuanto vuelve a cargarse.
func _turnos(centros: Array, delta: float) -> void:
	for a in animales.duplicate():
		if es_salvaje(a) and not mundo.tiene_suelo(a.global_position) \
				and centros.all(func(p): return a.global_position.distance_to(p) > CERCA):
			_dormir(a)
	var siguen: Array = []
	for f in dormidos:
		f["queda"] -= delta
		if mundo.tiene_suelo(f["pos"]):
			_despertar(f)
		elif f["queda"] > 0.0 or f["confianza"] > 0:  # al que ya come de tu mano no se le olvida
			siguen.append(f)
	dormidos = siguen


func retirar(a) -> void:
	animales.erase(a)
	a.remove_from_group("interactuables")
	a.queue_free()


func _physics_process(delta: float) -> void:
	_angulo_viento += sin(Time.get_ticks_msec() / 40000.0) * delta * 0.03
	viento = Vector3(cos(_angulo_viento), 0, sin(_angulo_viento))
	_mover_lanzas(delta)
	_plazo -= delta
	_plazo_sueno += delta
	if not automatica or mundo.jugador == null:
		return
	var centros := jugadores().map(func(j): return j.global_position)
	if _plazo_sueno > 0.25:
		_turnos(centros, _plazo_sueno)
		_plazo_sueno = 0.0
	if _plazo > 0.0:
		return
	_plazo = 4.0
	for p in centros:
		_poblar(p)


# El anfitrión y, en red, los invitados.
func jugadores() -> Array:
	return [mundo.jugador] + mundo.invitados


func presa(pos: Vector3):
	if mundo.jugador == null:
		return null
	var mejor = mundo.jugador
	for j in mundo.invitados:
		if j.global_position.distance_to(pos) < mejor.global_position.distance_to(pos):
			mejor = j
	return mejor


func _poblar(p: Vector3) -> void:
	var manadas := 0
	var rastrillos := 0
	var mandibulas := 0
	var tigres := 0
	var lobos := 0
	for a in animales:
		if not es_salvaje(a) or a.global_position.distance_to(p) > CERCA:
			continue
		if a.especie == "mandibula":
			mandibulas += 1
		elif a.especie == "tigre":
			tigres += 1
		elif a.especie == "lobo":
			lobos += 1
		elif a.especie == "rastrillo":
			rastrillos += 1
		elif a.macho:
			manadas += 1
	if mandibulas < 4 and mundo.terreno.en_pantano(p.x, p.z):
		var s := p + Vector3(randf_range(20.0, 45.0), 0, 0).rotated(Vector3.UP, randf() * TAU)
		if not a_la_vista(s, 18.0) and mundo.terreno.en_pantano(s.x, s.z) and mundo.terreno.altura(s.x, s.z) > -0.5 and mundo.tiene_suelo(s):
			crear("mandibula", s)
	var sitio := _sitio_libre(p)
	if sitio == Vector3.ZERO:
		return
	if manadas < MANADAS:
		crear_manada(sitio)
	elif lobos + tigres < 1 and puede_haber_lobos(sitio):
		crear_jauria(sitio)
	elif lobos + tigres < 1 and puede_haber_tigre(sitio):
		crear("tigre", sitio)
	elif rastrillos < RASTRILLOS:
		crear("rastrillo", sitio)


# Uno solo, en tierra verde y lejos del punto de partida.
func puede_haber_tigre(s: Vector3) -> bool:
	var t = mundo.terreno
	var salida: Vector3 = t.punto_inicial()
	return Vector2(s.x - salida.x, s.z - salida.z).length() > CALMA \
		and not t.en_desierto(s.x, s.z) and not t.en_pantano(s.x, s.z)


# En el bosque cerrado y en las laderas de las montañas y las Cumbres. Donde hay lobos no hay tigre.
func puede_haber_lobos(s: Vector3) -> bool:
	var t = mundo.terreno
	return puede_haber_tigre(s) and (t.densidad_bosque(s.x, s.z) > 0.55 or t.en_montana(s.x, s.z) or t.en_cumbres(s.x, s.z))


# ¿Lo vería aparecer alguien? Demasiado cerca de un jugador, o delante de donde mira.
# shortcut: de los invitados solo se sabe hacia dónde apunta el cuerpo, no la cámara; mandar su mirada si se nota
func a_la_vista(s: Vector3, minimo := APARTE) -> bool:
	for j in jugadores():
		var hacia: Vector3 = s - j.global_position
		hacia.y = 0.0
		if hacia.length() < minimo:
			return true
		var yaw: float = j.mirada().x if j.has_method("mirada") else j.giro
		if hacia.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP, yaw)) > 0.3:
			return true
	return false


# Un punto en tierra, donde nadie mira, con suelo ya cargado. ZERO si no ha habido suerte.
func _sitio_libre(p: Vector3) -> Vector3:
	for intento in 8:
		var s := p + Vector3(randf_range(APARTE, 90.0), 0, 0).rotated(Vector3.UP, randf() * TAU)
		var h: float = mundo.terreno.altura(s.x, s.z)
		if h >= 0.8 and h <= 18.0 and mundo.tiene_suelo(s) and s.distance_to(guarida) >= 40.0 and not a_la_vista(s):
			return Vector3(s.x, h, s.z)
	return Vector3.ZERO


func _buscar_guarida() -> Vector3:
	var t = mundo.terreno
	var salida: Vector3 = t.punto_inicial()
	for paso in range(100, 400, 6):
		for signo in [-1.0, 1.0]:
			var x: float = salida.x + paso * signo
			var z: float = t.z_costa(x) - 16.0
			var h: float = t.altura(x, z)
			if h > 0.3 and h < 1.5 and absf(x - t.x_rio(z)) > 35.0 and x > 100.0 and x < t.LADO - 100.0:
				return Vector3(x, h, z)
	return salida + Vector3(100, 0, 0)


# El casco varado de una nave tejedora, donde vive el guardián.
func _crear_nave() -> void:
	var casco := StandardMaterial3D.new()
	preload("res://arte/aspecto.gd").poner_textura(casco, "metal_plate_02", 2.2)
	casco.albedo_color = Color(1.25, 1.25, 1.45)  # la textura es casi negra
	var brillo := Ruinas.cristal(Color("7fd1b9"), 2.4)
	for i in 7:
		var a := -1.9 + i * 0.63
		# Las cuadernas rodean la guarida por el norte y dejan el lado del mar abierto. Cada una, rota a su manera.
		var cuaderna := Ruinas.tallado([[-3.0, 1.0], [-0.6, 0.97], [1.4, 1.0], [3.0, 0.9]], 4, 740 + i, 0.05, 1.0, 0.36)
		for par in [[cuaderna, casco, 8.0], [Ruinas._caja(Vector3(0.15, 4.0, 0.15)), brillo, 7.6]]:
			Ruinas.pieza(self, par[0], par[1], guarida + Vector3(sin(a) * par[2], 2.0, -cos(a) * par[2]), Vector3(0.0, -a, 0.0))


# --- Lanzas arrojadas ---

func lanzar(desde: Vector3, velocidad: Vector3, id: String, desgaste: int, dano: float) -> void:
	var m := MeshInstance3D.new()
	var palo := BoxMesh.new()
	palo.size = Vector3(0.06, 0.06, 1.8)
	m.mesh = palo
	add_child(m)
	m.global_position = desde
	m.look_at(desde + velocidad)
	lanzas.append({"nodo": m, "vel": velocidad, "id": id, "desgaste": desgaste, "dano": dano, "vida": 4.0})


func _mover_lanzas(delta: float) -> void:
	for l in lanzas.duplicate():
		var n: MeshInstance3D = l["nodo"]
		l["vel"].y -= 9.0 * delta
		l["vida"] -= delta
		var nueva: Vector3 = n.global_position + l["vel"] * delta
		var dada = null
		for a in animales:
			if a.visible and Geometry3D.get_closest_point_to_segment(a.global_position + Vector3.UP * a.info["radio"], n.global_position, nueva).distance_to(a.global_position + Vector3.UP * a.info["radio"]) < a.info["radio"] + 0.2:
				dada = a
				break
		if dada != null:
			var msg: String = dada.recibir(l["dano"], true, 1.0)
			if msg != "" and mundo.jugador:
				mundo.jugador.mensaje.emit(msg)
		var q := PhysicsRayQueryParameters3D.create(n.global_position, nueva, 1)
		if mundo.jugador:
			q.exclude = [mundo.jugador.get_rid()]
		var pared := get_world_3d().direct_space_state.intersect_ray(q)
		if dada != null or not pared.is_empty() or nueva.y <= mundo.terreno.altura(nueva.x, nueva.z) or l["vida"] <= 0.0:
			# Se queda clavada donde cae: se recoge con E.
			var donde: Vector3 = nueva if pared.is_empty() else pared["position"] - l["vel"].normalized() * 0.3
			if l["desgaste"] > 0:
				mundo.tirar(l["id"], 1, donde, l["desgaste"])
			n.queue_free()
			lanzas.erase(l)
		else:
			n.global_position = nueva


# --- Para la pantalla ---

func texto_jefe() -> String:
	if _vivo(ahogado) and (ahogado.despertado or not ahogado_vencido) and ahogado.estado != "escondido":
		return ahogado.texto_barra()
	if _vivo(gorm) and (gorm.despertado or not gorm_vencido) and gorm.estado != "escondido":
		return gorm.texto_barra()
	if _vivo(espejismo) and (espejismo.despertado or not espejismo_vencido) and espejismo.estado != "escondido":
		return espejismo.texto_barra()
	for jefe in [hiemal, coro]:
		if is_instance_valid(jefe) and not jefe.is_queued_for_deletion() and jefe.estado != "escondido":
			return jefe.texto_barra()
	if not _vivo(guardian) or guardian_vencido and not guardian.despertado:
		return ""
	if guardian.estado != "escondido":
		return guardian.texto_barra()
	if mundo.jugador and mundo.jugador.global_position.distance_to(guarida) < 30.0:
		return tr("jefe.nave")
	return ""


func texto_viento() -> String:
	return tr("pantalla.viento") % rumbo(viento)


func rumbo(v: Vector3) -> String:
	var rumbos := ["este", "sureste", "sur", "suroeste", "oeste", "noroeste", "norte", "noreste"]
	return tr("rumbo." + rumbos[posmod(roundi(atan2(v.z, v.x) / (PI / 4.0)), 8)])
