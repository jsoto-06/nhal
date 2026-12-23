extends Node3D
# Algo de la historia que se examina con E: la consola, una piedra de la ruina, un diario.

const Texto := preload("res://nucleo/texto.gd")

var rotulo := ""          # "tocar..." en idiomas/; el sonido reconoce lo que es por la palabra que lleva dentro
var texto: String:
	get:
		return "E · " + Texto.de(rotulo)
var accion: Callable      # recibe al jugador y devuelve el mensaje corto


func _ready() -> void:
	add_to_group("interactuables")


func examinar(jugador) -> String:
	return accion.call(jugador)
