extends Node3D
# La historia en el mundo: la consola de MERA, la ruina con su acertijo, los diarios y el objetivo en curso.

signal dialogo(lineas: Array)

const Misiones := preload("res://sistemas/misiones.gd")
const Punto := preload("res://entidades/punto_historia.gd")
const Ruinas := preload("res://arte/ruinas.gd")
const Texto := preload("res://nucleo/texto.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Naufrago := preload("res://arte/naufrago.gd")
const TRAJES := {"imani": "d8d0c0", "teo": "c86a30", "sable": "6a4a6e"}
const BALIZA := {"madera": 6, "piedra": 4, "cuerda": 2}
const PISO_CORAZON := 200.0  # el Corazón se dibuja muy por encima del mapa: desde dentro es una cueva
const ORDEN := ["Ola", "Sol", "Raíz"]
const COLORES := {"Ola": Color("4ab0ff"), "Sol": Color("ffb040"), "Raíz": Color("6fe07a")}

var mundo: Node3D
var misiones := Misiones.new()
var lugares := {}            # "consola", "ruina" -> Vector3
var eleccion := ""           # el final que has elegido en el Corazón
var extras := {}             # diarios y piedras que zumban, para el mapa (no entran en "lugares")
var _por_confirmar := ""
var pulsadas: Array = []     # piedras de la ruina pulsadas en orden
var _luces := {}
var _nodo_mat: StandardMaterial3D
var _nodo2_mat: StandardMaterial3D
var _nodo3_mat: StandardMaterial3D


func iniciar(m: Node3D) -> void:
	mundo = m
	var t = mundo.terreno
	var salida: Vector3 = t.punto_inicial()
	lugares["consola"] = _suelo(salida + Vector3(6.0, 0, -4.0))  # separada del cofre, para que E no dude
	lugares["ruina"] = _llano(Vector2(salida.x - 40.0, 300.0))
	t.claros.append(Vector3(lugares["ruina"].x, lugares["ruina"].z, 12.0))
	_consola()
	_ruina(lugares["ruina"])
	_pantano()
	_montanas()
	_desierto()
	_cumbres()
	_corazon()
	_voces()
	var sitios := [Vector2(salida.x - 130.0, salida.z - 90.0), Vector2(salida.x + 90.0, 520.0), Vector2(salida.x - 100.0, 390.0)]
	for i in 3:
		var p := _llano(sitios[i])
		t.claros.append(Vector3(p.x, p.z, 4.0))
		extras["diario_%d" % (i + 1)] = p
		_diario("diario_%d" % (i + 1), p)


# --- El Pantano del Velo: el campamento de Imani, el nodo enfermo y su guardián ---

func _pantano() -> void:
	var t = mundo.terreno
	var centro := _llano(Vector2(250.0, 560.0))
	t.pantano = Vector3(centro.x, centro.z, 130.0)
	lugares["nodo"] = centro
	lugares["imani"] = _llano(Vector2(centro.x + 80.0, centro.z + 50.0))
	t.despejes.append(Vector3(centro.x, centro.z, 16.0))
	t.despejes.append(Vector3(lugares["imani"].x, lugares["imani"].z, 7.0))

	var imani := _punto(lugares["imani"], "tocar.Hablar_Imani", _hablar_imani)
	_persona(imani, "imani")
	Ruinas.tienda(imani)

	_nodo_mat = _dibujar_nodo(centro, _tocar_nodo)
	mundo.fauna.poner_ahogado(_suelo(centro + Vector3(0, 0, -7.0)))


func _dibujar_nodo(centro: Vector3, al_tocar: Callable) -> StandardMaterial3D:
	return Ruinas.nodo(_punto(centro, "tocar.nodo", al_tocar), Color("d03a4a"))


# --- Las Montañas Hendidas: Sable, las estelas, el nodo de la cumbre y Gorm ---

func _montanas() -> void:
	var t = mundo.terreno
	t.montana = Vector3(800.0, 200.0, 170.0)
	var centro := Vector3(800.0, 0.0, 200.0)
	lugares["nodo2"] = _suelo(centro)
	lugares["sable"] = _suelo(centro + Vector3(-70, 0, 80))
	lugares["estela_1"] = _suelo(centro + Vector3(0, 0, 135))
	lugares["estela_2"] = _suelo(centro + Vector3(-90, 0, -20))
	lugares["estela_3"] = _suelo(centro + Vector3(60, 0, 50))
	t.despejes.append(Vector3(centro.x, centro.z, 20.0))
	for k in ["sable", "estela_1", "estela_2", "estela_3"]:
		t.despejes.append(Vector3(lugares[k].x, lugares[k].z, 5.0))

	var sable := _punto(lugares["sable"], "tocar.Hablar_Sable", _hablar_sable)
	_persona(sable, "sable")
	Ruinas.pieza(sable, Ruinas.tallado([[0.0, 0.035], [2.0, 0.028], [2.15, 0.07], [2.3, 0.01]], 6, 960, 0.008), Ruinas.liso(Color("6a5030"), 0.9), Vector3(0.45, 0, 0.1))

	for e in Misiones.datos()["estelas"]:
		var estela := _punto(lugares[e], "tocar.estela", _leer.bind("estelas", e, "lengua"))
		Ruinas.estela(estela, e.hash() % 7)

	_nodo2_mat = _dibujar_nodo(lugares["nodo2"], _tocar_nodo2)
	mundo.fauna.poner_gorm(_suelo(centro + Vector3(0, 0, -8.0)))


func _hablar_sable(j) -> String:
	match misiones.actual().get("id", ""):
		"sable":
			registrar("sable")
		"lengua":
			dialogo.emit([["Sable", "historia.sable_estelas"]])
		"pacto":
			registrar("pacto")
		_:
			if misiones.hechos.has("pacto"):
				j.cuerpo.calor = 100.0
				dialogo.emit([["Sable", "historia.sable_calor"]])
			else:
				dialogo.emit([["Sable", "historia.sable_antes"]])
	return ""


# Estelas y piezas de la nave: con las tres de un grupo se cumple su misión.
func _leer(_j, grupo: String, e: String, mision: String) -> String:
	if misiones.hechos.has(e):
		dialogo.emit([Misiones.datos()[grupo][e]])
		return ""
	registrar(e)
	if Misiones.datos()[grupo].keys().all(func(k): return misiones.hechos.has(k)):
		registrar(mision)
	return ""


func _tocar_nodo2(j) -> String:
	match misiones.actual().get("id", ""):
		"nodo2":
			registrar("nodo2")
		"gorm":
			return Texto.de("historia.vence_antes")
		"sanar2":
			if j.inventario.contar("corazon_gorm") < 1 or j.inventario.contar("cristal") < 3:
				dialogo.emit([["MERA", "historia.falta_sanar2"]])
			else:
				j.inventario.quitar("corazon_gorm", 1)
				j.inventario.quitar("cristal", 3)
				registrar("sanar2")
				_pintar_nodo()
		_:
			return Texto.de("historia.nodo_sano" if misiones.hechos.has("sanar2") else "historia.nodo2_antes")
	return ""


# --- El Desierto de Vidrio: Teo, las piezas de la nave, la llanura de vidrio y el Espejismo ---

func _desierto() -> void:
	var t = mundo.terreno
	t.desierto = Vector3(200.0, 200.0, 170.0)
	var centro := Vector3(200.0, 0.0, 200.0)
	lugares["nodo3"] = _suelo(centro)
	lugares["teo"] = _suelo(centro + Vector3(55, 0, 55))
	lugares["pieza_1"] = _suelo(centro + Vector3(-80, 0, 30))
	lugares["pieza_2"] = _suelo(centro + Vector3(10, 0, -85))
	lugares["pieza_3"] = _suelo(centro + Vector3(85, 0, -30))
	t.despejes.append(Vector3(centro.x, centro.z, 20.0))
	for k in ["teo", "pieza_1", "pieza_2", "pieza_3"]:
		t.despejes.append(Vector3(lugares[k].x, lugares[k].z, 5.0))

	var teo := _punto(lugares["teo"], "tocar.Hablar_Teo", _hablar_teo)
	_persona(teo, "teo")
	Ruinas.campamento_teo(teo)

	for e in Misiones.datos()["piezas"]:
		var p := _punto(lugares[e], "tocar.pieza", _leer.bind("piezas", e, "piezas"))
		Ruinas.pieza_nave(p, e.hash() % 7)

	Ruinas.vidrio(_punto_vacio(lugares["nodo3"]), 15.6)  # la llanura de vidrio

	_nodo3_mat = _dibujar_nodo(lugares["nodo3"], _tocar_nodo3)
	mundo.fauna.poner_espejismo(_suelo(centro + Vector3(0, 0, -8.0)))


func _hablar_teo(j) -> String:
	match misiones.actual().get("id", ""):
		"teo":
			registrar("teo")
		"piezas":
			dialogo.emit([["Teo", "historia.teo_piezas"]])
		"registro":
			registrar("registro")
		_:
			if misiones.hechos.has("registro"):
				j.cuerpo.sed = 100.0
				dialogo.emit([["Teo", "historia.teo_agua"]])
			else:
				dialogo.emit([["Teo", "historia.teo_antes"]])
	return ""


func _tocar_nodo3(j) -> String:
	match misiones.actual().get("id", ""):
		"nodo3":
			registrar("nodo3")
		"espejismo":
			return Texto.de("historia.vence_antes")
		"sanar3":
			if j.inventario.contar("corazon_espejismo") < 1 or j.inventario.contar("savia_fosil") < 3:
				dialogo.emit([["MERA", "historia.falta_sanar3"]])
			else:
				j.inventario.quitar("corazon_espejismo", 1)
				j.inventario.quitar("savia_fosil", 3)
				registrar("sanar3")
				_pintar_nodo()
		_:
			return Texto.de("historia.nodo_sano" if misiones.hechos.has("sanar3") else "historia.nodo3_antes")
	return ""


# --- Las Cumbres Blancas: la reunión, el sello y Hiemal ---

func _cumbres() -> void:
	var t = mundo.terreno
	t.cumbres = Vector3(500.0, 150.0, 135.0)
	var centro := Vector3(500.0, 0.0, 150.0)
	t.claros.append(Vector3(centro.x, centro.z, 22.0))
	t.claros.append(Vector3(centro.x, centro.z + 60.0, 25.0))  # debajo del Corazón no puede haber rocas
	lugares["cumbre"] = _suelo(centro)
	lugares["reunion"] = _suelo(centro + Vector3(0, 0, 115))
	t.despejes.append(Vector3(centro.x, centro.z + 115.0, 8.0))

	var campo := _punto(lugares["reunion"], "tocar.Hablar_todos", _reunirse)
	# El suelo sube detrás de la hoguera: la tienda y los tres van a su altura, no hundidos.
	var subida := func(x: float, z: float) -> float:
		return t.altura(lugares["reunion"].x + x, lugares["reunion"].z + z) - t.altura(lugares["reunion"].x, lugares["reunion"].z)
	Ruinas.reunion(campo, subida.call(0.0, -3.6))
	for i in 3:
		_persona(campo, ["imani", "teo", "sable"][i], Vector3((i - 1) * 1.8, subida.call((i - 1) * 1.8, -1.8), -1.8))

	var sello := _punto(lugares["cumbre"], "tocar.sello", _tocar_sello)
	Ruinas.sello(sello)
	mundo.fauna.poner_hiemal(_suelo(centro + Vector3(0, 0, -6.0)))


# Los supervivientes: el mismo traje que el náufrago, cada uno con su color. Miran hacia la hoguera (+z).
func _persona(padre: Node3D, quien: String, pos := Vector3.ZERO) -> void:
	var p: Node3D = Naufrago.crear(Color(TRAJES[quien]))
	p.position = pos
	p.rotation.y = PI
	padre.add_child(p)


func _reunirse(j) -> String:
	match misiones.actual().get("id", ""):
		"reunion":
			registrar("reunion")
		"sello", "hiemal", "bajar":
			j.cuerpo.calor = 100.0
			j.cuerpo.sed = 100.0
			dialogo.emit([["Imani", "historia.imani_reunion"]])
		_:
			dialogo.emit([["Teo", "historia.teo_reunion"]])
	return ""


func _tocar_sello(j) -> String:
	match misiones.actual().get("id", ""):
		"sello":
			registrar("sello")
		"hiemal":
			return Texto.de("historia.vence_antes")
		"bajar", "final", "":
			if not mundo.fauna.hiemal_vencido:
				return Texto.de("historia.sello_cerrado")
			_viajar(j, lugares["entrada"])
			registrar("bajar")
		_:
			return Texto.de("historia.sello_cerrado")
	return ""


func _viajar(j, a: Vector3) -> void:
	mundo.generar_sincrono(a, 1)
	j.global_position = a + Vector3.UP * 0.2
	j.velocity = Vector3.ZERO


# --- El Corazón: una cueva con un altar por cada final ---

func en_corazon(p: Vector3) -> bool:
	return p.y > PISO_CORAZON - 30.0


func _corazon() -> void:
	var c := Vector3(500.0, PISO_CORAZON, 210.0)
	lugares["corazon"] = c
	lugares["entrada"] = c + Vector3(0, 0, 15)
	var sala := _punto_vacio(c)
	var roca := Color("5a4e78")
	_muro(sala, Vector3(44, 1, 44), Vector3(0, -0.5, 0), roca)
	_muro(sala, Vector3(44, 1, 44), Vector3(0, 12.5, 0), roca.darkened(0.3))
	for s in [-1.0, 1.0]:
		_muro(sala, Vector3(1, 12, 44), Vector3(s * 22.0, 6, 0), roca)
		_muro(sala, Vector3(44, 12, 1), Vector3(0, 6, s * 22.0), roca)
	Ruinas.cueva(sala)
	Ruinas.corazon(sala)  # el Corazón
	for x in [-14.0, 14.0]:
		for z in [-14.0, 14.0]:
			var luz := OmniLight3D.new()
			luz.light_color = Color("8fb0ff")
			luz.omni_range = 26.0
			luz.light_energy = 1.6
			luz.position = Vector3(x, 8, z)
			sala.add_child(luz)
			Ruinas.farol(sala, Vector3(x * 1.35, 0, z * 1.35))

	var x := -10.0
	for f in Misiones.datos()["finales"]:
		var altar := _punto(c + Vector3(x, 0, -8), "altar." + f, _elegir.bind(f))
		Ruinas.altar(altar, Color.from_hsv(0.5 + x * 0.04, 0.6, 1.0))
		x += 5.0
	var salida := _punto(lugares["entrada"] + Vector3(0, 0, 4), "tocar.salida", _salir_del_corazon)
	Ruinas.portal(salida)
	mundo.fauna.poner_coro(c + Vector3(0, 0, -3))


func _salir_del_corazon(j) -> String:
	_viajar(j, lugares["cumbre"] + Vector3(0, 0, 4))
	return ""


func _muro(padre: Node3D, tam: Vector3, pos: Vector3, color: Color) -> void:
	var cuerpo := StaticBody3D.new()
	var choque := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	choque.shape = forma
	cuerpo.add_child(choque)
	cuerpo.position = pos
	padre.add_child(cuerpo)
	_caja(cuerpo, tam, Vector3.ZERO, color).material_override = Ruinas.piedra(color)


# Hay que pulsar dos veces en el mismo altar.
func _elegir(j, f: String) -> String:
	if j.get("quien") != null:
		return Texto.de("historia.decide_anfitrion")
	if misiones.hechos.has("final"):
		return Texto.de("historia.ya_decidido")
	if misiones.actual().get("id", "") != "final":
		return Texto.de("historia.todavia_no")
	if f == "secreto" and not (misiones.cumplidas.has("diarios") and misiones.cumplidas.has("voces")):
		dialogo.emit([["Uhl", "historia.falta_secreto"]])
		return ""
	if _por_confirmar != f:
		_por_confirmar = f
		return Texto.de("historia.otra_vez", Texto.de("altar." + f))
	_por_confirmar = ""
	eleccion = f
	if f in ["volver", "dominar"] and not mundo.fauna.coro_vencido:
		dialogo.emit([["Uhl", "historia.coro_uhl"], ["MERA", "historia.coro_mera"]])
	else:
		_terminar(f)
	return ""


func _terminar(f: String) -> void:
	eleccion = f
	misiones.hechos["fin_" + f] = true
	registrar("final")
	var lineas: Array = Misiones.datos()["finales"][f].duplicate()
	lineas.append(["titulo.fin", "historia.fin"])
	lineas.append(["MERA", "historia.salir_cueva"])
	dialogo.emit(lineas)


# --- Las voces de la tripulación de Sable ---

func _voces() -> void:
	var sitios := {"voz_1": lugares["ruina"] + Vector3(7, 0, -7), "voz_2": lugares["nodo"] + Vector3(12, 0, 8), "voz_3": lugares["nodo2"] + Vector3(13, 0, 2)}
	for e in sitios:
		extras[e] = _suelo(sitios[e])
		var p := _punto(_suelo(sitios[e]), "tocar.piedra_zumba", _escuchar.bind(e))
		Ruinas.zumbadora(p)


func _escuchar(_j, e: String) -> String:
	if not misiones.hechos.has("pacto"):
		return Texto.de("historia.voz_antes")
	dialogo.emit([Misiones.datos()["voces"][e]])
	registrar(e)
	return ""


func _hablar_imani(j) -> String:
	var id: String = misiones.actual().get("id", "")
	if id == "imani":
		registrar("imani")
	elif id == "remedio":
		if j.inventario.quitar("infusion", 1):
			registrar("remedio")
		else:
			dialogo.emit([["Imani", "historia.imani_corteza"]])
	elif misiones.hechos.has("remedio"):
		j.cuerpo.males.clear()
		dialogo.emit([["Imani", "historia.imani_cura"]])
	else:
		dialogo.emit([["Imani", "historia.imani_antes"]])
	return ""


func _tocar_nodo(j) -> String:
	match misiones.actual().get("id", ""):
		"nodo":
			registrar("nodo")
		"ahogado":
			return Texto.de("historia.vence_antes")
		"sanar":
			if j.inventario.contar("corazon_ahogado") < 1 or j.inventario.contar("corteza") < 3:
				dialogo.emit([["MERA", "historia.falta_sanar"]])
			else:
				j.inventario.quitar("corazon_ahogado", 1)
				j.inventario.quitar("corteza", 3)
				registrar("sanar")
				_pintar_nodo()
		_:
			return Texto.de("historia.nodo_sano" if misiones.hechos.has("sanar") else "historia.nodo_antes")
	return ""


func _pintar_nodo() -> void:
	for par in [[_nodo_mat, "sanar"], [_nodo2_mat, "sanar2"], [_nodo3_mat, "sanar3"]]:
		var color := Color("5ae08a") if misiones.hechos.has(par[1]) else Color("d03a4a")
		par[0].albedo_color = color
		par[0].emission = color


func _suelo(p: Vector3) -> Vector3:
	return Vector3(p.x, mundo.terreno.altura(p.x, p.z), p.z)


# El sitio seco y llano más cercano a un punto (x, z).
func _llano(cerca: Vector2) -> Vector3:
	var t = mundo.terreno
	for radio in range(0, 240, 8):
		for i in 16:
			var x := clampf(cerca.x + cos(i * TAU / 16.0) * radio, 100.0, t.LADO - 100.0)
			var z := clampf(cerca.y + sin(i * TAU / 16.0) * radio, 100.0, t.LADO - 100.0)
			var h: float = t.altura(x, z)
			if h > 0.8 and h < 20.0 and absf(t.altura(x + 5, z) - h) < 1.0 and absf(t.altura(x, z + 5) - h) < 1.0:
				return Vector3(x, h, z)
	return _suelo(Vector3(cerca.x, 0, cerca.y))


func registrar(nombre: String) -> void:
	var lineas := misiones.evento(nombre)
	if not lineas.is_empty():
		dialogo.emit(lineas)


# La sala del Corazón está construida en lo alto: solo se dibuja estando dentro (si no, se ve flotando).
func _ver_corazon() -> void:
	var dentro: bool = mundo.jugador != null and en_corazon(mundo.jugador.global_position)
	for n in get_children():
		if n is Node3D and en_corazon(n.position):
			n.visible = dentro
	if is_instance_valid(mundo.fauna.coro):
		mundo.fauna.coro.visible = dentro


func _process(_delta: float) -> void:
	_ver_corazon()
	if mundo.remoto:  # de visita, la historia la lleva el anfitrión
		return
	if mundo.fauna.guardian_vencido and not misiones.hechos.has("guardian"):
		registrar("guardian")
	if mundo.fauna.ahogado_vencido and not misiones.hechos.has("ahogado"):
		registrar("ahogado")
	if mundo.fauna.gorm_vencido and not misiones.hechos.has("gorm"):
		registrar("gorm")
	if mundo.fauna.espejismo_vencido and not misiones.hechos.has("espejismo"):
		registrar("espejismo")
	if mundo.fauna.hiemal_vencido and not misiones.hechos.has("hiemal"):
		registrar("hiemal")
	if mundo.fauna.coro_vencido and not misiones.hechos.has("final") and eleccion in ["volver", "dominar"]:
		_terminar(eleccion)


# --- Objetivo en pantalla ---

func texto_objetivo() -> String:
	var a := misiones.actual()
	if a.is_empty():
		return ""
	var texto := Texto.de("historia.objetivo", Texto.de("objetivo." + a["id"]))
	var p = destino()
	if p != null and mundo.jugador:
		var v: Vector3 = p - mundo.jugador.global_position
		var d := Vector2(v.x, v.z).length()
		if d > 8.0:
			texto += "\n" + Texto.de("historia.distancia", [roundi(d), mundo.fauna.rumbo(v)])
	return texto


# Dónde está lo que te pide la misión de ahora, o null si no es un sitio concreto.
# A dónde apunta la flecha y el mapa: a tus cosas si hay una tumba, y si no, a lo que pide la misión.
func destino() -> Variant:
	var t: Node3D = mundo.tumba_mas_cercana()
	if t == null:
		return _destino_mision()
	var p: Vector3 = t.position
	if mundo.jugador and en_corazon(p) != en_corazon(mundo.jugador.global_position):
		return lugares["cumbre"] if en_corazon(p) else lugares["entrada"] + Vector3(0, 0, 4)
	return p


func destino_es_tumba() -> bool:
	return mundo.tumba_mas_cercana() != null


func _destino_mision() -> Variant:
	var donde: String = misiones.actual().get("lugar", "")
	if donde in ["estelas", "piezas"]:  # la primera que falte
		for e in Misiones.datos()[donde]:
			if not misiones.hechos.has(e):
				donde = e
				break
	if donde == "":
		# Sin misión, dentro del Corazón la flecha enseña la salida: el portal del fondo.
		if mundo.jugador and en_corazon(mundo.jugador.global_position):
			return lugares["entrada"] + Vector3(0, 0, 4)
		return null
	var p: Vector3 = mundo.fauna.guarida if donde == "guarida" else lugares[donde]
	# El Corazón está aparte: desde fuera se entra por el sello y desde dentro se sale por el portal.
	if mundo.jugador and en_corazon(p) != en_corazon(mundo.jugador.global_position):
		return lugares["cumbre"] if en_corazon(p) else lugares["entrada"] + Vector3(0, 0, 4)
	return p


# --- Consola de MERA ---

func _consola() -> void:
	Ruinas.consola(_punto(lugares["consola"], "tocar.Hablar_MERA", _hablar))


func _hablar(j) -> String:
	var a := misiones.actual()
	match a.get("id", ""):
		"mera", "memoria":
			registrar(a["id"])
		"baliza":
			var faltan := []
			for id in BALIZA:
				var n: int = BALIZA[id] - j.inventario.contar(id)
				if n > 0:
					faltan.append([n, id])
			if not faltan.is_empty():
				dialogo.emit([["MERA", func(): return Texto.de("historia.falta_baliza", ", ".join(PackedStringArray(faltan.map(func(f): return "%d %s" % [f[0], Objetos.en_frase(f[1])]))))]])
			else:
				for id in BALIZA:
					j.inventario.quitar(id, BALIZA[id])
				registrar("baliza")
		"":
			dialogo.emit([["MERA", "historia.charla_mera"]])
		_:
			dialogo.emit([["MERA", func(): return Texto.de("historia.lo_siguiente", Texto.seguido(Texto.de("objetivo." + a["id"])))]])
	return ""


# --- La ruina ---

func _ruina(centro: Vector3) -> void:
	for i in 6:  # columnas rotas alrededor
		var a := i * TAU / 6.0
		var col := _punto_vacio(_suelo(centro + Vector3(cos(a) * 8.0, 0, sin(a) * 8.0)))
		Ruinas.columna(col, 2.0 + (i % 3) * 1.4, i * 10)
	var losa := _punto(_suelo(centro + Vector3(0, 0, 3.0)), "tocar.inscripción", func(_j):
		misiones.evento("inscripcion")
		dialogo.emit([Misiones.datos()["inscripcion"]])
		return "")
	Ruinas.losa(losa)
	var x := -3.5
	for nombre in ["Raíz", "Ola", "Sol"]:
		var p := _punto(_suelo(centro + Vector3(x, 0, -2.0)), "tocar.piedra_" + nombre, _tocar.bind(nombre))
		_luces[nombre] = Ruinas.monolito(p, nombre, COLORES[nombre])
		x += 3.5


func _tocar(_j, nombre: String) -> String:
	if misiones.hechos.has("ruina"):
		return Texto.de("historia.ruina_despierta")
	if nombre != ORDEN[pulsadas.size()]:
		pulsadas.clear()
		_encender()
		return Texto.de("historia.piedras_mal")
	pulsadas.append(nombre)
	_encender()
	if pulsadas.size() == ORDEN.size():
		registrar("ruina")
		return Texto.de("historia.ruina_bien")
	return Texto.de("historia.piedra_enciende", Texto.de("signo." + nombre))


func _encender() -> void:
	for n in _luces:
		(_luces[n].material_override as StandardMaterial3D).emission_energy_multiplier = 3.0 if n in pulsadas else 0.4


func restaurar_piedras(lista: Array) -> void:
	pulsadas = lista
	_encender()
	_pintar_nodo()


# --- Diarios ---

func _diario(id: String, pos: Vector3) -> void:
	Ruinas.campamento(_punto_vacio(pos), id.hash() % 7)
	var p := _punto(pos, "tocar.diario", func(_j):
		if misiones.hechos.has(id):
			dialogo.emit([Misiones.datos()["diarios"][id]])
		else:
			registrar(id)
		return "")
	Ruinas.diario(p)


# --- Piezas ---

func _punto_vacio(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = pos
	return n


func _punto(pos: Vector3, rotulo: String, accion: Callable) -> Node3D:
	var n := Punto.new()
	n.rotulo = rotulo
	n.accion = accion
	add_child(n)
	n.position = pos
	return n


func _caja(padre: Node3D, tam: Vector3, pos: Vector3, color: Color, brillo := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = tam
	m.mesh = caja
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if brillo > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = brillo
	m.material_override = mat
	m.position = pos
	padre.add_child(m)
	return m
