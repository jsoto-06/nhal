extends Node3D
# El cuerpo de un jugador. También es como ves a los demás en una partida en red.

const Herramientas := preload("res://arte/herramientas.gd")
const Naufrago := preload("res://arte/naufrago.gd")

var destino := Vector3.ZERO
var giro := 0.0
var agachado := false
var velocity := Vector3.ZERO      # para los animales: lo que se mueve hace ruido
var en_mano := ""
var ropa: Array = []
var tintes: Array = []
var _golpes := -1
var aviso_muerte := 0.0
var al_golpear := Callable()      # en el anfitrión: el golpe se le manda a su dueño
var _modelo: Node3D


static func crear_modelo(color: Color) -> Node3D:
	return Naufrago.crear(color)


func iniciar(nombre: String, color: Color, pos: Vector3) -> void:
	position = pos
	destino = pos
	_modelo = crear_modelo(color)
	add_child(_modelo)
	var letrero := Label3D.new()
	letrero.text = nombre
	letrero.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	letrero.font_size = 48
	letrero.outline_size = 12
	letrero.position.y = 2.2
	add_child(letrero)


# Las posiciones llegan 20 veces por segundo: entre una y otra se desliza.
func lleva(id: String) -> bool:
	return en_mano == id


# Llega la cuenta de golpes del otro jugador: si ha subido, se ve el gesto. Se manda la cuenta
# (y no un aviso suelto) para que un paquete perdido no se lo coma.
func ver_golpes(n: int) -> void:
	if _golpes >= 0 and n != _golpes:
		Herramientas.poner(_modelo, en_mano)
		_modelo.golpear()
	_golpes = n


func recibir_golpe(dano: float, desde: Vector3, quien: String, mal := "") -> void:
	if al_golpear.is_valid():
		al_golpear.call(dano, desde, quien, mal)


func _process(delta: float) -> void:
	var antes := position
	var peso := minf(1.0, delta * 15.0)
	position = destino if position.distance_to(destino) > 8.0 else position.lerp(destino, peso)
	_modelo.rotation.y = lerp_angle(_modelo.rotation.y, giro, peso)
	_modelo.agachado = agachado
	_modelo.nadando = absf(position.y + 0.9) < 0.15  # a esa altura flota el que nada
	Herramientas.poner(_modelo, en_mano)
	_modelo.vestir(ropa, tintes)
	velocity = (position - antes) / maxf(delta, 0.001)
