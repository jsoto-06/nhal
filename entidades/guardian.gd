extends "res://entidades/criatura.gd"
# Caparazón Hueco, el guardián de la costa. Sale de su nave varada con la marea baja.
# Hay que romperle el caparazón (con golpes fuertes) antes de poder herirle de verdad.
# Embiste tras levantarse un momento (es el aviso para esquivar) y de vez en cuando se esconde.

const Monstruo := preload("res://arte/monstruos/monstruo.gd")
const ALERTA := 14.0     # a esta distancia de su casa te ataca
const LEJOS := 35.0      # si te alejas tanto, vuelve a casa y se recupera
const AVISO := 0.9       # segundos entre que avisa y embiste

var despertado := false  # el truco de Superdios: sale sin esperar a nada (fauna.despertar_jefes)
var caparazon := 0.0
var _cuerpo: Monstruo
var _estaba := Vector3.ZERO
var _herido := false
var _dir := Vector3.ZERO
var _combate := 0.0
var _golpeado := false


func _ready() -> void:
	super._ready()
	caparazon = info["caparazon"]
	estado = "escondido"
	visible = false


func _physics_process(delta: float) -> void:
	if marioneta:
		_copiar(delta)
		_pose(delta)
		return
	if mundo == null or mundo.jugador == null:
		return
	var j = mundo.fauna.presa(hogar)  # el jugador más cercano a su casa
	# Muy lejos (o tras morir) no vuelve andando: su trozo de mundo puede ni estar cargado.
	if estado != "escondido" and j.global_position.distance_to(hogar) > 90.0:
		global_position = hogar
		velocity = Vector3.ZERO
		_descansar()
		cambiar("escondido")
		visible = false
	if not mundo.tiene_suelo(global_position):
		return
	tiempo += delta
	_rojo -= delta
	var d := global_position.distance_to(j.global_position)
	var a_casa: float = j.global_position.distance_to(hogar)
	var direccion := Vector3.ZERO
	var rapidez: float = info["andar"]

	if estado == "escondido":
		if (despertado or puede_salir()) and a_casa < ALERTA:
			visible = true
			_combate = 0.0
			cambiar("perseguir")
	elif a_casa > LEJOS or j.aviso_muerte > 0.0:
		direccion = hogar - global_position
		if direccion.length() < 2.0:
			_descansar()
			cambiar("escondido")
			visible = false
	else:
		_combate += delta
		match estado:
			"perseguir":
				direccion = j.global_position - global_position
				if _combate > 12.0:
					cambiar("concha")
				elif d < 8.0 and tiempo > 1.5:
					cambiar("aviso")
			"aviso":
				_dir = (j.global_position - global_position).normalized()
				rotation.y = atan2(-_dir.x, -_dir.z)
				if tiempo >= AVISO:
					_golpeado = false
					cambiar("embestir")
			"embestir":
				direccion = _dir
				rapidez = info["correr"]
				if not _golpeado and d < info["radio"] + 0.8:
					_golpeado = true
					golpear(j)
				if tiempo > 1.2:
					cambiar("perseguir")
			"abierta":  # solo Gorm llega aquí
				if tiempo > 3.5:
					cambiar("perseguir")
			"concha":
				if tiempo > 3.0:
					_combate = 0.0
					cambiar("perseguir")
	_mover(direccion, rapidez, delta)
	_pose(delta)


func _pose(delta: float) -> void:
	var paso := global_position - _estaba
	_estaba = global_position
	if not is_visible_in_tree():
		return
	_modelo.position.y = lerpf(_modelo.position.y, -hundido() if estado == "concha" else 0.0, minf(1.0, delta * 6.0))
	_cuerpo.mover(delta, estado, minf(Vector2(paso.x, paso.z).length() / maxf(delta, 0.001), 14.0), tiempo)
	if _herido != (_rojo > 0.0):
		_herido = not _herido
		_cuerpo.herido(_herido)


func _descansar() -> void:
	vida = info["vida"]
	caparazon = info["caparazon"]


func recibir(dano: float, pesado: bool, romper: float) -> String:
	if estado == "escondido" or vida <= 0.0:
		return ""
	if estado == "concha":
		return texto_protegido()
	_rojo = 0.15
	if caparazon > 0.0:
		caparazon -= dano * romper * (1.0 if pesado else 0.25)
		if caparazon <= 0.0:
			caparazon = 0.0
			return Texto.de("jefe.rompes")
		return Texto.de("jefe.golpeas" if pesado else "jefe.golpeas_ligero")
	vida -= dano
	if vida <= 0.0:
		morir()
		return Texto.de("jefe.vencido", nombre())
	return ""


func morir() -> void:
	mundo.fauna.guardian_vencido = true
	super.morir()


func texto_barra() -> String:
	if estado == "escondido" or vida <= 0.0:
		return ""
	if caparazon > 0.0:
		return Texto.de("jefe.caparazon", [nombre(), ceili(caparazon), info["caparazon"]])
	return Texto.de("jefe.vida", [nombre(), ceili(vida), info["vida"]])


# En red: lo que un guardián tiene de más y la copia del invitado necesita ver.
func extra():
	return null


func poner_extra(_x) -> void:
	pass


# --- Lo que cambia de un guardián a otro ---

func puede_salir() -> bool:
	return mundo.marea_baja()


func golpear(j) -> void:
	j.recibir_golpe(info["dano"], global_position, especie)


# Cuánto se mete en el suelo cuando se protege.
func hundido() -> float:
	return 0.5


func texto_protegido() -> String:
	return Texto.de("jefe.concha")


# El cuerpo esculpido de cada guardián (arte/monstruos/) se llama como su especie.
func _crear_modelo() -> void:
	_cuerpo = Monstruo.new(especie)
	_modelo.add_child(_cuerpo)
