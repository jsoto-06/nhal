extends Node
# La partida en red local: un anfitrión y hasta tres invitados. El anfitrión decide: el invitado pide (recoger,
# construir...) y recibe lo que ha conseguido; los cambios del mundo se le mandan cinco veces por segundo.
# La historia la lleva el anfitrión y el final lo elige él.
# shortcut: abrir las alforjas del trotón y arrojar lanzas todavía no se comparten. Mientras un invitado no
# está, sus animales obedecen al anfitrión. Su cama y lo que ha explorado en el mapa no se recuerdan.

signal bienvenido(semilla: int, hora: float, lluvia: float, donde: Vector3)
signal fallo(motivo: String)

const Texto := preload("res://nucleo/texto.gd")
const Guardado := preload("res://nucleo/guardado.gd")
const Avatar := preload("res://entidades/avatar.gd")
const Inventario := preload("res://sistemas/inventario.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Construccion := preload("res://sistemas/construccion.gd")
const Cofre := preload("res://entidades/cofre.gd")
const Estacion := preload("res://entidades/estacion.gd")
const Cama := preload("res://entidades/cama.gd")
const Suelto := preload("res://entidades/objeto_suelto.gd")
const Puerta := preload("res://entidades/puerta.gd")
const Jugador := preload("res://entidades/jugador.gd")
const Visitante := preload("res://entidades/visitante.gd")
const Picar := preload("res://sistemas/picar.gd")
const Punto := preload("res://entidades/punto_historia.gd")
const JEFES := ["guardian", "ahogado", "gorm", "espejismo", "hiemal", "coro"]
const PUERTO := 24500
const MAX_INVITADOS := 3
const VERSION := 18          # los dos juegos tienen que ser el mismo
const CADA := 0.05
const ESPERA := 8.0
const COLORES := [Color("3f8f86"), Color("c8603a"), Color("7a5ac0"), Color("b0a030")]

var mundo: Node3D:
	set(m):
		mundo = m
		if m and not m.removido.is_connected(contar_suelo):
			m.removido.connect(contar_suelo)
var jugador: Node3D
var avatares := {}          # id de red -> avatar
var _estados := {}          # en el anfitrión: id -> [posición, giro, agachado, en la mano, golpes dados]
var _reloj := 0.0
var _plazo := 0.0           # lo que queda para rendirse al conectar
var pendiente := false      # invitado: hay una petición sin contestar (así nada se paga dos veces)
var _listos := {}           # anfitrión: id -> true cuando ya ha cargado el mundo
var _mochilas := {}         # anfitrión: lo que lleva cada invitado, para no perderlo si se va
var _personas := {}         # anfitrión: su salud, su hambre... y las recetas que conoce
var _claves := {}           # anfitrión: id -> quién es, para reconocerle otro día
var _idiomas := {}          # anfitrión: id -> en qué idioma juega, para hablarle en el suyo
var _devuelto := false      # invitado: ya me han dado lo mío (hasta entonces no se manda nada, para no borrarlo)
var _reloj_mochila := 0.0
var _cosas := {}            # invitado: id en el anfitrión -> nodo
var _retirados := {}        # anfitrión: lo ya contado a los invitados
var _visto := {}            # anfitrión: resumen de lo último que se mandó
var _reloj_mundo := 0.0
var _reloj_vida := 0.0
const VER_ANIMALES := 256.0  # hasta dónde los ve un invitado: lo mismo que alcanza su vista
const MAX_ANIMALES := 40     # los más cercanos; más no caben en un envío ligero
var _reloj_animales := 0.0
var _animales := {}         # invitado: id en el anfitrión -> copia del animal
var _cofre = null           # invitado: el cofre que tiene abierto
var _cofre_red := -1
var _cofre_visto := 0


func _ready() -> void:
	name = "Red"
	process_mode = Node.PROCESS_MODE_ALWAYS  # la red sigue aunque alguien esté en pausa
	multiplayer.peer_disconnected.connect(_se_fue)
	multiplayer.connected_to_server.connect(func(): _hola.rpc_id(1, VERSION, mi_clave()); _mi_idioma.rpc_id(1, Ajustes.idioma))
	multiplayer.connection_failed.connect(_rendirse.bind("red.sin_conexion"))
	multiplayer.server_disconnected.connect(func(): _rendirse("red.no_admite" if _plazo > 0.0 else "red.cerrada"))


func _notification(que: int) -> void:
	if que == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and activa() and not multiplayer.is_server() \
			and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_mi_idioma.rpc_id(1, Ajustes.idioma)


@rpc("any_peer", "call_remote", "reliable")
func _mi_idioma(idioma: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if es_anfitrion() and _claves.has(id) and Ajustes.IDIOMAS.any(func(i): return i[0] == idioma):
		_idiomas[id] = idioma


func activa() -> bool:
	return multiplayer.multiplayer_peer is ENetMultiplayerPeer


func es_anfitrion() -> bool:
	return activa() and multiplayer.is_server()


func crear(solo_este_ordenador := false) -> bool:
	var par := ENetMultiplayerPeer.new()
	if solo_este_ordenador:
		par.set_bind_ip("127.0.0.1")
	if par.create_server(PUERTO, MAX_INVITADOS) != OK:
		return false
	multiplayer.multiplayer_peer = par
	return true


func unirse(direccion: String) -> bool:
	cerrar()
	var par := ENetMultiplayerPeer.new()
	if direccion.is_empty() or par.create_client(direccion, PUERTO) != OK:
		return false
	multiplayer.multiplayer_peer = par
	_plazo = ESPERA
	return true


func cerrar() -> void:
	if activa():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for id in avatares:
		avatares[id].queue_free()
	avatares.clear()
	_estados.clear()
	_listos.clear()
	_mochilas.clear()
	_personas.clear()
	_claves.clear()
	_idiomas.clear()
	_devuelto = false
	_cosas.clear()
	_retirados.clear()
	_visto.clear()
	_animales.clear()
	_cofre = null
	pendiente = false
	if mundo != null:
		mundo.invitados.clear()
	_plazo = 0.0


# Las direcciones por las que pueden entrar los demás: la de la red de casa y la de Tailscale (para jugar por internet).
static func direcciones() -> PackedStringArray:
	var lista := PackedStringArray()
	for d in IP.get_local_addresses():
		if sirve(d):
			lista.append(d)
	return lista


static func sirve(direccion: String) -> bool:
	var p := direccion.split(".")
	if p.size() != 4:
		return false
	return p[0] == "10" or p[0] == "192" and p[1] == "168" or p[0] == "172" and int(p[1]) >= 16 and int(p[1]) <= 31 \
			or p[0] == "100" and int(p[1]) >= 64 and int(p[1]) <= 127  # Tailscale


func _rendirse(motivo: String) -> void:
	cerrar()
	fallo.emit(motivo)


func _se_fue(id: int) -> void:
	_soltar_cofres(id)
	apuntar_visitas()
	_mochilas.erase(id)
	_personas.erase(id)
	_claves.erase(id)
	_idiomas.erase(id)
	if es_anfitrion() and mundo != null:
		for a in mundo.fauna.animales:
			if a.domado and a.dueno == id:
				a.dueno = 1
				a.ordenar(false)
	_estados.erase(id)
	_listos.erase(id)
	_quitar_avatar(id)


@rpc("any_peer", "call_remote", "reliable")
func _hola(version: int, clave := "") -> void:
	if not es_anfitrion() or mundo == null or jugador == null:
		return
	var id := multiplayer.get_remote_sender_id()
	if version != VERSION or clave.is_empty() or clave.length() > 64:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	# Si vuelve antes de que se note que se le cortó la conexión, la de antes se cierra: nadie está dos veces.
	for otro in _claves.keys():
		if otro != id and _claves[otro] == clave:
			_se_fue(otro)
			if otro in multiplayer.get_peers():
				multiplayer.multiplayer_peer.disconnect_peer(otro)
	_claves[id] = clave
	_estados[id] = [jugador.global_position, 0.0, false, "", 0, PackedByteArray()]
	_bienvenida.rpc_id(id, mundo.terreno.semilla, Reloj.hora, mundo.intensidad_lluvia, jugador.global_position)


@rpc("authority", "call_remote", "reliable")
func _bienvenida(semilla: int, hora: float, lluvia: float, donde: Vector3) -> void:
	_plazo = 0.0
	bienvenido.emit(semilla, hora, lluvia, donde)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _estado(pos: Vector3, giro: float, agachado: bool, en_mano: String, golpes: int, ropa: PackedByteArray) -> void:
	var id := multiplayer.get_remote_sender_id()
	# Solo de quien ya ha saludado, y nada de posiciones imposibles.
	if es_anfitrion() and _estados.has(id) and pos.is_finite() and is_finite(giro) and pos.length() < 3000.0 and ropa.size() <= Jugador.HUECOS.size() * 2:
		_estados[id] = [pos, giro, agachado, en_mano, golpes, ropa]


@rpc("authority", "call_remote", "unreliable_ordered")
func _reparto(estados: Dictionary, hora: float, lluvia: float) -> void:
	if mundo == null:
		return
	if absf(Reloj.hora - hora) > 0.05:
		Reloj.hora = hora
	mundo.intensidad_lluvia = lluvia
	mundo.lluvia_objetivo = lluvia
	_colocar(estados)


func _colocar(estados: Dictionary) -> void:
	var yo := multiplayer.get_unique_id()
	for id in estados:
		if id == yo:
			continue
		var e: Array = estados[id]
		if not avatares.has(id):
			var n: int = estados.keys().find(id)
			var a := Avatar.new()
			a.iniciar("jugador.anfitrion" if id == 1 else "jugador.numero_%d" % (n + 1), COLORES[n % COLORES.size()], e[0])
			add_child(a)
			avatares[id] = a
			a.set_meta("quien", id)  # para que sus animales le reconozcan
			if es_anfitrion():
				a.al_golpear = func(dano, desde, quien, mal): _golpe.rpc_id(id, dano, desde, quien, mal)
		avatares[id].destino = e[0]
		avatares[id].giro = e[1]
		avatares[id].agachado = e[2]
		avatares[id].en_mano = e[3]
		avatares[id].ropa = _ropa_de(e[5].slice(0, e[5].size() / 2))  # primero las prendas y luego sus tintes
		avatares[id].tintes = Array(e[5].slice(e[5].size() / 2)).map(func(t): return mini(t, Objetos.TINTES.size() - 1))
		avatares[id].ver_golpes(e[4])
	if es_anfitrion() and mundo != null:
		mundo.invitados = avatares.values()
	for id in avatares.keys():
		if not estados.has(id):
			_quitar_avatar(id)


# La ropa viaja como números del catálogo (los dos juegos tienen el mismo): un byte por prenda.
static func _ropa_en_bytes(puestas: Array) -> PackedByteArray:
	var ids := Objetos.ids()
	return PackedByteArray(puestas.map(func(id): return ids.find(id)))


static func _ropa_de(bytes: PackedByteArray) -> Array:
	var ids := Objetos.ids()
	return Array(bytes).filter(func(n): return n < ids.size() and Objetos.hueco(ids[n]) != "").map(func(n): return ids[n])


func _quitar_avatar(id: int) -> void:
	if avatares.has(id):
		avatares[id].queue_free()
		avatares.erase(id)
	if mundo != null:
		mundo.invitados = avatares.values() if es_anfitrion() else []


# --- El mundo, del anfitrión a los invitados ---

func _mis_cosas() -> Array:
	var lista := []
	for n in mundo.get_children():
		if n.is_queued_for_deletion() or n == mundo.cofre_inicial or not n.get_script() in [Cofre, Estacion, Cama, Suelto]:
			continue
		var c := [n.get_instance_id(), "", n.position, n.rotation.y, "", 0]
		match n.get_script():
			Cofre:
				c[1] = "cofre"
			Estacion:
				c[1] = n.tipo
			Cama:
				c[1] = "cama"
			Suelto:
				c[1] = "suelto"
				c[4] = n.id
				c[5] = n.n
		lista.append(c)
	return lista


func _puertas_abiertas() -> Array:
	var abiertas := []
	for k in mundo.edificio.nodos:
		for p in mundo.edificio.nodos[k].get_children():
			if p is Puerta and p.abierta:
				abiertas.append(k)
	return abiertas


@rpc("any_peer", "call_remote", "reliable")
func _listo() -> void:
	var id := multiplayer.get_remote_sender_id()
	if not es_anfitrion() or mundo == null or not _estados.has(id) or _listos.has(id):
		return
	_listos[id] = true
	_entregar(id)
	if not mundo.terreno.cambios.is_empty():
		_remover.rpc_id(id, mundo.terreno.cambios)
	_retirar.rpc_id(id, mundo.retirados.keys())
	_poner_cosas.rpc_id(id, _mis_cosas())
	_poner_piezas.rpc_id(id, mundo.edificio.logica.piezas, _puertas_abiertas())
	_poner_historia.rpc_id(id, _historia())


func _contar_cambios(delta: float) -> void:
	_reloj_mundo += delta
	_reloj_vida += delta
	if _reloj_mundo < 0.2:
		return
	_reloj_mundo = 0.0
	var nuevos := []
	for k in mundo.retirados:
		if not _retirados.has(k):
			_retirados[k] = true
			nuevos.append(k)
	var cosas := _mis_cosas()
	var piezas: Dictionary = mundo.edificio.logica.piezas
	var forma := [_puertas_abiertas()]
	for k in piezas:
		forma.append_array([k, piezas[k]["material"], piezas[k]["tipo"], piezas[k].get("giro", 0)])
	# El desgaste cambia sin parar: se manda como mucho cada 5 segundos.
	var obra: bool = forma.hash() != _visto.get("forma") or (_reloj_vida >= 5.0 and piezas.hash() != _visto.get("vida"))
	var hay_cosas: bool = cosas.hash() != _visto.get("cosas")
	var historia := _historia()
	var hay_historia: bool = historia.hash() != _visto.get("historia")
	for id in _listos:
		if hay_historia:
			_poner_historia.rpc_id(id, historia)
		if not nuevos.is_empty():
			_retirar.rpc_id(id, nuevos)
		if hay_cosas:
			_poner_cosas.rpc_id(id, cosas)
		if obra:
			_poner_piezas.rpc_id(id, piezas, forma[0])
	_visto["cosas"] = cosas.hash()
	_visto["historia"] = historia.hash()
	if obra:
		_reloj_vida = 0.0
		_visto["forma"] = forma.hash()
		_visto["vida"] = piezas.hash()


# El anfitrión ha cambiado el suelo: lo ven todos.
func contar_suelo(parte: Dictionary) -> void:
	if es_anfitrion():
		for id in _listos:
			_remover.rpc_id(id, parte)


@rpc("authority", "call_remote", "reliable")
func _remover(parte: Dictionary) -> void:
	if mundo != null:
		mundo.remover(parte)


@rpc("authority", "call_remote", "reliable")
func _retirar(claves: Array) -> void:
	if mundo == null:
		return
	for k in claves:
		mundo._retirar(k)


@rpc("authority", "call_remote", "reliable")
func _poner_cosas(lista: Array) -> void:
	if mundo == null:
		return
	var quedan := {}
	for c in lista:
		var n = _cosas.get(c[0])
		if n == null:
			match c[1]:
				"cofre":
					n = Cofre.new()
				"cama":
					n = Cama.new()
				"suelto":
					n = Suelto.new()
					n.iniciar(c[4], c[5])
				_:
					n = Estacion.new()
					n.iniciar(c[1])
			n.set_meta("red", c[0])
			mundo.add_child(n)
		n.position = c[2]
		n.rotation.y = c[3]
		if c[1] == "suelto" and n.n != c[5]:
			n.n = c[5]
		quedan[c[0]] = n
	for id in _cosas:
		if not quedan.has(id):
			_cosas[id].remove_from_group("interactuables")
			_cosas[id].remove_from_group("estaciones")
			_cosas[id].queue_free()
	_cosas = quedan


@rpc("authority", "call_remote", "reliable")
func _poner_piezas(piezas: Dictionary, abiertas: Array) -> void:
	if mundo == null:
		return
	var e = mundo.edificio
	var mias: Dictionary = e.logica.piezas
	var caidas := []
	for k in mias.keys():
		if not piezas.has(k):
			caidas.append({"key": k, "material": mias[k]["material"]})
			mias.erase(k)
	e.derrumbar(caidas)
	for k in piezas:
		var vieja = mias.get(k)
		mias[k] = piezas[k]
		if vieja == null or vieja["material"] != piezas[k]["material"] or vieja["tipo"] != piezas[k]["tipo"] or vieja.get("giro", 0) != piezas[k].get("giro", 0):
			e._crear(k)
		elif vieja["hp"] != piezas[k]["hp"]:
			e._pintar(k)
	e.logica.relajar()
	for k in e.nodos:
		for p in e.nodos[k].get_children():
			if p is Puerta and p.abierta != (k in abiertas):
				p.usar()


# --- La historia ---

func _historia() -> Array:
	var h = mundo.historia
	return [h.misiones.hechos, h.misiones.paso, h.misiones.cumplidas, h.pulsadas, h.eleccion,
		JEFES.map(func(e): return mundo.fauna.get(e + "_vencido"))]


@rpc("authority", "call_remote", "reliable")
func _poner_historia(d: Array) -> void:
	if mundo == null:
		return
	var h = mundo.historia
	h.misiones.hechos = d[0]
	h.misiones.paso = d[1]
	h.misiones.cumplidas = d[2]
	h.eleccion = d[4]
	h.restaurar_piedras(d[3])
	for i in JEFES.size():
		if d[5][i] and not mundo.fauna.get(JEFES[i] + "_vencido"):
			mundo.fauna.set(JEFES[i] + "_vencido", true)
			var jefe = mundo.fauna.get(JEFES[i])
			if is_instance_valid(jefe):
				mundo.fauna.retirar(jefe)


# En el anfitrión: cada diálogo de la historia lo leen todos, cada uno en su idioma.
func contar_dialogo(lineas: Array) -> void:
	for id in _listos:
		_dialogo.rpc_id(id, Texto.en(_idiomas.get(id, ""), func(): return lineas.map(func(l): return [l[0], l[1].call() if l[1] is Callable else l[1]])))


@rpc("authority", "call_remote", "reliable")
func _dialogo(lineas: Array) -> void:
	if mundo != null:
		mundo.historia.dialogo.emit(lineas)


# Lo que le pasa al invitado por hablar o tocar algo: calor, agua, curarse o viajar.
@rpc("authority", "call_remote", "reliable")
func _efectos(cambios: Dictionary) -> void:
	if jugador == null:
		return
	for k in ["calor", "sed"]:
		if cambios.has(k):
			jugador.cuerpo.set(k, cambios[k])
	if cambios.has("curar"):
		jugador.cuerpo.males.clear()
	if cambios.has("ir"):
		mundo.generar_sincrono(cambios["ir"], 1)
		jugador.global_position = cambios["ir"]
		jugador.velocity = Vector3.ZERO


func _examinar(id: int, indice: int) -> Array:  # devuelve [mensaje, lo que paga]
	var h = mundo.historia
	if indice < 0 or indice >= h.get_child_count():
		return ["", []]
	var punto = h.get_child(indice)
	if punto.get_script() != Punto or punto.global_position.distance_to(_estados[id][0]) > 8.0:
		return ["", []]
	var v := Visitante.new(id, _mochilas.get(id, []), _estados[id][0])
	var antes := _totales(v.inventario)
	var msg: String = punto.examinar(v)
	var cobrar := []
	var despues := _totales(v.inventario)
	for k in antes:
		if antes[k] > despues.get(k, 0):
			cobrar.append([k, antes[k] - despues.get(k, 0)])
	var cambios := {}
	for k in ["calor", "sed"]:
		if v.cuerpo[k] >= 0.0:
			cambios[k] = v.cuerpo[k]
	if v.cuerpo["males"].is_empty():
		cambios["curar"] = true
	if v.global_position != _estados[id][0]:
		cambios["ir"] = v.global_position
		_estados[id][0] = v.global_position
	if not cambios.is_empty():
		_efectos.rpc_id(id, cambios)
	return [msg, cobrar]


static func _totales(inv) -> Dictionary:
	var t := {}
	for c in inv.casillas:
		if c != null:
			t[c["id"]] = t.get(c["id"], 0) + c["n"]
	return t


# --- Los animales ---

func _contar_animales(delta: float) -> void:
	_reloj_animales += delta
	if _reloj_animales < 0.1:
		return
	_reloj_animales = 0.0
	var jefes := []
	for e in JEFES:
		var a = mundo.fauna.get(e)
		if is_instance_valid(a) and not a.is_queued_for_deletion() and (a.despertado or not mundo.fauna.get(e + "_vencido")):
			jefes.append([e, a.get_instance_id(), a.global_position, a.rotation.y, a.vida, a.caparazon, a.estado, a.visible, a.extra(), a.despertado])
	for id in _listos:
		_poner_jefes.rpc_id(id, jefes)
		var lista := []
		var suyo: Vector3 = _estados[id][0]
		var cerca: Array = mundo.fauna.animales.filter(func(a): return not a.has_method("texto_barra") and a.global_position.distance_to(suyo) < VER_ANIMALES)
		cerca.sort_custom(func(a, b): return a.global_position.distance_squared_to(suyo) < b.global_position.distance_squared_to(suyo))
		for a in cerca.slice(0, MAX_ANIMALES):
			lista.append([a.get_instance_id(), a.especie, a.macho, a.global_position, a.rotation.y, a.vida, a.estado, a.visible, a.dueno if a.domado else 0, a.confianza if a.sigue else -a.confianza])
		var junto := empacar_animales(lista)
		_poner_animales.rpc_id(id, junto[0], junto[1])


# Los animales, bien apretados: 26 bytes cada uno. Tienen que caber todos en un solo envío (1392 bytes); si se parte, por internet se pierde.
# Posiciones con 2 cm de precisión y vida con una décima. Los textos (especies y estados) van aparte, una vez cada uno.
static func empacar_animales(lista: Array) -> Array:
	var textos := PackedStringArray()
	var b := StreamPeerBuffer.new()
	for d in lista:
		var n := []
		for t in [d[1], d[6]]:
			if not t in textos:
				textos.append(t)
			n.append(textos.find(t))
		b.put_64(d[0])
		b.put_u8(n[0])
		b.put_u8(int(d[2]) + 2 * int(d[7]))
		for v in [d[3].x, d[3].y + 100.0, d[3].z]:
			b.put_u16(clampi(roundi(v * 50.0), 0, 65535))
		b.put_u16(roundi(fposmod(d[4], TAU) / TAU * 65535.0))
		b.put_u16(clampi(ceili(d[5] * 10.0), 0, 65535))
		b.put_u8(n[1])
		b.put_32(d[8])
		b.put_8(clampi(d[9], -127, 127))
	return [textos, b.data_array]


static func desempacar_animales(textos: PackedStringArray, datos: PackedByteArray) -> Array:
	var b := StreamPeerBuffer.new()
	b.data_array = datos
	var lista := []
	while b.get_available_bytes() >= 26:
		var id := b.get_64()
		var especie := b.get_u8()
		var marcas := b.get_u8()
		var pos := Vector3(b.get_u16(), b.get_u16(), b.get_u16()) / 50.0 - Vector3(0.0, 100.0, 0.0)
		var giro := b.get_u16() / 65535.0 * TAU
		var vida := b.get_u16() / 10.0
		var estado := b.get_u8()
		var dueno := b.get_32()
		var confianza := b.get_8()
		if maxi(especie, estado) < textos.size():
			lista.append([id, textos[especie], marcas & 1 == 1, pos, giro, vida, textos[estado], marcas & 2 == 2, dueno, confianza])
	return lista


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _poner_jefes(lista: Array) -> void:
	if mundo == null:
		return
	for e in JEFES:  # los que Superdios despertó y han vuelto a caer
		var viejo = mundo.fauna.get(e)
		if is_instance_valid(viejo) and viejo.despertado and not lista.any(func(d): return d[0] == e):
			mundo.fauna.retirar(viejo)
	for d in lista:
		if d[9]:
			mundo.fauna.revivir(d[0])
			mundo.fauna.get(d[0]).marioneta = true
		var a = mundo.fauna.get(d[0])
		if not is_instance_valid(a):
			continue
		a.set_meta("red", d[1])
		a.destino = d[2]
		a.giro = d[3]
		a.vida = d[4]
		a.caparazon = d[5]
		a.estado = d[6]
		a.visible = d[7]
		a.poner_extra(d[8])


@rpc("authority", "call_remote", "unreliable_ordered")
func _poner_animales(textos: PackedStringArray, datos: PackedByteArray) -> void:
	if mundo == null:
		return
	var lista := desempacar_animales(textos, datos)
	var quedan := {}
	for d in lista:
		var a = _animales.get(d[0])
		if a == null:
			a = mundo.fauna.crear(d[1], d[3], d[2])
			a.marioneta = true
			a.set_meta("red", d[0])
			a.global_position = d[3]
		a.destino = d[3]
		a.giro = d[4]
		a.vida = d[5]
		a.estado = d[6]
		a.visible = d[7]
		a.domado = d[8] != 0
		a.dueno = d[8]
		a.confianza = absi(d[9])
		a.sigue = d[9] >= 0
		quedan[d[0]] = a
	for id in _animales:
		if not quedan.has(id) and is_instance_valid(_animales[id]):
			mundo.fauna.retirar(_animales[id])
	_animales = quedan


@rpc("authority", "call_remote", "reliable")
func _golpe(dano: float, desde: Vector3, quien: String, mal: String) -> void:
	if jugador != null and not get_tree().paused:
		jugador.recibir_golpe(dano, desde, quien, mal)


@rpc("authority", "call_remote", "reliable")
func _aviso(msg: String) -> void:
	if jugador != null:
		jugador.mensaje.emit(msg)


# --- Los cofres: solo uno cada vez ---

func _nodo_cofre(red: int):
	if red == -1:
		return mundo.cofre_inicial
	for n in mundo.get_children():
		if n.get_instance_id() == red and n.get_script() == Cofre:
			return n
	return null


# Lo que llega de otro ordenador se copia casilla a casilla, solo si tiene sentido.
static func _casillas_validas(lista: Array) -> Array:
	var limpias := []
	for c in lista:
		var limpia = null
		if c is Dictionary and c.get("id") is String and c.get("n") is int and c["n"] > 0 and c["n"] < 1000 and Objetos.existe(c["id"]):
			limpia = {"id": c["id"], "n": c["n"]}
			if c.get("d") is int:
				limpia["d"] = c["d"]
		limpias.append(limpia)
	return limpias


@rpc("authority", "call_remote", "reliable")
func _abrir(red: int, casillas: Array) -> void:
	pendiente = false
	if mundo == null or jugador == null:
		return
	var nodo = mundo.cofre_inicial if red == -1 else _cosas.get(red)
	if nodo == null:
		return
	nodo.inventario.casillas = casillas
	_cofre = nodo
	_cofre_red = red
	_cofre_visto = casillas.hash()
	jugador.abrir_cofre.emit(nodo)


func _vigilar_cofre() -> void:
	if _cofre == null or jugador == null:
		return
	var casillas: Array = _cofre.inventario.casillas
	if casillas.hash() != _cofre_visto:
		_cofre_visto = casillas.hash()
		_guardar_cofre.rpc_id(1, _cofre_red, casillas)
	if jugador.cofre_abierto != _cofre:
		_cofre = null
		_cerrar_cofre.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _guardar_cofre(red: int, casillas: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not es_anfitrion() or mundo == null:
		return
	var nodo = _nodo_cofre(red)
	if nodo != null and nodo.get_meta("usa", 0) == id and casillas.size() == nodo.inventario.casillas.size():
		nodo.inventario.casillas = _casillas_validas(casillas)


@rpc("any_peer", "call_remote", "reliable")
func _cerrar_cofre() -> void:
	if es_anfitrion():
		_soltar_cofres(multiplayer.get_remote_sender_id())


func _soltar_cofres(id: int) -> void:
	if mundo == null:
		return
	for n in mundo.get_children():
		if n.get_script() == Cofre and n.get_meta("usa", 0) == id:
			n.remove_meta("usa")


# --- Lo que pide un invitado ---

# Devuelve false si todavía no ha contestado a lo anterior. Tirar no espera respuesta.
func pedir(accion: String, datos: Array) -> bool:
	if not accion in ["tirar", "golpear"]:  # no dan nada a cambio
		if pendiente:
			return false
		pendiente = true
	_pedir.rpc_id(1, accion, datos)
	return true


static func _son(datos: Array, tipos: Array) -> bool:
	if datos.size() != tipos.size():
		return false
	for i in tipos.size():
		if typeof(datos[i]) != tipos[i]:
			return false
	return true


@rpc("any_peer", "call_remote", "reliable")
func _pedir(accion: String, datos: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if es_anfitrion() and mundo != null and _listos.has(id):
		Texto.en(_idiomas.get(id, ""), _atender.bind(id, accion, datos))


func _atender(id: int, accion: String, datos: Array) -> void:
	var e = mundo.edificio
	var items := []      # lo que gana
	var msg := ""
	var cobrar := []     # [[objeto, cantidad]] que paga
	match accion:
		"recolectar":
			if _son(datos, [TYPE_VECTOR3I, TYPE_INT, TYPE_FLOAT, TYPE_INT, TYPE_INT]) and datos[1] >= 0 and datos[1] <= 14 and is_finite(datos[2]):
				var inv := Inventario.new(20)
				msg = mundo.interactuar({"clave": datos[0], "tipo": datos[1], "esc": clampf(datos[2], 0.2, 3.0)}, inv,
					{"talar": clampi(datos[3], 0, 10), "picar": clampi(datos[4], 0, 10)})
				items = inv.casillas
		"coger":
			if _son(datos, [TYPE_INT]):
				for n in mundo.get_children():
					if n.get_instance_id() == datos[0] and n.get_script() == Suelto and not n.is_queued_for_deletion():
						var inv := Inventario.new(20)
						msg = n.recoger(inv)
						items = inv.casillas
		"tirar":
			if _son(datos, [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_VECTOR3]) and Objetos.existe(datos[0]) and datos[1] > 0 and datos[1] < 1000 and datos[3].is_finite():
				mundo.tirar(datos[0], datos[1], datos[3], datos[2])
			return
		"golpear":
			if _son(datos, [TYPE_INT, TYPE_BOOL, TYPE_STRING]) and (datos[2] == "" or Objetos.existe(datos[2])):
				for a in mundo.fauna.animales:
					if a.get_instance_id() == datos[0] and a.global_position.distance_to(_estados[id][0]) < 8.0:
						var arma := Objetos.arma(datos[2])
						msg = a.recibir(arma["dano"] * (2.0 if datos[1] else 1.0), datos[1], arma.get("romper", 1.0))
						break
				if msg != "":
					_aviso.rpc_id(id, msg)
			return
		"tratar", "mandar":
			if _son(datos, [TYPE_INT]) and avatares.has(id):
				for a in mundo.fauna.animales:
					if a.get_instance_id() != datos[0] or a.has_method("texto_barra"):
						continue
					var lejos: float = a.global_position.distance_to(_estados[id][0])
					if accion == "tratar" and lejos < 5.0:
						var hecho: Array = a.ofrecer(avatares[id], id)
						msg = hecho[0]
						if hecho[1] != "":
							cobrar = [[hecho[1], 1]]
					elif accion == "mandar" and lejos < 25.0 and a.domado and a.dueno == id:
						a.ordenar(not a.sigue)
						msg = Texto.de("aviso.te_sigue" if a.sigue else "aviso.espera")
					break
		"examinar":
			if _son(datos, [TYPE_INT]):
				var hecho := _examinar(id, datos[0])
				msg = hecho[0]
				cobrar = hecho[1]
		"abrir":
			if _son(datos, [TYPE_INT]):
				_soltar_cofres(id)
				var nodo = _nodo_cofre(datos[0])
				if nodo != null and not nodo.has_meta("usa") and jugador.cofre_abierto != nodo:
					nodo.set_meta("usa", id)
					_abrir.rpc_id(id, datos[0], nodo.inventario.casillas)
					return
				msg = Texto.de("aviso.en_uso")
		"colocar":
			if _son(datos, [TYPE_STRING, TYPE_VECTOR3, TYPE_FLOAT]) and Objetos.colocable(datos[0]) != "" and datos[1].is_finite() and is_finite(datos[2]):
				var nodo: Node3D = mundo.colocar(Objetos.colocable(datos[0]), datos[1])
				if nodo == null:
					msg = Texto.de("obra.aqui_no")
				else:
					nodo.rotation.y = datos[2]
					if Objetos.colocable(datos[0]) == "hoguera":
						mundo.historia.registrar("hoguera")
					cobrar = [[datos[0], 1]]
					msg = Texto.de("aviso.colocas", Objetos.nombre(datos[0]))
		"construir":
			if _son(datos, [TYPE_STRING, TYPE_VECTOR3, TYPE_VECTOR4I, TYPE_STRING, TYPE_INT]) and datos[0] in Jugador.PIEZAS and Construccion.clase_de(datos[0]) != "objeto" and datos[3] in Construccion.materiales_de(datos[0]) and datos[1].is_finite():
				for c in e.logica.candidatos(datos[0], datos[1], mundo.terreno):
					if c["key"] == datos[2] and e.poner(c, datos[3], clampi(datos[4], 0, 3)):
						cobrar = _lista(Construccion.precio(datos[0], datos[3]))
		"demoler":
			if _son(datos, [TYPE_VECTOR4I]):
				for p in e.quitar(datos[0]):
					for par in _lista(Construccion.precio(p["tipo"], p["material"])):
						items.append({"id": par[0], "n": par[1]})
		"cambiar":
			if _son(datos, [TYPE_VECTOR4I, TYPE_STRING]) and datos[1] in Jugador.PIEZAS and e.logica.piezas.has(datos[0]):
				var p: Dictionary = e.logica.piezas[datos[0]]
				if p["tipo"] == datos[1] or (Construccion.intercambiables(p["tipo"], datos[1]) and p["material"] in Construccion.materiales_de(datos[1])):
					if p["tipo"] != datos[1]:
						for par in _lista(Construccion.diferencia(datos[1], p["tipo"], p["material"])):
							if par[1] > 0:
								cobrar.append(par)
							elif par[1] < 0:
								items.append({"id": par[0], "n": -par[1]})
					e.cambiar(datos[0], datos[1])
		"picar_suelo":
			if _son(datos, [TYPE_VECTOR3, TYPE_FLOAT]) and datos[0].is_finite() and is_finite(datos[1]):
				var suyo: Vector3 = _estados[id][0]
				if Vector2(datos[0].x - suyo.x, datos[0].z - suyo.z).length() < 6.0 and absf(datos[1] - suyo.y) < 12.0:
					msg = Picar.golpear(mundo, datos[0], datos[1])
		"quitar_objeto":
			if _son(datos, [TYPE_VECTOR3]) and datos[0].is_finite():
				var n: Node3D = mundo.objeto_en(datos[0])
				if n != null:
					msg = mundo.quitar_objeto(n)
					if msg == "":
						items = [{"id": mundo.id_de_objeto(n), "n": 1}]
						msg = Texto.de("obra.recoges", Objetos.nombre(items[0]["id"]))
		"mejorar":
			if _son(datos, [TYPE_VECTOR4I, TYPE_STRING]) and datos[1] in Jugador.MATERIALES and e.logica.piezas.has(datos[0]):
				var pieza: Dictionary = e.logica.piezas[datos[0]]
				var viejo: String = Construccion.material(pieza["material"])["item"]
				var coste: int = Construccion.coste(pieza["tipo"])
				if e.mejorar(datos[0], datos[1]):
					items = [{"id": viejo, "n": coste}]
					cobrar = [[Construccion.material(datos[1])["item"], coste]]
					msg = Texto.de("obra.mejoras", Construccion.nombre_material(datos[1]))
		"reparar":
			if _son(datos, [TYPE_VECTOR4I]) and e.logica.piezas.has(datos[0]):
				var unidades: int = e.logica.coste_reparar(datos[0])
				if unidades > 0:
					cobrar = [[Construccion.material(e.logica.piezas[datos[0]]["material"])["item"], unidades]]
					e.reparar(datos[0])
					msg = Texto.de("obra.reparas")
		"puerta":
			if _son(datos, [TYPE_VECTOR4I]) and e.nodos.has(datos[0]):
				for p in e.nodos[datos[0]].get_children():
					if p is Puerta:
						msg = p.usar()
	_recibir.rpc_id(id, items, msg, cobrar)


static func _lista(precio: Dictionary) -> Array:
	return precio.keys().map(func(id): return [id, int(precio[id])])


@rpc("authority", "call_remote", "reliable")
func _recibir(items: Array, msg: String, cobrar: Array) -> void:
	pendiente = false
	if jugador == null:
		return
	for c in cobrar:
		jugador.inventario.quitar(c[0], c[1])
	for c in items:
		if c == null:
			continue
		var sobran: int = jugador.inventario.anadir(c["id"], c["n"], c.get("d", -1))
		if sobran > 0:  # no cabe: se queda en el suelo, a tus pies
			pedir("tirar", [c["id"], sobran, int(c.get("d", -1)), jugador.global_position])
	if msg != "":
		jugador.mensaje.emit(msg)


# --- Lo del invitado: el anfitrión lo tiene siempre apuntado y se lo devuelve cuando vuelve ---

# Quién eres para los anfitriones: un número secreto que se inventa la primera vez y se queda en este ordenador.
static func mi_clave() -> String:
	var cfg := ConfigFile.new()
	cfg.load("user://invitado.cfg")
	var clave: String = str(cfg.get_value("invitado", "clave", ""))
	if clave == "":
		clave = Crypto.new().generate_random_bytes(16).hex_encode()
		cfg.set_value("invitado", "clave", clave)
		cfg.save("user://invitado.cfg")
	return clave


func enviar_mochila() -> void:
	if _devuelto and activa() and not multiplayer.is_server() and jugador != null:
		_reloj_mochila = 0.0
		var cuerpo := {}
		for c in Guardado.DE_CUERPO:
			cuerpo[c] = jugador.cuerpo.get(c)
		_mochila.rpc_id(1, jugador.inventario.casillas + jugador.equipo.casillas, {"cuerpo": cuerpo, "conocidas": jugador.conocidas})


@rpc("any_peer", "call_remote", "reliable")
func _mochila(casillas: Array, persona: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if es_anfitrion() and _listos.has(id) and casillas.size() == Jugador.CASILLAS + Jugador.HUECOS.size() and var_to_bytes(persona).size() < 50000:
		_mochilas[id] = _casillas_validas(casillas)
		_personas[id] = persona


# Deja en el mundo, para guardarlo con la partida, lo que lleva ahora mismo cada invitado y qué animales son suyos.
func apuntar_visitas() -> void:
	if mundo == null:
		return
	for id in _mochilas:
		mundo.visitantes[_claves[id]] = {"casillas": _mochilas[id].duplicate(true), "persona": _personas.get(id, {}).duplicate(true)}
	for a in mundo.fauna.animales:
		if a.domado and _claves.has(a.dueno):
			a.set_meta("clave", _claves[a.dueno])


# Al llegar (también la primera vez, con las manos vacías): mientras esté dentro, sus cosas las lleva él.
func _entregar(id: int) -> void:
	var suyo: Dictionary = mundo.visitantes.get(_claves[id], {})
	mundo.visitantes.erase(_claves[id])
	if not suyo.is_empty():
		_mochilas[id] = suyo["casillas"]
		_personas[id] = suyo["persona"]
	for a in mundo.fauna.animales:
		if a.domado and a.get_meta("clave", "") == _claves[id]:
			a.dueno = id
	_devolver.rpc_id(id, suyo)


@rpc("authority", "call_remote", "reliable")
func _devolver(suyo: Dictionary) -> void:
	if jugador == null:
		return
	if not suyo.is_empty():
		var persona: Dictionary = suyo["persona"]
		jugador.conocidas = persona.get("conocidas", {})  # antes que las cosas, para que no las descubra otra vez
		for c in persona.get("cuerpo", {}):
			if c in Guardado.DE_CUERPO:
				jugador.cuerpo.set(c, persona["cuerpo"][c])
		var casillas := _casillas_validas(suyo["casillas"])
		jugador.inventario.casillas = casillas.slice(0, Jugador.CASILLAS)
		jugador.equipo.casillas = casillas.slice(Jugador.CASILLAS)
		jugador.inventario.cambiado.emit()
		jugador.mensaje.emit(Texto.de("red.recuperado"))
	_devuelto = true
	enviar_mochila()


func _physics_process(delta: float) -> void:
	if not activa():
		return
	if _plazo > 0.0:
		_plazo -= delta
		if _plazo <= 0.0:
			_rendirse("red.nadie")
		return
	if multiplayer.is_server() and mundo != null and not _listos.is_empty():
		_contar_cambios(delta)
		_contar_animales(delta)
	_vigilar_cofre()
	_reloj_mochila += delta
	if _reloj_mochila > 5.0:  # la salud y el hambre cambian sin tocar la mochila
		enviar_mochila()
	_reloj += delta
	if _reloj < CADA or jugador == null or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_reloj = 0.0
	var mio := [jugador.global_position, jugador.rumbo(), jugador.agachado, jugador.en_mano(), jugador._modelo.golpes, _ropa_en_bytes(jugador.puestas()) + PackedByteArray(jugador.tintes())]
	if not multiplayer.is_server():
		_estado.rpc_id(1, mio[0], mio[1], mio[2], mio[3], mio[4], mio[5])
		return
	var todos := {1: mio}
	todos.merge(_estados)
	for id in _estados:
		_reparto.rpc_id(id, todos, Reloj.hora, mundo.intensidad_lluvia)
	_colocar(todos)
