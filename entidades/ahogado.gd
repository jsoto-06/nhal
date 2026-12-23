extends "res://entidades/guardian.gd"
# El Ahogado, el guardián del pantano. Despierta al examinar el nodo. Cada golpe suyo que te alcanza
# infecta, y de vez en cuando se sumerge (entonces no se le puede herir).


func puede_salir() -> bool:
	return mundo.historia.misiones.hechos.has("nodo")


func golpear(j) -> void:
	j.recibir_golpe(info["dano"], global_position, especie, "infeccion")


func hundido() -> float:
	return 1.7


func texto_protegido() -> String:
	return Texto.de("jefe.sumergido")


func morir() -> void:
	mundo.fauna.ahogado_vencido = true
	mundo.fauna.retirar(self)
	var i := 0
	for id in info["botin"]:
		mundo.tirar(id, info["botin"][id], global_position + Vector3(i * 0.8, 0, 0))
		i += 1
