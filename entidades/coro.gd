extends "res://entidades/guardian.gd"
# El Coro, lo que defiende el Corazón. Solo despierta si decides llevarte su energía.


func puede_salir() -> bool:
	return mundo.historia.eleccion in ["volver", "dominar"]


func hundido() -> float:
	return 0.0


func texto_protegido() -> String:
	return Texto.de("jefe.canta")


func morir() -> void:
	mundo.fauna.coro_vencido = true
	mundo.fauna.retirar(self)
