extends Node
# Las pruebas que pedía el encargo de los tutoriales, jugadas de verdad: con el reloj normal, teclas y talando un árbol.
# La 7 (varios jugadores) está en probar_tutoriales_red.sh. Necesita ventana y se lanza dos veces, para cerrar y abrir el juego:
#   godot --path . --resolution 1280x720 res://pruebas/obligatorias.tscn -- --vez=1 [--salida=<carpeta>]   y luego --vez=2

const Guardado := preload("res://nucleo/guardado.gd")
const Tutorial := preload("res://interfaz/tutorial.gd")
const Trozo := preload("res://mundo/trozo.gd")
var _mal := 0
var _p
var _j
var _t


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


func _hasta(condicion: Callable, segundos := 10.0) -> bool:
	var fin := Time.get_ticks_msec() + int(segundos * 1000)
	while Time.get_ticks_msec() < fin:
		if condicion.call():
			return true
		await get_tree().process_frame
	return false


func _tecla(k: int, abajo: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k as Key
	e.pressed = abajo
	Input.parse_input_event(e)


func _dar(k: int) -> void:
	_tecla(k, true)
	await get_tree().create_timer(0.1).timeout
	_tecla(k, false)
	await get_tree().create_timer(0.1).timeout


func _foto(nombre: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			await get_tree().create_timer(0.8).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.substr(9) + "/prueba_%s.png" % nombre)


# Se pone delante del árbol o la planta más cercanos y mantiene la tecla hasta tener lo que da.
func _recoger(tipo: int, cosa: String) -> bool:
	var tenia: int = _j.inventario.contar(cosa)
	var cerca := []
	for t in _p.mundo.trozos.values():
		var r: PackedFloat32Array = t.recolectables
		for k in range(r.size() / 9):
			if int(r[k * 9]) == tipo and not _p.mundo.retirados.has(Vector3i(t.cx, t.cz, k)):
				cerca.append(Vector3(r[k * 9 + 1], r[k * 9 + 2], r[k * 9 + 3]))
	cerca.sort_custom(func(a, b): return a.distance_to(_j.global_position) < b.distance_to(_j.global_position))
	for q in cerca.slice(0, 6):
		for lado in 4:
			var d := Vector3.BACK.rotated(Vector3.UP, lado * TAU / 4.0) * 1.3
			var en: Vector3 = q + d
			if _p.mundo.terreno.altura(en.x, en.z) < 0.5:
				continue
			_j.global_position = Vector3(en.x, _p.mundo.terreno.altura(en.x, en.z) + 0.1, en.z)
			_j.velocity = Vector3.ZERO
			_j.mirar(atan2(d.x, d.z), -0.3)
			await get_tree().create_timer(0.3).timeout
			if _j.objetivo.get("tipo", -1) != tipo:
				continue
			_tecla(KEY_E, true)
			await _hasta(func(): return _j.inventario.contar(cosa) > tenia, 25.0)
			_tecla(KEY_E, false)
			return _j.inventario.contar(cosa) > tenia
	return false


func _boton(padre: Node, texto: String) -> Button:
	for b in padre.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and tr(b.text).begins_with(texto):
			return b
	return null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().unfocusable = true  # ni molesta ni la molestan
	seed(7)
	Guardado.ruta = "user://pruebas.sav"  # la que pone el juego en las pruebas
	Tutorial.activos = true
	var vez := 2 if "--vez=2" in OS.get_cmdline_user_args() else 1
	if vez == 1:
		Guardado.borrar()
		DirAccess.remove_absolute(Tutorial.ruta)
	_p = load("res://principal.tscn").instantiate()
	add_child(_p)
	await get_tree().process_frame
	_boton(_p.interfaz, "Nueva partida" if vez == 1 else "Continuar").pressed.emit()
	await _hasta(func(): return _p.jugador != null and _p.interfaz._hud.visible, 40.0)
	_j = _p.jugador
	_t = _p.interfaz.tutorial
	_p.mundo.fauna.automatica = false
	_p.mundo.clima_automatico = false
	if vez == 1:
		await _primera()
	else:
		await _segunda()
	print("OBLIGATORIAS %d: %s" % [vez, "todo bien" if _mal == 0 else "%d MAL" % _mal])
	get_tree().quit()


func _primera() -> void:
	await get_tree().create_timer(3.0).timeout
	_ver("mientras habla MERA no sale ninguna", _p.interfaz.dialogo.visible and _t.actual == "")
	for i in 20:
		if _p.interfaz.dialogo.visible:
			await _dar(KEY_ENTER)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ver("1. una partida nueva empieza por la introducción", await _hasta(func(): return _t.actual == "moverse" and _t.visible))
	await _foto("1_introduccion")
	var de: Vector3 = _j.global_position
	_tecla(KEY_W, true)
	_ver("8. con la ficha puesta se anda", await _hasta(func(): return _j.global_position.distance_to(de) > 0.5, 5.0) and _t.visible)
	_tecla(KEY_W, false)
	for a in [["izquierda", KEY_A], ["retroceder", KEY_S], ["derecha", KEY_D]]:  # hasta que se encienda: con el ordenador cargado hay tirones
		_tecla(a[1], true)
		await _hasta(func(): return _t._usadas.has(a[0]) or _t.actual != "moverse", 3.0)
		_tecla(a[1], false)
	await _hasta(func(): return _t._visible_t > 2.2, 5.0)  # más deprisa que eso no cuenta como vista, sino como sabida
	_j.mirar(_j.mirada().x + 0.5, -0.2)
	_ver("   y al hacer lo que pide se quita sola (%s)" % [_t._usadas.keys()], await _hasta(func(): return _t.vistos.get("moverse") == "visto", 3.0))
	_ver("   la siguiente llega con calma", _t.actual == "" and await _hasta(func(): return _t.actual == "correr", 12.0))
	# El resto de la introducción ya se prueba en tutoriales.tscn: aquí, a los descubrimientos
	for id in Tutorial.datos():
		if not id in ["madera", "fibra", "piedra"]:
			_t.vistos[id] = "visto"
	_t._quitar()
	_t._descanso = 0.0
	_ver("   se tala un árbol", await _recoger(Trozo.T_ARBOL, "madera"))
	_ver("2. la primera madera trae su guía", await _hasta(func(): return _t.actual == "madera" and _t.visible, 5.0))
	await _foto("2_madera")
	var golpes: int = _j._modelo.golpes
	_j.atacar(false)
	_ver("8. con ella puesta se puede golpear, y nada se detiene", _j._modelo.golpes > golpes and not get_tree().paused and not _j.ui_abierta)
	await get_tree().create_timer(2.0).timeout
	await _dar(KEY_ENTER)
	_ver("   con Intro se cierra y queda apuntada", _t.vistos.get("madera") == "visto" and not _t.visible)
	_t._descanso = 0.0
	_ver("   se tala otro árbol", await _recoger(Trozo.T_ARBOL, "madera"))
	_ver("3. la segunda madera no repite nada", not await _hasta(func(): return _t.actual != "", 6.0))
	_ver("   se corta una planta", await _recoger(Trozo.T_FIBRA, "fibra"))
	_ver("5. un descubrimiento nuevo trae una guía nueva", await _hasta(func(): return _t.actual == "fibra" and _t.visible, 5.0))
	await _foto("5_fibra")
	await get_tree().create_timer(1.8).timeout
	await _dar(KEY_ENTER)
	await _consultar()
	_boton(_p.interfaz, "Guardar y volver").pressed.emit()
	await get_tree().create_timer(0.5).timeout
	_ver("   la partida queda guardada", Guardado.existe())


# 6: desde la pausa se vuelve a leer lo descubierto, y no se destripa lo demás.
func _consultar() -> void:
	await _dar(KEY_ESCAPE)
	_boton(_p.interfaz, "Guía de supervivencia").pressed.emit()
	await get_tree().process_frame
	var g = _p.interfaz.guia_menu
	var leidas := 0
	for id in Tutorial.datos():
		if _t.se_puede_leer(id):
			g.elegir(Tutorial.datos()[id]["categoria"])
			g.leer(id)
			await get_tree().process_frame
			var textos: Array = g._detalle.find_children("*", "Label", true, false).map(func(l): return l.text)
			if tr("tutorial." + id) in textos.map(func(t): return tr(t)) and _t.texto_de(id) in textos:
				leidas += 1
			else:
				_ver("%s se puede volver a leer" % id, false)
	_ver("6. se puede volver a leer cualquiera de las vistas (%d)" % leidas, leidas > 50)
	_ver("   la piedra, aún sin descubrir, no aparece", not _t.se_puede_leer("piedra"))
	g.elegir("recoleccion")
	g.leer("madera")
	await _foto("6_guia")
	await _dar(KEY_ESCAPE)


func _segunda() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ver("4. al cerrar y abrir el juego se conserva el historial", _t.vistos.get("moverse") == "visto" and _t.vistos.get("madera") == "visto" and _t.vistos.get("fibra") == "visto")
	_ver("   y no se vuelve a la introducción", not await _hasta(func(): return _t.actual != "", 6.0))
	_ver("   se tala otro árbol", await _recoger(Trozo.T_ARBOL, "madera"))
	_ver("3. ni la madera se repite otro día", not await _hasta(func(): return _t.actual != "", 5.0))
	_ver("   se coge una piedra", await _recoger(Trozo.T_PIEDRA, "piedra"))
	_ver("5. pero la piedra, que es nueva, sí trae la suya", await _hasta(func(): return _t.actual == "piedra" and _t.visible, 5.0))
	await _foto("4_otro_dia")
	Guardado.borrar()
