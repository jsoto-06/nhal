extends Node
# Los tutoriales con tres jugadores, cada uno en su juego (probar_tutoriales_red.sh los lanza):
#   -- --quien=0 (anfitrión), 1 o 2 (invitados)  --avisos=<carpeta para esperarse unos a otros>

const Guardado := preload("res://nucleo/guardado.gd")
const Tutorial := preload("res://interfaz/tutorial.gd")
var _mal := 0
var _quien := 0
var _avisos := ""
var _p
var _t


func _ver(que: String, bien: bool) -> void:
	print("  %s  jugador %d: %s" % ["bien" if bien else "MAL", _quien, que])
	if not bien:
		_mal += 1


func _hasta(condicion: Callable, segundos := 60.0) -> bool:
	var fin := Time.get_ticks_msec() + int(segundos * 1000)
	while Time.get_ticks_msec() < fin:
		if condicion.call():
			return true
		await get_tree().process_frame
	return false


func _avisar(que: String) -> void:
	FileAccess.open("%s/%s_%d" % [_avisos, que, _quien], FileAccess.WRITE)


# Espera a que los demás hayan avisado de lo mismo.
func _esperar(que: String, quienes: Array) -> void:
	if not await _hasta(func(): return quienes.all(func(q): return FileAccess.file_exists("%s/%s_%d" % [_avisos, que, q]))):
		_ver("no llega «%s» de %s" % [que, quienes], false)


func _juntos(que: String) -> void:
	_avisar(que)
	await _esperar(que, [0, 1, 2])


# Deja pasar el tiempo de los tutoriales sin esperar de verdad.
func _pasar(segundos: float) -> void:
	for i in ceili(segundos / 0.1):
		_t._process(0.1)


# Solo queda por ver lo que se dice.
func _solo(ids: Array) -> void:
	for id in Tutorial.datos():
		_t.vistos[id] = "visto"
	for id in ids:
		_t.vistos.erase(id)
	_t._ya.clear()
	_t.actual = ""
	_t._descanso = 0.0
	_t._sin_dano = 100.0


func _guardado(id: String) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(Tutorial.ruta)
	return cfg.has_section_key("tutoriales", id)


func _entrar() -> bool:
	_p.red.unirse("127.0.0.1")
	var dentro := await _hasta(func(): return _p.jugador != null and _p.red.jugador != null and not _p.red.avatares.is_empty())
	_t = _p.interfaz.tutorial
	return dentro


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quien="):
			_quien = int(a.substr(8))
		elif a.begins_with("--avisos="):
			_avisos = a.substr(9)
	Guardado.ruta = "user://pruebas_tuto_red.sav"
	Guardado.borrar()
	DirAccess.remove_absolute(Tutorial.ruta)
	_p = load("res://principal.tscn").instantiate()
	add_child(_p)
	await get_tree().process_frame
	if _quien == 0:
		await _p.empezar_partida(4321)
		_p.interfaz.dialogo.cerrar()
		_p.mundo.fauna.automatica = false
		_p._abrir_red(true)
		_t = _p.interfaz.tutorial
		_avisar("abierta")
	else:
		await _esperar("abierta", [0])
		_ver("entra en la partida", await _entrar())
	if _p.jugador == null:
		get_tree().quit(1)
		return
	_p.jugador.set_physics_process(false)
	_ver("están los tres", await _hasta(func(): return _p.red.avatares.size() == 2))
	await _juntos("dentro")
	await _cada_uno_lo_suyo()
	await _companero()
	await _guia_abierta()
	await _volver()
	print("TUTORIALES_RED %d: %s" % [_quien, "todo bien" if _mal == 0 else "%d MAL" % _mal])
	await _juntos("fin")
	_p.red.cerrar()
	get_tree().quit()


func _cada_uno_lo_suyo() -> void:
	Tutorial.activos = true
	_t._descanso = 0.0
	_t._sin_dano = 100.0
	_pasar(1.0)
	_ver("empieza por su propia introducción", _t.vistos.is_empty() and _t.actual == "moverse" and _t.visible)
	Tutorial.activos = false
	_solo(["madera"])
	Tutorial.activos = true
	_p.jugador.inventario.casillas.fill(null)
	await _juntos("introduccion")
	# La madera la descubre solo el jugador 1
	if _quien == 1:
		_p.jugador.inventario.anadir("madera", 1)
		_pasar(1.0)
		_ver("encuentra madera y ve su guía", _t.actual == "madera" and _t.visible)
		_ver("que no detiene su juego", not get_tree().paused and not _p.jugador.ui_abierta)
		var donde: Array = _p.red.avatares.values().map(func(a): return a.global_position)
		_avisar("madera")
		_ver("y con la ficha puesta ve andar a los demás", await _hasta(func(): return range(2).any(func(i): return _p.red.avatares.values()[i].global_position.distance_to(donde[i]) > 1.5), 10.0) and _t.actual == "madera")
		await _esperar("madera_no", [0, 2])
		_pasar(20.0)
		_ver("y queda en su historial", _t.vistos.get("madera") == "visto" and _guardado("madera"))
	else:
		await _esperar("madera", [1])
		_p.jugador.global_position += Vector3(0, 0.2, 2.5 if _quien == 2 else 0.0)
		await get_tree().create_timer(1.0).timeout
		_pasar(5.0)
		_ver("no le sale la guía de otro", _t.actual == "" and not _t.visible)
		_ver("ni se le apunta", not _t.vistos.has("madera") and not _guardado("madera"))
		_avisar("madera_no")
	await _juntos("madera_fin")


# Un animal domesticado: la guía es para su dueño, no para quien pasa cerca.
func _companero() -> void:
	_solo(["companero"])
	var troton
	if _quien == 0:
		troton = _p.mundo.fauna.crear("troton", _p.jugador.global_position + Vector3(4, 0, 0))
		troton.domesticar()
		_avisar("del_anfitrion")
	await _esperar("del_anfitrion", [0])
	_ver("ve el animal domesticado", await _hasta(func(): return _p.mundo.fauna.animales.any(func(a): return a.domado)))
	_pasar(1.0)
	_ver("la guía del compañero solo la ve su dueño", (_t.actual == "companero") == (_quien == 0))
	await _juntos("companero")
	if _quien == 1:
		FileAccess.open(_avisos + "/numero", FileAccess.WRITE).store_string(str(_p.jugador.quien_soy()))
		_avisar("numero")
	await _esperar("numero", [1])
	_solo(["companero"])
	if _quien == 0:
		troton.dueno = int(FileAccess.get_file_as_string(_avisos + "/numero"))
	await _hasta(func(): return _p.mundo.fauna.animales.any(func(a): return a.domado and a.dueno == int(FileAccess.get_file_as_string(_avisos + "/numero"))), 20.0)  # lo que tarde en llegar
	_pasar(1.0)
	_ver("y si es del jugador 1, solo él", (_t.actual == "companero") == (_quien == 1))
	await _juntos("companero_fin")


# El anfitrión se pone a leer la guía en la pausa: para los demás, la partida sigue.
func _guia_abierta() -> void:
	Tutorial.activos = false
	if _quien == 0:
		_p._alternar_pausa()
		_p.interfaz.abrir_guia("pausa")
		_p.jugador.recibir_golpe(20.0, _p.jugador.global_position + Vector3.RIGHT, "prueba")
		_ver("abre la guía, y mientras lee no le hacen daño", get_tree().paused and _p.interfaz._pantallas["guia"].visible and _p.jugador.cuerpo.salud > 95.0)
		var hora: float = Reloj.hora
		_avisar("leyendo")
		await _esperar("sigue", [1, 2])
		_ver("el reloj del mundo no se para", Reloj.hora > hora)
		_p._alternar_pausa()
		_ver("y al cerrarla sigue jugando", not get_tree().paused)
	else:
		await _esperar("leyendo", [0])
		if _quien == 1:  # su trotón le sigue aunque el anfitrión esté leyendo
			var suyo: Array = _p.mundo.fauna.animales.filter(func(a): return a.domado)
			var de: Vector3 = suyo[0].global_position
			_p.jugador.global_position += Vector3(14, 0.5, 0)
			_ver("su animal le sigue mientras el anfitrión lee la guía", await _hasta(func(): return is_instance_valid(suyo[0]) and suyo[0].global_position.distance_to(de) > 3.0, 25.0))
		_avisar("sigue")
	await _juntos("guia_fin")
	Tutorial.activos = true


# Salir y volver a entrar: cada uno conserva lo suyo.
func _volver() -> void:
	if _quien == 0:
		await _esperar("vuelto", [1, 2])
		return
	_solo(["madera"] if _quien == 2 else [])
	_t.guardar()
	_p._salir_al_menu()
	await get_tree().create_timer(2.0 + _quien).timeout
	_ver("sale y vuelve a entrar", await _entrar())
	await _hasta(func(): return _p.red._devuelto, 20.0)
	_t.cargar()
	_ver("conserva su historial, no el de otro", _t.vistos.has("madera") == (_quien == 1) and _t.vistos.has("moverse"))
	_t._ya.clear()
	_t._descanso = 0.0
	_t._sin_dano = 100.0
	_p.jugador.inventario.anadir("madera", 1)
	_pasar(1.0)
	_ver("la madera se explica solo a quien le faltaba", (_t.actual == "madera") == (_quien == 2))
	_avisar("vuelto")
