extends RefCounted
# Un invitado, visto por la historia del anfitrión: lo que lleva y lo que le pasa al hablar o tocar algo.
# Empieza con valores imposibles en "cuerpo" para saber qué ha cambiado y mandárselo.

const Inventario := preload("res://sistemas/inventario.gd")

var quien := 0
var inventario
var cuerpo := {"calor": -1.0, "sed": -1.0, "males": {"sin tocar": true}}
var global_position := Vector3.ZERO
var velocity := Vector3.ZERO


func _init(id: int, casillas: Array, pos: Vector3) -> void:
	quien = id
	global_position = pos
	inventario = Inventario.new(maxi(1, casillas.size()))
	for i in casillas.size():
		inventario.casillas[i] = null if casillas[i] == null else casillas[i].duplicate()
