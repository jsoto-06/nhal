extends Node
# Comprueba que el mapa del fondo del agua coincide con el suelo y se rehace al alejarse.

const Terreno := preload("res://mundo/terreno.gd")
const Mar := preload("res://arte/mar.gd")

var _bien := true


func _ready() -> void:
	var mar := Mar.new()
	add_child(mar)
	mar.crear(Terreno.new(12345))
	var p: Vector3 = mar.terreno.punto_inicial()
	var antes := Time.get_ticks_msec()
	mar.seguir(p, 0.0)
	print("  primer mapa: %d ms" % (Time.get_ticks_msec() - antes))
	_ver("el mapa coincide con el suelo", _coincide(mar))
	var lejos := p + Vector3(100, 0, 0)
	for i in 600:
		mar.seguir(lejos, 0.0)
		if mar.centro_mapa.distance_to(Vector2(lejos.x, lejos.z)) <= Mar.MARGEN:
			break
		await get_tree().process_frame
	_ver("al alejarse se rehace alrededor", mar.centro_mapa.distance_to(Vector2(lejos.x, lejos.z)) <= Mar.MARGEN and _coincide(mar))
	print("MAR: ", "todo bien" if _bien else "MAL")
	get_tree().quit(0 if _bien else 1)


func _coincide(mar) -> bool:
	for c in [Vector2i(0, 0), Vector2i(128, 128), Vector2i(256, 40)]:
		var mundo: Vector2 = mar.centro_mapa + Vector2(c) - Vector2.ONE * (Mar.LADO / 2)
		if absf(mar.imagen.get_pixelv(c).r - mar.terreno.altura(mundo.x, mundo.y)) > 0.001:
			return false
	return true


func _ver(que: String, ok: bool) -> void:
	_bien = _bien and ok
	print("  %s  %s" % ["bien" if ok else "MAL ", que])
