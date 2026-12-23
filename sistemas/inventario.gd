extends RefCounted
# Un inventario: casillas con montones de objetos y, si hay límite, un peso máximo.
# Lo usan la mochila del jugador y los cofres. Cada casilla es null o {"id": String, "n": int}.

signal cambiado

const Objetos := preload("res://sistemas/objetos.gd")

var casillas: Array = []
var peso_max := 0.0  # 0 = sin límite
var infinito := false  # Superdios: siempre hay de todo, nada se gasta y no pesa
var huecos: Array = []  # lo que llevas puesto: qué clase de prenda admite cada casilla (vacío: cualquier cosa)


func _init(num_casillas: int, limite := 0.0) -> void:
	casillas.resize(num_casillas)
	casillas.fill(null)
	peso_max = limite


func peso_total() -> float:
	var total := 0.0
	for c in casillas:
		if c != null:
			total += Objetos.peso(c["id"]) * c["n"]
	return total


func contar(id: String) -> int:
	if infinito:
		return 9999
	var total := 0
	for c in casillas:
		if c != null and c["id"] == id:
			total += c["n"]
	return total


# Cuántas unidades de las n pedidas se pueden meter, por sitio y por peso.
func cuanto_cabe(id: String, n: int) -> int:
	var tope := Objetos.apila(id)
	var sitio := 0
	for c in casillas:
		if c == null:
			sitio += tope
		elif c["id"] == id:
			sitio += tope - c["n"]
	var cabe := mini(n, sitio)
	if peso_max > 0.0 and not infinito and Objetos.peso(id) > 0.0:
		cabe = mini(cabe, int(floor((peso_max - peso_total() + 0.0001) / Objetos.peso(id))))
	return maxi(cabe, 0)


# Mete lo que quepa y devuelve cuántas unidades han sobrado.
# "desgaste" es la durabilidad que le queda a una herramienta que ya se usó (-1: nueva), o el tinte de una prenda.
func anadir(id: String, n: int, desgaste := -1) -> int:
	var resto := cuanto_cabe(id, n)
	var sobran := n - resto
	var tope := Objetos.apila(id)
	for i in casillas.size():
		var c = casillas[i]
		if resto > 0 and c != null and c["id"] == id and c["n"] < tope:
			var x := mini(resto, tope - c["n"])
			c["n"] += x
			resto -= x
	for i in casillas.size():
		if resto > 0 and casillas[i] == null:
			var x := mini(resto, tope)
			casillas[i] = {"id": id, "n": x}
			if Objetos.durabilidad(id) > 0:
				casillas[i]["d"] = desgaste if desgaste >= 0 else Objetos.durabilidad(id)
			elif desgaste > 0 and Objetos.hueco(id) != "":
				casillas[i]["d"] = desgaste  # su tinte
			resto -= x
	cambiado.emit()
	return sobran


# Quita n unidades; si no hay tantas, no quita nada y devuelve false.
func quitar(id: String, n: int) -> bool:
	if infinito:
		return true
	if contar(id) < n:
		return false
	for i in casillas.size():
		var c = casillas[i]
		if n > 0 and c != null and c["id"] == id:
			var x := mini(n, c["n"])
			c["n"] -= x
			n -= x
			if c["n"] == 0:
				casillas[i] = null
	cambiado.emit()
	return true


# Saca el montón entero de una casilla y lo devuelve ({} si estaba vacía).
func sacar_casilla(i: int) -> Dictionary:
	var c = casillas[i]
	if c == null:
		return {}
	casillas[i] = null
	cambiado.emit()
	return c


# Si se ha pasado de peso. Lo que ya iba pasado (al quitarse la mochila grande) se puede mover, pero no cargar más.
func _excede(antes: float) -> bool:
	return peso_max > 0.0 and not infinito and peso_total() > maxf(peso_max, antes) + 0.0001


# Si ese montón puede estar en esa casilla.
func admite(c, i: int) -> bool:
	return c == null or huecos.is_empty() or Objetos.hueco(c["id"]) == huecos[i]


# Arrastrar de la casilla i de a a la casilla j de b: se pasa a la casilla vacía, se junta con el mismo objeto
# hasta el tope del montón o se intercambian. Si algún lado se pasara de peso, no cambia nada.
static func mover(a, i: int, b, j: int) -> bool:
	if a == b and i == j:
		return false
	var antes_a: Array = a.casillas.duplicate(true)
	var antes_b: Array = b.casillas.duplicate(true)
	var origen = a.casillas[i]
	var destino = b.casillas[j]
	if origen == null or not b.admite(origen, j) or not a.admite(destino, i):
		return false
	var peso_a: float = a.peso_total()
	var peso_b: float = b.peso_total()
	if destino == null:
		b.casillas[j] = origen
		a.casillas[i] = null
	elif destino["id"] == origen["id"] and Objetos.apila(origen["id"]) > 1:
		var x := mini(origen["n"], Objetos.apila(origen["id"]) - destino["n"])
		destino["n"] += x
		origen["n"] -= x
		if origen["n"] == 0:
			a.casillas[i] = null
	else:
		a.casillas[i] = destino
		b.casillas[j] = origen
	if a._excede(peso_a) or b._excede(peso_b):
		a.casillas = antes_a
		b.casillas = antes_b
		return false
	a.cambiado.emit()
	if a != b:
		b.cambiado.emit()
	return true


# Pasa lo que quepa del montón de una casilla al otro inventario. Devuelve cuántas unidades se han pasado.
static func trasladar(a, i: int, b) -> int:
	var c = a.casillas[i]
	if c == null:
		return 0
	if c.has("d"):  # las herramientas gastadas conservan su desgaste: se pasa la casilla entera
		for j in b.casillas.size():
			if b.casillas[j] == null and mover(a, i, b, j):
				return 1
		return 0
	var sobran: int = b.anadir(c["id"], c["n"])
	var pasadas: int = c["n"] - sobran
	if sobran == 0:
		a.casillas[i] = null
	else:
		c["n"] = sobran
	a.cambiado.emit()
	return pasadas
