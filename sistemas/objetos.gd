extends RefCounted
# El catálogo de objetos. Los datos viven en datos/objetos.json: añadir un objeto es añadir una línea allí
# y su nombre ("objeto." + id) en idiomas/.
# "talar" y "picar" son la fuerza de cada golpe con esa herramienta. Sin herramienta, las manos talan con 1 y no pican.

# Lo que hace la ropa puesta ("ropa" en objetos.json), en puntos: [unidad, tope entre todas las prendas].
# frio: lo que abriga. sol: la sed que ahorra en el desierto (en negativo, la que añade). lluvia y golpes: la parte
# que no te llega. insectos: las picaduras que evita en el pantano. arena: lo que para de una tormenta de arena.
# carga: kilos de más en la mochila. aguante: lo que se recupera de más deprisa. caidas: el golpe que amortigua.
# luz: metros que alumbra.
const EFECTOS := {"frio": ["", 1000.0], "sol": ["%", 100.0], "lluvia": ["%", 90.0], "golpes": ["%", 60.0], "insectos": ["%", 100.0],
	"arena": ["%", 100.0], "carga": [" kg", 1000.0], "aguante": ["%", 100.0], "caidas": ["%", 100.0], "luz": [" m", 20.0]}

# Los tintes para la ropa: [cuál, color, con qué se hace, cuántos hacen falta]. El 0 es su color de siempre.
# En la casilla de una prenda, "d" es su tinte (en una herramienta es lo que le queda): así viaja y se guarda igual.
const TINTES := [["", Color("8fa39b"), "", 0], ["rojo", Color(0.62, 0.1, 0.07), "seta_roja", 3], ["ocre", Color(0.85, 0.5, 0.12), "corteza", 3],
	["verde", Color(0.2, 0.4, 0.14), "fibra", 10], ["azul", Color(0.1, 0.32, 0.66), "cristal", 1], ["morado", Color(0.42, 0.12, 0.45), "baya", 6],
	["blanco", Color(1.0, 0.97, 0.9), "hueso", 2], ["negro", Color(0.09, 0.09, 0.1), "carbon", 2]]

const Texto := preload("res://nucleo/texto.gd")
const MANOS := {"talar": 1, "picar": 0}

static var _datos := {}


static func info(id: String) -> Dictionary:
	if _datos.is_empty():
		var f := FileAccess.open("res://datos/objetos.json", FileAccess.READ)
		_datos = JSON.parse_string(f.get_as_text())
	return _datos.get(id, {})


# Todos los identificadores del catálogo.
static func ids() -> Array:
	info("")
	return _datos.keys()


static func existe(id: String) -> bool:
	return not info(id).is_empty()


static func nombre(id: String) -> String:
	return Texto.de("objeto." + id) if existe(id) else id


# El nombre dentro de una frase ("3 de piedra").
static func en_frase(id: String) -> String:
	return Texto.seguido(nombre(id))


static func peso(id: String) -> float:
	return info(id).get("peso", 0.0)


static func apila(id: String) -> int:
	return info(id).get("apila", 1)


static func durabilidad(id: String) -> int:
	return info(id).get("durabilidad", 0)


# Cómo golpea lo que llevas en la mano (con "" o algo que no es un arma, los puños).
static func arma(id: String) -> Dictionary:
	return info(id).get("arma", {"dano": 4, "alcance": 1.8})


static func es_arma(id: String) -> bool:
	return info(id).has("arma")


# Lo que pasa al usar un objeto (comer, beber, curar), o {} si no se usa así.
static func uso(id: String) -> Dictionary:
	return info(id).get("usar", {})


# Qué se puede colocar en el mundo ("hoguera", "mesa", "cofre"), o "" si el objeto no se coloca.
static func colocable(id: String) -> String:
	return info(id).get("colocable", "")


# En qué hueco se pone, si es ropa ("torso", "espalda"...), o "" si no se puede vestir.
static func hueco(id: String) -> String:
	return info(id).get("hueco", "")


static func efecto(id: String, que: String) -> float:
	return info(id).get("ropa", {}).get(que, 0.0)


# El tinte de lo que hay en una casilla (0: ninguno, o no es ropa).
static func tinte(c) -> int:
	return clampi(int(c.get("d", 0)), 0, TINTES.size() - 1) if c != null and hueco(c["id"]) != "" else 0


# Lo que suman varias prendas, sin pasar del tope.
static func sumar(prendas: Array, que: String) -> float:
	var total := 0.0
	for id in prendas:
		total += efecto(id, que)
	return clampf(total, -EFECTOS[que][1], EFECTOS[que][1])


static func con_signo(que: String, cuanto: float) -> String:
	var unidad: String = EFECTOS[que][0]
	return "%s%d%s" % ["+" if cuanto > 0.0 else "", roundi(cuanto), Texto.de("formato.por_ciento") if unidad == "%" else unidad]


# "Abriga +25 · Contra el sol -25 %", o "" si no es ropa.
static func efectos_texto(id: String) -> String:
	var partes := PackedStringArray()
	for que in EFECTOS:
		if efecto(id, que) != 0.0:
			partes.append("%s %s" % [Texto.de("efecto." + que), con_signo(que, efecto(id, que))])
	return " · ".join(partes)


# El dibujo del objeto (arte/iconos/<id>.png, hecho con pruebas/hacer_iconos.tscn), o null si aún no tiene.
static func icono(id: String) -> Texture2D:
	var ruta := "res://arte/iconos/%s.png" % id
	return load(ruta) if ResourceLoader.exists(ruta) else null


static func color(id: String) -> Color:
	return Color(info(id).get("color", "#ffffff"))


# Fuerza de golpe de lo que lleves en la mano: la herramienta si es una, o las manos.
static func herramienta(id: String) -> Dictionary:
	var i := info(id)
	if i.has("talar") or i.has("picar"):
		return {"talar": i.get("talar", 0), "picar": i.get("picar", 0)}
	return MANOS
