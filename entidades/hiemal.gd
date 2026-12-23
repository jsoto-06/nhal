extends "res://entidades/guardian.gd"
# Hiemal, el guardián de las Cumbres. Mientras pelea trae una ventisca: sin abrigo bueno o fuego, el frío mata.


func puede_salir() -> bool:
	return mundo.historia.misiones.hechos.has("sello")


func hundido() -> float:
	return 0.0


func texto_protegido() -> String:
	return Texto.de("jefe.ventisca")


func morir() -> void:
	mundo.fauna.hiemal_vencido = true
	mundo.fauna.retirar(self)
	var i := 0
	for id in info["botin"]:
		mundo.tirar(id, info["botin"][id], global_position + Vector3(i * 0.8, 0, 0))
		i += 1
