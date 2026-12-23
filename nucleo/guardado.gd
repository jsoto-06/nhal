extends RefCounted
# Guardar y cargar la partida. Se guarda solo lo que has cambiado: el resto del mundo sale de la semilla.
# Se escribe primero en un archivo aparte y la partida anterior se conserva, por si algo falla a medias.
# shortcut: una sola partida, con mundo y personaje juntos; separarlos y añadir ranuras cuando llegue el multijugador.

const Cofre := preload("res://entidades/cofre.gd")
const Estacion := preload("res://entidades/estacion.gd")
const Cama := preload("res://entidades/cama.gd")
const Suelto := preload("res://entidades/objeto_suelto.gd")
const VERSION := 1
const DE_MUNDO := ["retirados", "golpes", "intensidad_lluvia", "lluvia_objetivo", "clima_automatico", "_plazo_clima"]
const DE_CUERPO := ["salud", "hambre", "sed", "calor", "sueno", "males", "causa"]
const DE_JUGADOR := ["seleccion", "conocidas", "aguante", "cansado", "mojado", "material_actual", "pieza_actual"]

static var ruta := "user://partida.sav"   # las pruebas usan otra, para no tocar la tuya


static func existe() -> bool:
	return not leer().is_empty()


# La partida guardada, o {} si no hay ninguna que se pueda leer.
static func leer() -> Dictionary:
	for r in [ruta, ruta + ".anterior"]:
		var f := FileAccess.open(r, FileAccess.READ)
		if f == null:
			continue
		var d = f.get_var()  # sin objetos: un archivo tocado no puede ejecutar nada
		if d is Dictionary and d.get("version", 0) == VERSION:
			return d
	return {}


static func borrar() -> void:
	for r in [ruta, ruta + ".anterior", ruta + ".nuevo"]:
		if FileAccess.file_exists(r):
			DirAccess.remove_absolute(r)


static func guardar(mundo, jugador) -> bool:
	var f := FileAccess.open(ruta + ".nuevo", FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(_recoger(mundo, jugador))
	var bien := f.get_error() == OK
	f.close()
	if not bien:
		return false
	if FileAccess.file_exists(ruta):
		DirAccess.rename_absolute(ruta, ruta + ".anterior")
	return DirAccess.rename_absolute(ruta + ".nuevo", ruta) == OK


static func _recoger(mundo, jugador) -> Dictionary:
	var cosas := []
	for n in mundo.get_children():
		if n.is_queued_for_deletion() or n == mundo.cofre_inicial:
			continue
		var c := {"pos": n.position if n is Node3D else Vector3.ZERO, "giro": n.rotation.y if n is Node3D else 0.0}
		match n.get_script():
			Cofre:
				c.merge({"que": "cofre", "casillas": n.inventario.casillas, "tumba": n.tumba})
			Estacion:
				c.merge({"que": n.tipo})
			Cama:
				c.merge({"que": "cama", "mia": n == jugador.cama})
			Suelto:
				c.merge({"que": "suelto", "id": n.id, "n": n.n, "desgaste": n.desgaste})
			_:
				continue
		cosas.append(c)
	for l in mundo.fauna.lanzas:  # una lanza en el aire se guarda como caída
		if l["desgaste"] > 0:
			cosas.append({"que": "suelto", "pos": l["nodo"].position, "giro": 0.0, "id": l["id"], "n": 1, "desgaste": l["desgaste"]})

	var animales := []
	for a in mundo.fauna.animales:
		if a.domado:
			animales.append({"especie": a.especie, "macho": a.macho, "pos": a.global_position, "vida": a.vida,
				"sigue": a.sigue, "casillas": a.inventario.casillas, "clave": a.get_meta("clave", "")})

	var puertas := []
	for k in mundo.edificio.nodos:
		for p in mundo.edificio.nodos[k].get_children():
			if p.has_method("usar") and p.abierta:
				puertas.append(k)

	var d := {
		"version": VERSION, "semilla": mundo.terreno.semilla, "hora": Reloj.hora, "cosas": cosas, "animales": animales, "salvajes": mundo.fauna.salvajes(),
		"cofre_inicial": mundo.cofre_inicial.inventario.casillas, "piezas": mundo.edificio.logica.piezas, "puertas": puertas, "terreno": mundo.terreno.cambios,
		"guardian_vencido": mundo.fauna.guardian_vencido, "ahogado_vencido": mundo.fauna.ahogado_vencido, "gorm_vencido": mundo.fauna.gorm_vencido, "espejismo_vencido": mundo.fauna.espejismo_vencido,
		"hiemal_vencido": mundo.fauna.hiemal_vencido, "coro_vencido": mundo.fauna.coro_vencido, "eleccion": mundo.historia.eleccion,
		"historia": {"hechos": mundo.historia.misiones.hechos, "paso": mundo.historia.misiones.paso,
			"cumplidas": mundo.historia.misiones.cumplidas, "pulsadas": mundo.historia.pulsadas},
		"mundo": {}, "cuerpo": {}, "explorado": mundo.explorado, "marcas": mundo.marcas, "visitantes": mundo.visitantes, "jugador": {"pos": jugador.global_position, "mira": jugador.mirada(), "casillas": jugador.inventario.casillas, "equipo": jugador.equipo.casillas},
	}
	for c in DE_MUNDO:
		d["mundo"][c] = mundo.get(c)
	if is_instance_valid(jugador.cama) and jugador.cama.get_parent() != mundo:  # una cama grande: es una pieza de la obra
		d["cama_grande"] = mundo.edificio.nodos.find_key(jugador.cama.get_parent())
	for c in DE_CUERPO:
		d["cuerpo"][c] = jugador.cuerpo.get(c)
	for c in DE_JUGADOR:
		d["jugador"][c] = jugador.get(c)
	return d


# Lo del mundo. Va antes de generar los trozos, para que lo ya talado no reaparezca.
static func aplicar_mundo(d: Dictionary, mundo) -> void:
	Reloj.hora = d["hora"]
	for c in DE_MUNDO:
		mundo.set(c, d["mundo"][c])
	mundo.terreno.cambios = d.get("terreno", {})  # lo picado; las partidas de antes no lo traen
	mundo._restos.seguir_suelo()
	mundo.edificio.restaurar(d["piezas"], d["puertas"])
	mundo.explorado = d.get("explorado", PackedByteArray())  # las partidas de antes del mapa no lo traen
	mundo.marcas = d.get("marcas", []).filter(func(m): return m is Dictionary and m.has_all(["x", "z", "tipo", "nombre"]))
	mundo.visitantes = d.get("visitantes", {})
	mundo.cofre_inicial.inventario.casillas = d["cofre_inicial"]
	var h: Dictionary = d["historia"]
	var m = mundo.historia.misiones
	m.hechos = h["hechos"]
	m.paso = h["paso"]
	m.cumplidas = h["cumplidas"]
	mundo.historia.restaurar_piedras(h["pulsadas"])
	if d["guardian_vencido"]:
		mundo.fauna.guardian_vencido = true
		mundo.fauna.retirar(mundo.fauna.guardian)
	if d.get("ahogado_vencido", false):  # las partidas de antes del pantano no lo traen
		mundo.fauna.ahogado_vencido = true
		mundo.fauna.retirar(mundo.fauna.ahogado)
	if d.get("gorm_vencido", false):
		mundo.fauna.gorm_vencido = true
		mundo.fauna.retirar(mundo.fauna.gorm)
	if d.get("espejismo_vencido", false):
		mundo.fauna.espejismo_vencido = true
		mundo.fauna.retirar(mundo.fauna.espejismo)
	if d.get("hiemal_vencido", false):
		mundo.fauna.hiemal_vencido = true
		mundo.fauna.retirar(mundo.fauna.hiemal)
	if d.get("coro_vencido", false):
		mundo.fauna.coro_vencido = true
		mundo.fauna.retirar(mundo.fauna.coro)
	mundo.historia.eleccion = d.get("eleccion", "")


# El jugador, lo que dejaste puesto y tus animales.
static func aplicar_jugador(d: Dictionary, mundo, jugador) -> void:
	var j: Dictionary = d["jugador"]
	for c in DE_JUGADOR:
		jugador.set(c, j[c])
	for c in DE_CUERPO:
		jugador.cuerpo.set(c, d["cuerpo"][c])
	jugador.inventario.casillas = j["casillas"]
	for i in jugador.HUECOS.size():
		var e: Array = j.get("equipo", [])
		jugador.equipo.casillas[i] = e[i] if i < e.size() and jugador.equipo.admite(e[i], i) else null
	if not j.has("equipo"):
		jugador.ponerse_lo_que_lleve()
	jugador.inventario.cambiado.emit()
	jugador.global_position = j["pos"]
	jugador.mirar(j["mira"].x, j["mira"].y)
	for c in d["cosas"]:
		var nodo: Node3D
		match c["que"]:
			"suelto":
				nodo = mundo.tirar(c["id"], c["n"], c["pos"], c["desgaste"])
			"cofre":
				nodo = Cofre.new()
				nodo.tumba = c.get("tumba", false)
				nodo.inventario.casillas = c["casillas"]
				mundo.add_child(nodo)
			"cama":
				nodo = Cama.new()
				mundo.add_child(nodo)
				if c["mia"]:
					jugador.cama = nodo
			_:
				nodo = Estacion.new()
				nodo.iniciar(c["que"])
				mundo.add_child(nodo)
		nodo.position = c["pos"]
		nodo.rotation.y = c["giro"]
	var obra = mundo.edificio.nodos.get(d.get("cama_grande"))
	if obra:
		for n in obra.get_children():
			if n is Cama:
				jugador.cama = n
	mundo.fauna.poner_dormidos(d.get("salvajes", []))  # las partidas de antes no los traen: nacen otros
	for a in d["animales"]:
		var animal = mundo.fauna.crear(a["especie"], a["pos"], a["macho"])
		animal.global_position = a["pos"]
		animal.vida = a["vida"]
		animal.domesticar()
		animal.sigue = a["sigue"]
		animal.inventario.casillas = a["casillas"]
		animal.set_meta("clave", a.get("clave", ""))
