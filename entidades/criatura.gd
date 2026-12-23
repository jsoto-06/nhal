extends CharacterBody3D
# Un animal: pasta en su territorio, nota al jugador, avisa a su manada, huye o embiste, duerme de noche
# y, si su ficha de datos/criaturas.json trae "domar", se puede domesticar dándole de comer:
#   comidas: lo que come y cuánta confianza da   veces: la confianza que hace falta   espera: segundos entre bocados
#   rechazo: con qué frecuencia no se fía la primera vez   carga: lleva alforjas   defiende: pelea por ti

const Sentidos := preload("res://sistemas/sentidos.gd")
const Inventario := preload("res://sistemas/inventario.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Texto := preload("res://nucleo/texto.gd")
const AnimalReal := preload("res://arte/animal_real.gd")
const TERRITORIO := 14.0
const PENSAR := 90.0   # con todos los jugadores más lejos que esto, se queda quieto: se le ve, pero no gasta

static var _datos := {}

var mundo: Node3D
var especie := "troton"
var macho := false
var info := {}
var vida := 1.0
var hogar := Vector3.ZERO
var manada: Array = []        # los de su grupo, incluido él
var grupo := 0                # el número de su manada, para volver a juntarla al despertar (0: va solo)
var estado := "pastar"
var tiempo := 0.0             # segundos que lleva en ese estado
var confianza := 0            # veces que ha comido de tu mano
var domado := false
var sigue := true
var dueno := 1                # de quién es, si está domado: 1 es el anfitrión (o quien juega solo)
var agachado := false         # para otro animal que pelee con él: se le mira igual que a un jugador
var marioneta := false        # de visita: no piensa, copia lo que hace el del anfitrión
var destino := Vector3.ZERO
var giro := 0.0
var inventario                # las alforjas, si está domado
var texto := ""

var _destino := Vector3.ZERO
var _plazo := 0.0
var _aullido := randf_range(15.0, 60.0)  # lo que falta para el próximo, si es de los que aúllan
var _rival = null      # con quién pelea, si no es con un jugador
var _rival_t := 0.0
var _busca := 0.0
var _lado := 1.0       # por qué lado te rodea
var _parado := 0.0     # segundos sin moverse: parado en el suelo no hace falta calcular el choque cada vez
var _espera_comida := 0.0
var _espera_golpe := 0.0
var _rojo := 0.0
var _modelo: Node3D
var _materiales: Array = []
var _real: Node3D      # el modelo animado, si esta especie tiene uno
var _antes := Vector3.INF
var _rapidez := 0.0   # lo que avanza de verdad, suavizado
var _sin_animar := 0.0  # segundos desde la última vez que movió las patas
var _andares: Array = [] # [quieto, [hasta qué velocidad, animación, velocidad a la que va natural], ...]


static func datos() -> Dictionary:
	if _datos.is_empty():
		var f := FileAccess.open("res://datos/criaturas.json", FileAccess.READ)
		_datos = JSON.parse_string(f.get_as_text())
	return _datos


func iniciar(m: Node3D, e: String, es_macho := false) -> void:
	mundo = m
	especie = e
	macho = es_macho
	info = datos()[e]
	vida = info["vida"]
	manada = [self]
	_lado = 1.0 if randf() < 0.5 else -1.0
	collision_layer = 2  # el jugador y la cámara no chocan con los animales; los animales sí con las paredes
	collision_mask = 1


func _ready() -> void:
	floor_snap_length = 0.5
	var choque := CollisionShape3D.new()
	var forma := SphereShape3D.new()
	forma.radius = info["radio"]
	choque.shape = forma
	choque.position.y = info["radio"]
	add_child(choque)
	_modelo = Node3D.new()
	add_child(_modelo)
	_crear_modelo()
	hogar = global_position
	_destino = hogar
	rotation.y = randf() * TAU


func frente() -> Vector3:
	return Vector3(0, 0, -1).rotated(Vector3.UP, rotation.y)


func cambiar(nuevo: String) -> void:
	if estado != nuevo:
		estado = nuevo
		tiempo = 0.0


func _physics_process(delta: float) -> void:
	if marioneta:
		_copiar(delta)
		return
	if mundo == null or not mundo.tiene_suelo(global_position):
		return
	tiempo += delta
	_espera_comida -= delta
	_espera_golpe -= delta
	_rojo -= delta
	var yo = mundo.jugador
	_rival_t -= delta
	var j = _amo() if domado else mundo.fauna.presa(global_position)  # el jugador más cercano
	if not domado and _rival_t > 0.0 and is_instance_valid(_rival) and _rival.vida > 0.0:
		j = _rival
	var direccion := Vector3.ZERO
	var rapidez: float = info["andar"]
	if j != null:
		var d := global_position.distance_to(j.global_position)
		if d > PENSAR and not domado:
			return
		_actualizar_texto(yo)
		if domado:
			var orden := _como_amigo(j, d, delta)
			direccion = orden[0]
			rapidez = orden[1]
		else:
			var decidido := _decidir(j, d, delta)
			direccion = decidido[0]
			rapidez = decidido[1]
	_mover(direccion, rapidez, delta)
	for m in _materiales:
		m[0].albedo_color = Color("ff4a3a") if _rojo > 0.0 else m[1]


func _copiar(delta: float) -> void:
	var peso := minf(1.0, delta * 12.0)
	global_position = global_position.lerp(destino, peso)
	rotation.y = lerp_angle(rotation.y, giro, peso)
	if especie == "mandibula":
		_asomar()
	if mundo and mundo.jugador:
		_actualizar_texto(mundo.jugador)
	_rojo -= delta
	for m in _materiales:
		m[0].albedo_color = Color("ff4a3a") if _rojo > 0.0 else m[1]


# Devuelve [hacia dónde ir, a qué velocidad].
func _decidir(j, d: float, delta: float) -> Array:
	var noche := not Reloj.es_de_dia()
	var lejos: Vector3 = global_position - j.global_position
	if especie == "mandibula":
		return _acechar(j, d, lejos)
	if info.get("jauria", false):
		return _en_jauria(j, d, lejos, noche, delta)
	match estado:
		"pastar", "dormir":
			var sentido := Sentidos.nota(info, global_position, frente(), j.global_position, j.agachado,
				Vector2(j.velocity.x, j.velocity.z).length(), mundo.fauna.viento, noche, estado == "dormir")
			# Quien se acerca agachado y con bayas en la mano no le asusta.
			var cazador: bool = info.get("cazador", false)
			var manso: bool = not cazador and j.agachado and ofrenda(j) != ""
			if sentido != "" and not manso:
				cambiar("alerta")
			elif noche and especie != "rastrillo" and not cazador:
				cambiar("dormir")
			else:
				cambiar("pastar")
				_plazo -= delta
				if _plazo <= 0.0:
					_plazo = randf_range(3.0, 9.0)
					_destino = hogar + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * TERRITORIO * 0.6
				if confianza == 0 and global_position.distance_to(_destino) > 1.0:
					return [_destino - global_position, info["andar"]]
		"alerta":
			rotation.y = lerp_angle(rotation.y, atan2(lejos.x, lejos.z), delta * 5.0)  # te mira
			if tiempo > 1.2 or d < 7.0:
				if d < info["vista"] and info.get("cazador", false):
					cambiar("embestir")
				elif d < info["vista"]:
					avisar_manada()
				else:
					cambiar("pastar")
		"huir":
			if especie == "rastrillo" and global_position.distance_to(hogar) > 1.0 and tiempo < 6.0:
				return [hogar - global_position, info["correr"]]
			if especie == "rastrillo":
				cambiar("madriguera")
			elif d > 35.0 or tiempo > 12.0:
				hogar = global_position
				cambiar("pastar")
			else:
				return [lejos, info["correr"]]
		"madriguera":
			visible = false
			if tiempo > 15.0 and d > 10.0:
				visible = true
				cambiar("pastar")
		"embestir":
			if d > 30.0 or tiempo > 10.0:
				cambiar("huir")
			elif d < info["radio"] + 0.9:
				if _espera_golpe <= 0.0:
					_espera_golpe = 2.0
					j.recibir_golpe(info["dano"], global_position, especie)
			else:
				return [-lejos, info["correr"]]
	return [Vector3.ZERO, 0.0]


# Los que cazan en grupo (los lobos). Desconfían: primero te rodean sin acercarse, y se van si no pasa nada.
# Atacan si te echas encima, si les pegas o, de noche, si os habéis mirado un rato y no estás junto a un fuego.
func _en_jauria(j, d: float, lejos: Vector3, noche: bool, delta: float) -> Array:
	var juntos := _juntos()
	var nivel := nivel_confianza()
	var ofrece: bool = j.agachado and ofrenda(j) != "" and d < 24.0
	if ofrece and estado in ["pastar", "aullar", "alerta", "rondar"]:
		cambiar("curioso")
	match estado:
		"curioso":  # le enseñas comida: uno se acerca poco a poco y los demás miran de lejos
			if not ofrece:
				# Si te levantas de golpe, el que ya te conoce se aparta; el salvaje vuelve a ponerse en guardia.
				cambiar("huir" if nivel == "desconfiado" and d < 5.0 else ("pastar" if nivel == "confiado" else "rondar"))
				return [Vector3.ZERO, 0.0]
			rotation.y = lerp_angle(rotation.y, atan2(lejos.x, lejos.z), delta * 5.0)
			var hasta := 1.9
			for a in juntos:
				if a != self and a.estado == "curioso" and _ganas(a, j) > _ganas(self, j):
					hasta = 7.0  # va otro
			if hasta < 7.0:
				if _espera_comida > info["domar"]["espera"] * 0.3:
					hasta = 4.0  # se aparta a comer
				elif nivel == "salvaje" and tiempo < 6.0:
					hasta = 6.0  # primero se lo piensa
			if d > hasta + 0.3:
				return [-lejos.normalized() + _hueco(juntos), info["andar"] * 0.7]
			if d < hasta - 0.8 and hasta > 2.0:
				return [lejos.normalized() + _hueco(juntos), info["andar"]]
		"pastar", "aullar":
			if nivel != "confiado" and Sentidos.nota(info, global_position, frente(), j.global_position, j.agachado,
					Vector2(j.velocity.x, j.velocity.z).length(), mundo.fauna.viento, noche, false) != "":
				for a in juntos:
					if a.estado in ["pastar", "aullar"]:
						a.cambiar("alerta")
				return [Vector3.ZERO, 0.0]
			if estado == "aullar":
				if tiempo > 4.0:
					cambiar("pastar")
				return [Vector3.ZERO, 0.0]
			_aullido -= delta * (1.0 if noche else 0.15)
			if _aullido <= 0.0:
				_aullido = randf_range(45.0, 120.0)
				cambiar("aullar")
				if macho:  # empieza el jefe y los demás le contestan
					for a in juntos:
						if a != self:
							a._aullido = randf_range(0.6, 2.0) * (1.0 if noche else 0.15)
				return [Vector3.ZERO, 0.0]
			_plazo -= delta
			if _plazo <= 0.0:
				_plazo = randf_range(4.0, 10.0)
				# Los demás no se alejan de su jefe.
				var guia: Vector3 = hogar
				for a in juntos:
					if a.macho:
						guia = a.hogar
				_destino = guia + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * TERRITORIO
			if global_position.distance_to(_destino) > 1.0:
				return [_destino - global_position + _hueco(juntos), info["andar"]]
		"alerta":
			rotation.y = lerp_angle(rotation.y, atan2(lejos.x, lejos.z), delta * 5.0)
			if tiempo > 1.5 or d < 7.0:
				cambiar("rondar")
		"rondar":
			var encima := d < (4.0 if j.agachado else 8.0)
			var te_conocen := juntos.any(func(a): return a.confianza > 0)  # entonces no te atacan sin motivo
			if nivel == "confiado":
				cambiar("pastar")
			elif (juntos.size() < 2 or te_conocen) and encima:
				cambiar("huir")
			elif encima or (noche and not te_conocen and juntos.size() > 1 and tiempo > 7.0 and d < 25.0 and not _junto_al_fuego(j.global_position)):
				for a in juntos:
					a.cambiar("embestir")
			elif tiempo > 18.0 or d > 40.0:
				for a in juntos:
					a.cambiar("huir")
			else:
				var fuera := lejos.normalized()
				var rodeo := fuera.cross(Vector3.UP) * _lado + fuera * clampf((14.0 - d) * 0.35, -1.0, 1.0)
				return [rodeo + _hueco(juntos), info["andar"] * 1.5]
		"huir":
			if d > 50.0 or tiempo > 14.0:
				hogar = global_position
				cambiar("pastar")
			else:
				return [lejos.normalized() * 2.0 + _hueco(juntos), info["correr"]]
		"embestir":
			# Se rinde si está malherido, si se ha quedado solo de una manada o si te escapas.
			if vida < info["vida"] * 0.3 or (grupo > 0 and manada.size() < 2) or d > 35.0 or tiempo > 14.0:
				cambiar("huir")
			elif _espera_golpe > 1.2:  # acaba de morder: se aparta un momento
				return [lejos.normalized() + _hueco(juntos), info["andar"] * 2.0]
			elif d < info["radio"] + 0.9:
				if _espera_golpe <= 0.0:
					_espera_golpe = 2.2
					j.recibir_golpe(info["dano"], global_position, especie)
			else:
				return [-lejos.normalized() * 2.0 + _hueco(juntos), info["correr"]]
		_:
			cambiar("pastar")
	return [Vector3.ZERO, 0.0]


# Cuál de los que miran se acerca: el que más confía y, si no, el más cercano.
func _ganas(a, j) -> float:
	return a.confianza * 100.0 - a.global_position.distance_to(j.global_position) - a.get_index() * 0.001


# Los de su manada que están cerca, incluido él.
func _juntos() -> Array:
	return manada.filter(func(a): return is_instance_valid(a) and not a.domado and a.global_position.distance_to(global_position) < 40.0)


# Para no ir unos encima de otros.
func _hueco(juntos: Array) -> Vector3:
	var fuera := Vector3.ZERO
	for a in juntos:
		var v: Vector3 = global_position - a.global_position
		if a != self and v.length() < 1.8:
			fuera += v.normalized() if v.length() > 0.05 else Vector3.RIGHT * _lado
	return fuera * 1.5


func _junto_al_fuego(p: Vector3) -> bool:
	return get_tree().get_nodes_in_group("estaciones").any(func(e): return e.tipo == "hoguera" and e.global_position.distance_to(p) < 7.0)


# En tierra va apoyada (algo hundida mientras acecha); en el agua flota con el lomo fuera, para que se vea.
func _asomar() -> void:
	var oculto := estado != "embestir"
	var agua: float = mundo.terreno.NIVEL_MAR + mundo.marea() if mundo else -INF
	_modelo.position.y = maxf(-0.12 if oculto else 0.0, agua - global_position.y - (0.4 if oculto else 0.3))


# La mandíbula espera medio hundida y salta cuando te tiene cerca.
func _acechar(j, d: float, lejos: Vector3) -> Array:
	var oculto := estado != "embestir"
	_asomar()
	if oculto:
		if d < 6.0 and not (j.agachado and d > 2.5):
			cambiar("embestir")
	elif d > 18.0 or tiempo > 9.0:
		cambiar("pastar")
	elif d < info["radio"] + 0.9:
		if _espera_golpe <= 0.0:
			_espera_golpe = 2.2
			j.recibir_golpe(info["dano"], global_position, especie)
	else:
		return [-lejos, info["correr"]]
	return [Vector3.ZERO, 0.0]


# Todos se enteran. Si "agresor" es cierto (han herido a uno), el macho planta cara.
func avisar_manada(agresor := false) -> void:
	for a in manada:
		if not is_instance_valid(a) or a.domado:
			continue
		if agresor and (a.macho or a.info.get("cazador", false)):
			a.cambiar("embestir")
		elif a.estado != "embestir":
			a.cambiar("huir")


func _mover(direccion: Vector3, rapidez: float, delta: float) -> void:
	direccion.y = 0.0
	var v := direccion.normalized() * rapidez if direccion.length() > 0.2 else Vector3.ZERO
	if v != Vector3.ZERO:
		# No se meten en aguas hondas.
		var delante := global_position + v.normalized() * 2.0
		if mundo.terreno.altura(delante.x, delante.z) < -0.6:
			v = Vector3.ZERO
			_plazo = 0.0
		else:
			rotation.y = lerp_angle(rotation.y, atan2(-v.x, -v.z), delta * 8.0)
	_parado = _parado + delta if v == Vector3.ZERO and is_on_floor() else 0.0
	if _parado > 0.1 and fmod(_parado, 0.5) > delta:
		return  # se vuelve a mirar cada medio segundo, por si le quitan el suelo o le ponen algo encima
	velocity.x = v.x
	velocity.z = v.z
	velocity.y = -1.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	global_position += mundo.empujar_fuera(global_position, info["radio"])
	var piso: float = mundo.terreno.altura(global_position.x, global_position.z)
	if global_position.y < piso - 1.0:
		global_position.y = piso + 0.2


# --- Golpes ---

# Devuelve el texto para el jugador. "pesado" es el golpe fuerte; "romper" multiplica el daño a caparazones.
func recibir(dano: float, pesado: bool, romper: float) -> String:
	if domado or vida <= 0.0:
		return ""
	if pesado and estado == "dormir":
		dano *= 1.5  # pillado desprevenido
	vida -= dano
	_rojo = 0.15
	if info.get("jauria", false):
		confianza = 0  # un lobo no perdona
	if vida <= 0.0:
		morir()
		return Texto.de("fauna.cazado", nombre())
	cambiar("alerta")
	avisar_manada(true)
	return Texto.de("fauna.vida", [nombre(), ceili(vida), info["vida"]])


func nombre() -> String:
	return Texto.de("animal." + especie)


func morir() -> void:
	var i := 0
	for id in info["botin"]:
		mundo.tirar(id, info["botin"][id], global_position + Vector3(i * 0.7 - 0.7, 0, 0))
		i += 1
	for a in manada:
		if a != self and is_instance_valid(a):
			a.manada.erase(self)
	mundo.fauna.retirar(self)


# --- Domesticar ---

# Cuánto se fía ("confianza." + esto, en idiomas/).
func nivel_confianza() -> String:
	if domado:
		return "domesticado"
	if confianza <= 0:
		return "salvaje"
	return "desconfiado" if confianza * 2 < info.get("domar", {}).get("veces", 1) else "confiado"


# Lo que lleva "j" en la mano, si a este animal le gusta.
func ofrenda(j) -> String:
	for id in info.get("domar", {}).get("comidas", {}):
		if j.lleva(id):
			return id
	return ""


func lleva(_id: String) -> bool:  # como un jugador, para el animal que pelee con él
	return false


func _actualizar_texto(j) -> void:
	texto = ""
	var domar: Dictionary = info.get("domar", {})
	var comida := ofrenda(j)
	if domar.is_empty():
		pass
	elif domado and domar.get("carga", false) and not marioneta:
		texto = "fauna.alforjas_espere" if sigue else "fauna.alforjas_siga"
	elif domado and comida != "" and vida < info["vida"]:
		texto = Texto.de("fauna.dar_comer", [vida, info["vida"]])
	elif not domado and comida != "" and estado in ["pastar", "dormir", "alerta", "rondar", "curioso"]:
		texto = Texto.de("fauna.ofrecer", [Objetos.en_frase(comida), Texto.de("confianza." + nivel_confianza()), confianza, domar["veces"]])
	if (texto != "") != is_in_group("interactuables"):
		if texto != "":
			add_to_group("interactuables")
		else:
			remove_from_group("interactuables")


# E delante del animal. Devuelve el mensaje.
func tratar(j) -> String:
	if domado and info["domar"].get("carga", false):
		j.abrir_cofre.emit(self)
		return ""
	var r := ofrecer(j)
	if r[1] != "":
		j.inventario.quitar(r[1], 1)
	return r[0]


# "j" le acerca lo que lleva en la mano. Devuelve [mensaje, lo que se ha comido ("" si nada)].
func ofrecer(j, quien := 1) -> Array:
	var comida := ofrenda(j)
	if domado:
		if comida == "" or vida >= info["vida"]:
			return ["", ""]
		vida = minf(info["vida"], vida + info["vida"] * 0.5)
		return [Texto.de("fauna.se_recupera", nombre()), comida]
	if not j.agachado:
		avisar_manada()
		return [Texto.de("fauna.asustado"), ""]
	if comida == "":
		return ["", ""]
	if _espera_comida > 0.0:
		return [Texto.de("fauna.mastica" if confianza > 0 else "fauna.no_se_fia"), ""]
	var domar: Dictionary = info["domar"]
	var veces: int = domar["veces"]
	# Cuanto más confía, menos veces te rechaza.
	if randf() < domar.get("rechazo", 0.0) * (1.0 - float(confianza) / veces):
		_espera_comida = 6.0
		return [Texto.de("fauna.se_aparta"), ""]
	confianza += int(domar["comidas"][comida])
	_espera_comida = domar["espera"]
	if not info.get("jauria", false):
		cambiar("pastar")
	if confianza < veces:
		return [Texto.de("fauna.come", [confianza, veces]), comida]
	domesticar(quien)
	mundo.historia.registrar("domado")
	return [Texto.de("fauna.domado_carga" if domar.get("carga", false) else "fauna.domado_defiende"), comida]


func domesticar(quien := 1) -> void:
	domado = true
	sigue = true
	dueno = quien
	confianza = info.get("domar", {}).get("veces", 1)
	grupo = 0
	inventario = Inventario.new(10, 80.0)
	for a in manada:
		if a != self and is_instance_valid(a):
			a.manada.erase(self)
	manada = [self]


# --- Domesticado ---

# Que espere aquí o que te siga.
func ordenar(que_siga: bool) -> void:
	sigue = que_siga
	hogar = global_position


# El jugador al que obedece, o null si no está en la partida.
func _amo():
	if dueno == 1:
		return mundo.jugador
	for i in mundo.invitados:
		if is_instance_valid(i) and i.get_meta("quien", 0) == dueno:
			return i
	return null


# Te sigue, espera o, si es de los que defienden, pelea con quien os ataque. Devuelve [hacia dónde, a qué velocidad].
func _como_amigo(j, d: float, delta: float) -> Array:
	if vida <= 0.0:
		cambiar("malherido")
	vida = minf(info["vida"], vida + delta * 0.5)
	if estado == "malherido":
		if vida < info["vida"] * 0.3:
			return [Vector3.ZERO, 0.0]
		cambiar("quieto")
	var enemigo = _enemigo(j, delta)
	if enemigo != null:
		cambiar("pelear")
		var hacia: Vector3 = enemigo.global_position - global_position
		if hacia.length() > info["radio"] + enemigo.info["radio"] + 0.5:
			return [hacia, info["correr"]]
		rotation.y = lerp_angle(rotation.y, atan2(-hacia.x, -hacia.z), delta * 8.0)
		if _espera_golpe <= 0.0:
			_espera_golpe = 1.4
			enemigo._rival = self  # y ahora va a por él, no a por ti
			enemigo._rival_t = 6.0
			enemigo.recibir(info["dano"], false, 1.0)
		return [Vector3.ZERO, 0.0]
	cambiar("seguir" if sigue else "quieto")
	if sigue and d > 4.0:
		# Si se queda atrás aprieta el paso, para no perderte.
		return [j.global_position - global_position, info["correr"] * (1.3 if d > 14.0 else 1.0) if d > 10.0 else info["andar"] * 2.0]
	if not sigue and info["domar"].get("defiende", false) and global_position.distance_to(hogar) > 1.5:
		return [hogar - global_position, info["andar"] * 2.0]  # vuelve a su puesto tras pelear
	return [Vector3.ZERO, 0.0]


# El salvaje más cercano que esté atacando. Esperando, solo cuida de su puesto. Con los jefes no se atreve.
func _enemigo(j, delta: float):
	if not info["domar"].get("defiende", false):
		return null
	_busca -= delta
	if _busca <= 0.0:
		_busca = 0.3
		_rival = null
		var centro: Vector3 = j.global_position if sigue else hogar
		var mejor := 18.0 if sigue else 9.0
		for a in mundo.fauna.animales:
			if a.estado == "embestir" and a.visible and mundo.fauna.es_salvaje(a) and a.vida > 0.0:
				var lejos: float = a.global_position.distance_to(centro)
				if lejos < mejor:
					mejor = lejos
					_rival = a
	if _rival != null and (not is_instance_valid(_rival) or _rival.is_queued_for_deletion()):
		_rival = null
	return _rival


# Le muerde un animal salvaje. No muere: cae malherido y se levanta solo al rato, o antes si le das de comer.
func recibir_golpe(dano: float, _desde: Vector3, _quien: String, _mal := "") -> void:
	if not domado or vida <= 0.0:
		return
	vida = maxf(0.0, vida - dano)
	_rojo = 0.15
	if vida <= 0.0:
		cambiar("malherido")
		if dueno == 1 and mundo.jugador:
			mundo.jugador.mensaje.emit(Texto.de("fauna.malherido", nombre()))


# --- Aspecto ---

func _pieza(malla: Mesh, color: Color, pos: Vector3, giro := Vector3.ZERO) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	var m := MeshInstance3D.new()
	m.mesh = malla
	m.material_override = mat
	m.position = pos
	m.rotation = giro
	_modelo.add_child(m)
	_materiales.append([mat, color])
	return m


func _bola(radio: float, alto := -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radio
	s.height = radio * 2.0 if alto < 0.0 else alto
	s.radial_segments = 8
	s.rings = 4
	return s


func _palo(radio: float, alto: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radio
	c.bottom_radius = radio * 0.7
	c.height = alto
	c.radial_segments = 5
	return c


func _crear_modelo() -> void:
	var color := Color(info["color"])
	var r: float = info["radio"]
	if especie == "mandibula":
		# El archivo mide 0,98 m; que haga 3,6.
		_real = AnimalReal.new("res://arte/modelos/mandibula/cocodrilo.glb", 3.6 / 0.98, "Idle_Bask_Gape")
		_modelo.add_child(_real)
	elif especie == "rastrillo":
		_real = AnimalReal.new("res://arte/modelos/rastrillo/zorro.glb", 1.8, "01_Idle_Alert_Yawn")
		_andares = ["01_Idle_Alert_Yawn", [2.0, "02_Walk", 1.0], [4.0, "03_Trot", 3.0], [INF, "04_Gallop", 5.0]]
		_modelo.add_child(_real)
	elif especie == "tigre":
		_real = AnimalReal.new("res://arte/modelos/tigre/tigre.glb", 1.1, "01_Idle")
		_andares = ["01_Idle", [2.2, "02_Walk", 1.3], [4.5, "03_Trot", 3.0], [INF, "04_Gallop", 6.0]]
		_modelo.add_child(_real)
	elif especie == "lobo":
		_real = AnimalReal.new("res://arte/modelos/lobo/lobo.scn", 1.12 if macho else 1.0, "Quieto")
		_andares = ["Quieto", [2.0, "Andar", 1.3], [4.5, "Trotar", 3.2], [INF, "Correr", 6.0]]
		_modelo.add_child(_real)
	else:
		# El trotón y su cría. Los machos, que son los que embisten, algo más grandes.
		var escala := 0.85 * r / 0.7 * (1.15 if macho else 1.0)
		_real = AnimalReal.new("res://arte/modelos/troton/caballo.glb", escala, "Chewing")
		_andares = ["Chewing", [3.5, "Trot", 2.0], [INF, "Run_Gallop", 6.0]]
		_modelo.add_child(_real)


func _process(delta: float) -> void:
	if _real:
		var camara := get_viewport().get_camera_3d()
		var lejos := camara.global_position.distance_to(global_position) if camara else 0.0
		if lejos > PENSAR:
			return
		_sin_animar += delta
		if _sin_animar < ritmo_gestos(lejos, camara == null or camara.is_position_in_frustum(global_position)) and _rojo <= 0.0:
			return
		_animar_real(_sin_animar)
		_real.animacion.advance(_sin_animar)
		_sin_animar = 0.0


# Cada cuántos segundos mueve las patas: de cerca, en cada imagen; de lejos o fuera de la vista no se nota y cuesta mucho menos.
static func ritmo_gestos(lejos: float, a_la_vista: bool) -> float:
	if lejos < 20.0:
		return 0.0
	if not a_la_vista:
		return 0.1
	return 1.0 / 30.0 if lejos < 45.0 else 1.0 / 20.0


func _animar_real(delta: float) -> void:
	if especie == "mandibula":
		# Quieta espera con la boca abierta; al atacar anda hacia ti y, cuando llega, muerde.
		var gesto := "Idle_Bask_Gape"
		if estado == "embestir":
			var j = mundo.jugador if mundo else null
			var cerca: bool = j != null and global_position.distance_to(j.global_position) < info["radio"] + 1.6
			gesto = "Bite_Lunge" if cerca else "Walk_HighWalk"
		_real.animar(gesto, 1.3 if gesto == "Walk_HighWalk" else 1.0, _rojo > 0.0)
		return
	if delta <= 0.0:
		return
	# Según lo que avance de verdad (también en la pantalla de un invitado).
	var p := global_position
	var avance := Vector2(p.x - _antes.x, p.z - _antes.z).length() / delta if _antes != Vector3.INF else 0.0
	_antes = p
	_rapidez = lerpf(_rapidez, minf(avance, 12.0), minf(1.0, delta * 8.0))
	if especie == "lobo":
		if estado == "aullar":
			_real.animar("Aullar", 1.0, _rojo > 0.0)
			return
		if estado == "malherido" or (estado == "quieto" and _rapidez < 0.3):
			_real.animar("Malherido" if estado == "malherido" else "Echado", 1.0, _rojo > 0.0)
			return
		if estado in ["embestir", "pelear"] and _rapidez < 2.0:
			_real.animar("Morder", 1.0, _rojo > 0.0)
			return
		if domado and _rapidez < 0.3:
			_real.animar("Contento", 1.0, _rojo > 0.0)
			return
		if estado in ["rondar", "alerta", "curioso"]:  # al acecho; parado, con la cabeza baja
			_real.animar("Acechar", clampf(_rapidez / 1.4, 0.0, 1.8) if _rapidez > 0.2 else 0.0, _rojo > 0.0)
			return
	if _rapidez < 0.3:
		_real.animar(_andares[0], 0.0 if estado == "dormir" else 1.0, _rojo > 0.0)
		return
	for i in range(1, _andares.size()):
		var paso: Array = _andares[i]
		if _rapidez < paso[0]:
			_real.animar(paso[1], clampf(_rapidez / paso[2], 0.5, 1.8), _rojo > 0.0)
			return
