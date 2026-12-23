extends RefCounted
# Las recetas (datos/recetas.json) y las reglas para fabricar.
# Una receta tiene: qué da, sus ingredientes, la estación necesaria ("manos" no necesita ninguna)
# y los objetos que, al llevarlos encima, la desbloquean.

const Objetos := preload("res://sistemas/objetos.gd")
const Inventario := preload("res://sistemas/inventario.gd")

const Texto := preload("res://nucleo/texto.gd")
const ESTACIONES := ["manos", "mesa", "hoguera"]

static var _datos := {}


static func todas() -> Dictionary:
	if _datos.is_empty():
		var f := FileAccess.open("res://datos/recetas.json", FileAccess.READ)
		_datos = JSON.parse_string(f.get_as_text())
	return _datos


static func ingredientes_texto(id: String) -> String:
	var partes: PackedStringArray = []
	for ing in todas()[id]["ingredientes"]:
		partes.append("%d %s" % [todas()[id]["ingredientes"][ing], Objetos.en_frase(ing)])
	return ", ".join(partes)


# Las recetas que se desbloquean por tener algún objeto encima y que aún no se conocen.
static func nuevas(conocidas: Dictionary, inv) -> Array:
	var lista := []
	for id in todas():
		if conocidas.has(id):
			continue
		for t in todas()[id]["desbloqueo"]:
			if inv.contar(t) > 0:
				lista.append(id)
				break
	return lista


# "" si se puede fabricar ahora; si no, por qué no. "estaciones" son los tipos de estación a tu alcance.
static func motivo(id: String, inv, estaciones: Array) -> String:
	var r: Dictionary = todas()[id]
	if r["estacion"] != "manos" and not inv.infinito and not r["estacion"] in estaciones:
		return Texto.de("fabricar.junto_a", Texto.de("estacion." + r["estacion"]))
	var faltan: PackedStringArray = []
	for ing in r["ingredientes"]:
		var falta: int = r["ingredientes"][ing] - inv.contar(ing)
		if falta > 0:
			faltan.append("%d %s" % [falta, Objetos.en_frase(ing)])
	if not faltan.is_empty():
		return Texto.de("fabricar.faltan", ", ".join(faltan))
	var prueba := Inventario.new(inv.casillas.size(), inv.peso_max)
	prueba.casillas = inv.casillas.duplicate(true)
	prueba.infinito = inv.infinito
	for ing in r["ingredientes"]:
		prueba.quitar(ing, r["ingredientes"][ing])
	if prueba.cuanto_cabe(id, r["da"]) < r["da"]:
		return Texto.de("fabricar.no_cabe")
	return ""


# Fabrica si se puede. Devuelve {"ok": bool, "texto": String}. Si falla no se gasta nada.
static func fabricar(id: String, inv, estaciones: Array) -> Dictionary:
	var por_que := motivo(id, inv, estaciones)
	if por_que != "":
		return {"ok": false, "texto": por_que}
	var r: Dictionary = todas()[id]
	for ing in r["ingredientes"]:
		inv.quitar(ing, r["ingredientes"][ing])
	inv.anadir(id, r["da"])
	return {"ok": true, "texto": Texto.de("fabricar.hecho_ropa" if Objetos.hueco(id) != "" else "fabricar.hecho", Objetos.nombre(id))}
