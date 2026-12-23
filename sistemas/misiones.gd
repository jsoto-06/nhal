extends RefCounted
# Qué misiones llevas. Las cosas que haces se apuntan aunque lleguen antes de tiempo:
# la historia avanza en cuanto la misión actual ya está cumplida.

const Texto := preload("res://nucleo/texto.gd")

static var _datos := {}

var hechos := {}          # evento -> true
var paso := 0             # misión principal actual
var cumplidas := {}       # secundarias terminadas


static func datos() -> Dictionary:
	if _datos.is_empty():
		var f := FileAccess.open("res://datos/historia.json", FileAccess.READ)
		_datos = JSON.parse_string(f.get_as_text())
	return _datos


# La misión principal en curso, o {} si ya has terminado el acto.
func actual() -> Dictionary:
	var lista: Array = datos()["principales"]
	return lista[paso] if paso < lista.size() else {}


# Apunta que ha pasado algo. Devuelve los diálogos que toca enseñar ([quién, qué]).
func evento(nombre: String) -> Array:
	var lineas := []
	if hechos.has(nombre):
		return lineas
	hechos[nombre] = true
	if datos()["diarios"].has(nombre):
		lineas.append(datos()["diarios"][nombre])
	while not actual().is_empty() and hechos.has(actual()["id"]):
		lineas.append_array(actual()["al_cumplir"])
		paso += 1
	for s in datos()["secundarias"]:
		if not cumplidas.has(s["id"]) and s["eventos"].all(func(e): return hechos.has(e)):
			cumplidas[s["id"]] = true
			lineas.append_array(s["al_cumplir"])
	return lineas


# Las páginas del diario (tecla J).
func paginas() -> Array:
	var lista := []
	var a := actual()
	lista.append(["titulo.objetivo", "historia.terminada" if a.is_empty() else Texto.de("historia.pagina_objetivo", [Texto.de("mision." + a["id"]), Texto.de("objetivo." + a["id"])])])
	for s in datos()["secundarias"]:
		var n: int = s["eventos"].filter(func(e): return hechos.has(e)).size()
		lista.append(["titulo.secundaria", Texto.de("historia.pagina_secundaria", [Texto.de("mision." + s["id"]), Texto.de("objetivo." + s["id"]), n, s["eventos"].size()])])
	for d in datos()["diarios"]:
		if hechos.has(d):
			lista.append(datos()["diarios"][d])
	for grupo in ["estelas", "piezas", "voces"]:
		for e in datos()[grupo]:
			if hechos.has(e):
				lista.append(datos()[grupo][e])
	for f in datos()["finales"]:
		if hechos.has("fin_" + f):
			lista.append(datos()["finales"][f][-1])
	if hechos.has("inscripcion"):
		lista.append(datos()["inscripcion"])
	return lista
