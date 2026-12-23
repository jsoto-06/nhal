extends "res://sistemas/inventario.gd"
# Superdios: una casilla con cada cosa del juego, que nunca se gasta. La última, vacía, sirve para tirar lo que sobre.


func _init() -> void:
	super(Objetos.ids().size() + 1)
	infinito = true
	cambiado.connect(_rellenar)
	_rellenar()


# Materiales, herramientas y armas, lo que se coloca, comida y remedios, y al final la ropa.
static func orden() -> Array:
	var grupos := [[], [], [], [], []]
	for id in Objetos.ids():
		var i: Dictionary = Objetos.info(id)
		grupos[4 if i.has("hueco") else (3 if i.has("usar") else (2 if i.has("colocable") else (1 if i.has("arma") or i.has("martillo") else 0)))].append(id)
	return grupos[0] + grupos[1] + grupos[2] + grupos[3] + grupos[4]


# Lo que se saca vuelve a estar, y lo que se deja dentro desaparece.
func _rellenar() -> void:
	casillas.fill(null)
	var todo := orden()
	for i in todo.size():
		casillas[i] = {"id": todo[i], "n": Objetos.apila(todo[i])}
		if Objetos.durabilidad(todo[i]) > 0:
			casillas[i]["d"] = Objetos.durabilidad(todo[i])
