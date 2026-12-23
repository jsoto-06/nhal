extends Node
# Integridad: que el mundo se genere igual que siempre y que una partida guardada se cargue entera.
#   godot --headless --path . res://pruebas/integridad.tscn                      comprueba
#   godot --headless --path . res://pruebas/integridad.tscn -- --grabar          anota la huella (solo a propósito)
#   godot --headless --path . res://pruebas/integridad.tscn -- --partida=RUTA    además lee esa partida, sin escribir en ella

const Mundo := preload("res://mundo/mundo.gd")
const Jugador := preload("res://entidades/jugador.gd")
const Trozo := preload("res://mundo/trozo.gd")
const Guardado := preload("res://nucleo/guardado.gd")
const HUELLAS := "res://pruebas/datos/huella_mundo.json"
const PARTIDA := "res://pruebas/datos/partida_referencia.sav"
const SEMILLAS := [1, 7, 12345]

var _fallos := 0


func _ready() -> void:
	Reloj.activo = false
	var args := OS.get_cmdline_user_args()
	var grabar := "--grabar" in args
	var ahora := {}
	for s in SEMILLAS:
		ahora[str(s)] = _huella(s)
	if grabar:
		var f := FileAccess.open(HUELLAS, FileAccess.WRITE)
		f.store_string(JSON.stringify(ahora, "\t"))
		print("Huella anotada: ", ahora)
	else:
		var antes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HUELLAS))
		for s in ahora:
			_comprobar(antes.get(s) == ahora[s], "el mundo de la semilla %s se genera igual" % s)

	_partida(PARTIDA)
	for a in args:
		if a.begins_with("--partida="):
			_partida(a.trim_prefix("--partida="))
	print("INTEGRIDAD: todo bien" if _fallos == 0 else "INTEGRIDAD: %d FALLOS" % _fallos)
	get_tree().quit(1 if _fallos > 0 else 0)


func _comprobar(bien: bool, que: String) -> void:
	print(("  bien  " if bien else "  MAL   ") + que)
	if not bien:
		_fallos += 1


func _mundo(semilla: int) -> Node3D:
	var m := Mundo.new()
	m.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(m)
	m.iniciar(semilla)
	return m


# Todo lo que genera el mundo: suelo, árboles, rocas, recogibles (con su orden) y lugares de la historia.
func _huella(semilla: int) -> String:
	var m := _mundo(semilla)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	for z in 16:
		for x in 16:
			h.update(var_to_bytes(Trozo.generar(m.terreno, x, z)))
	h.update(var_to_bytes([m.historia.lugares, m.terreno.punto_inicial()]))
	remove_child(m)
	m.free()
	return h.finish().hex_encode()


func _partida(ruta: String) -> void:
	var f := FileAccess.open(ruta, FileAccess.READ)
	_comprobar(f != null, "se puede abrir " + ruta.get_file())
	if f == null:
		return
	var d: Dictionary = f.get_var()
	var m := _mundo(d["semilla"])
	Guardado.aplicar_mundo(d, m)
	m.generar_sincrono(d["jugador"]["pos"], 2)
	var j := Jugador.new()
	j.mundo = m
	j.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(j)
	m.jugador = j
	Guardado.aplicar_jugador(d, m, j)
	var d2: Dictionary = Guardado._recoger(m, j)  # lo que se guardaría ahora mismo
	for k in d:
		var a = d[k]
		var b = d2.get(k)
		if k == "cosas" or k == "animales":
			a = a.map(func(x): return var_to_str(x))
			b = b.map(func(x): return var_to_str(x))
			a.sort()
			b.sort()
		if k == "jugador" and not a.has("equipo"):  # de antes de la ropa: las prendas pasan de la mochila a los huecos
			a = a.duplicate()
			a["casillas"] = _cosas_de(a["casillas"])
			b["casillas"] = _cosas_de(b["casillas"] + b["equipo"])
			b.erase("equipo")
		_comprobar(_igual(a, b), "%s: se conserva «%s»" % [ruta.get_file(), k])
	print("    (%d piezas, %d retirados, %d cosas)" % [d["piezas"].size(), d["mundo"]["retirados"].size(), d["cosas"].size()])
	remove_child(j)
	j.free()
	remove_child(m)
	m.free()


static func _cosas_de(casillas: Array) -> Array:
	var lista := casillas.filter(func(c): return c != null).map(func(c): return var_to_str(c))
	lista.sort()
	return lista


# Como ==, pero tolerando el redondeo de los números con decimales.
func _igual(a, b) -> bool:
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(k): return b.has(k) and _igual(a[k], b[k]))
	if a is Array and b is Array:
		return a.size() == b.size() and range(a.size()).all(func(i): return _igual(a[i], b[i]))
	if a is float and b is float:
		return is_equal_approx(a, b)
	if a is Vector3 and b is Vector3:
		return a.is_equal_approx(b)
	if a is Vector2 and b is Vector2:
		return a.is_equal_approx(b)
	return typeof(a) == typeof(b) and a == b
