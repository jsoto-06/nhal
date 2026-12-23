extends Node
# Recorre el juego de verdad, con su menú: Nueva partida, jugar un rato, pausa, opciones y salir al menú.
#   ..\godot\Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . -- --humo

const Guardado := preload("res://nucleo/guardado.gd")

var principal
var _fallos := 0
var _guardado_completo := false


func _comprobar(bien: bool, que: String) -> void:
	if bien:
		print("  ok  ", que)
	else:
		_fallos += 1
		print("FALLA: ", que)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ui = principal.interfaz
	Guardado.borrar()
	ui.mostrar_menu()
	for i in 5:
		await get_tree().process_frame
	_comprobar(ui._pantallas["menu"].visible, "al arrancar se ve el menú")
	_comprobar(not ui._btn_cargar.visible, "sin partida guardada no hay botón Continuar")
	ui.nueva_partida.emit()
	for i in 600:
		await get_tree().process_frame
		if principal.jugador != null and principal.mundo != null and ui._hud.visible:
			break
	_comprobar(principal.jugador != null and ui._hud.visible and not ui._pantallas["menu"].visible, "Nueva partida crea el mundo y muestra el juego")
	var d = ui.dialogo
	_comprobar(d.visible and get_tree().paused and d._quien.text == "MERA", "al empezar habla MERA y el juego espera")
	var tecla := InputEventKey.new()
	tecla.physical_keycode = KEY_ENTER
	tecla.pressed = true
	d._input(tecla)
	d._input(tecla)
	await get_tree().process_frame
	_comprobar(not ui._pantallas["guia"].visible and not get_tree().paused and not d.visible, "al acabar de hablar MERA se juega, sin páginas de ayuda por delante")
	ui.mostrar_pausa()
	ui.abrir_guia("pausa")
	await get_tree().process_frame
	var de_guia: Array = ui._pantallas["guia"].find_children("*", "Button", true, false)
	_comprobar(de_guia.all(func(b): return get_viewport().get_visible_rect().encloses(b.get_global_rect())), "la guía de supervivencia cabe en la pantalla")
	ui._cerrar_guia()
	_comprobar(ui._pantallas["pausa"].visible, "al cerrar la guía vuelves a la pausa")
	ui.mostrar_juego(principal.jugador, principal.mundo)
	await get_tree().process_frame
	_comprobar(ui._objetivo.text.begins_with("Objetivo: Habla con MERA"), "el objetivo se ve en pantalla")
	for i in 120:
		await get_tree().physics_frame
	_comprobar(principal.jugador.is_on_floor(), "el jugador está en el suelo tras dos segundos de juego")
	_comprobar(Reloj.activo and Reloj.hora > 8.0, "el reloj avanza durante la partida (%s)" % Reloj.texto_hora())
	# Mochila y cofre con la interfaz de verdad
	var j = principal.jugador
	var panel = ui.panel
	j.inventario.anadir("madera", 6)
	j.inventario.anadir("hacha_piedra", 1)
	panel.abrir()
	_comprobar(panel.esta_abierto() and j.ui_abierta, "Tab abre la mochila y bloquea el movimiento")
	_comprobar(panel._casillas_ui.size() == 32 + 7 and panel._barra_casillas.size() == 8, "la mochila tiene 32 casillas y 7 huecos de ropa, y la barra rápida 8")
	panel._casillas_ui[0]._drop_data(Vector2.ZERO, {"inv": j.inventario, "idx": 1})
	_comprobar(j.inventario.casillas[1]["id"] == "madera" and j.inventario.casillas[0]["id"] == "hacha_piedra", "arrastrar una casilla sobre otra las intercambia en pantalla")
	panel.cerrar()
	_comprobar(not panel.esta_abierto() and not j.ui_abierta, "al cerrar la mochila vuelves a moverte")
	panel.abrir(principal.mundo.cofre_inicial)
	_comprobar(panel._rejilla_cofre.get_child_count() == 20, "al abrir el cofre se ven sus 20 casillas")
	panel.pasar_al_otro_lado(panel._casillas_ui[0])
	_comprobar(principal.mundo.cofre_inicial.inventario.contar("hacha_piedra") == 1 and j.inventario.contar("hacha_piedra") == 0, "Mayúsculas + clic pasa un objeto de la mochila al cofre")
	j.inventario.anadir("piedra", 20)
	j.inventario.anadir("madera", 20)
	j.inventario.anadir("madera", 20)
	panel.pasar_al_otro_lado(panel._casillas_ui[1])
	panel.cerrar()
	j.inventario.casillas.fill(null)
	j.inventario.cambiado.emit()
	# Modo construir en pantalla
	j.inventario.anadir("martillo", 1)
	j.inventario.anadir("madera", 10)
	j.seleccion = j.inventario.casillas.find_custom(func(c): return c != null and c["id"] == "martillo")
	j.alternar_construir()
	j.actualizar_fantasma(principal.mundo.terreno.punto_inicial() + Vector3(0, 0, -10))
	for i in 3:
		await get_tree().process_frame
	_comprobar(j.construir and panel._construir.text.contains("Cimiento de madera") and panel._construir.text.contains("B: salir"), "el modo construir enseña la pieza elegida y los controles")
	j.alternar_construir()
	await get_tree().process_frame
	_comprobar(not j.construir and panel._construir.text == "", "al salir del modo construir desaparece la ayuda")
	j.inventario.casillas.fill(null)
	j.inventario.cambiado.emit()
	# Historia
	principal.mundo.historia.registrar("mera")
	_comprobar(d.visible and get_tree().paused, "cumplir una misión abre el diálogo")
	d.cerrar()
	await get_tree().process_frame
	_comprobar(ui._objetivo.text.contains("hoguera"), "y cambia el objetivo")
	var tj := InputEventKey.new()
	tj.physical_keycode = KEY_J
	tj.pressed = true
	principal._unhandled_input(tj)
	_comprobar(d.visible and tr(d._quien.text) == "Objetivo", "J abre el diario")
	d.cerrar()
	# Animales en la partida de verdad
	await get_tree().process_frame
	_comprobar(ui._hora.text.contains("Viento hacia el"), "la pantalla dice hacia dónde sopla el viento")
	for i in 40:
		principal.mundo.fauna._plazo = 0.0
		await get_tree().physics_frame
	_comprobar(principal.mundo.fauna.animales.size() > 1, "en la partida aparecen animales (%d)" % principal.mundo.fauna.animales.size())
	j.atacar(false)
	for i in 40:
		await get_tree().physics_frame
	# Necesidades en pantalla
	j.cuerpo.sed = 10.0
	await get_tree().process_frame
	await get_tree().process_frame
	_comprobar(ui._barras["sed"].value < 11.0 and ui._estados.text.contains("Con mucha sed"), "la barra de sed baja y lo avisa con palabras")
	j.inventario.anadir("baya", 2)
	j.seleccion = 0
	j.usar_objeto()
	_comprobar(j.inventario.contar("baya") == 1 and j.cuerpo.sed > 15.0, "comer una baya la gasta y quita un poco de sed")
	j.cuerpo.salud = 0.0
	for i in 3:
		await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame  # con un tirón, la pantalla se entera un fotograma después
	_comprobar(ui._muerte.visible and ui._texto_muerte.text.contains("Has muerto") and j.cuerpo.salud > 90.0 and j.inventario.contar("baya") == 0, "al morir sale el aviso, despiertas y las cosas se quedan atrás")
	var tumba_h = principal.mundo.tumba_mas_cercana()
	_comprobar(tumba_h != null and tumba_h.inventario.contar("baya") > 0, "las cosas quedan en un cofre donde caíste")
	if tumba_h:
		tumba_h.free()  # para que las pruebas de la flecha miren a la misión
	j.aviso_muerte = 0.0
	j.inventario.casillas.fill(null)
	j.inventario.cambiado.emit()
	# Pantalla de fabricación
	j.inventario.anadir("fibra", 4)
	panel.abrir()
	await get_tree().process_frame
	var botones := []
	for h in panel._lista_fab.get_children():
		if h is Button:
			botones.append(h)
	_comprobar(botones.size() >= 2, "la pantalla de fabricar lista las recetas que conoces (%d)" % botones.size())
	var cuerda_btn: Button = null
	for b in botones:
		if b.text.begins_with("Cuerda"):
			cuerda_btn = b
	_comprobar(cuerda_btn != null and not cuerda_btn.disabled, "la receta que puedes hacer está activa")
	var apagado := botones.any(func(b): return b.disabled and b.text.contains("Faltan"))
	_comprobar(apagado, "las recetas que no puedes hacer salen apagadas y dicen qué falta")
	var cuerdas: int = j.inventario.contar("cuerda")
	cuerda_btn.pressed.emit()
	_comprobar(j.inventario.contar("cuerda") == cuerdas + 1, "pulsar la receta fabrica el objeto")
	panel.cerrar()
	j.inventario.casillas.fill(null)
	j.inventario.cambiado.emit()
	Ajustes.asignar("saltar", KEY_V)
	var salto := InputEventKey.new()
	salto.physical_keycode = KEY_V
	salto.pressed = true
	j._quiere_saltar = false
	j._unhandled_input(salto)
	_comprobar(j._quiere_saltar, "el jugador salta con la tecla que le hayas puesto")
	j._quiere_saltar = false
	Ajustes.restaurar_teclas()
	var th := InputEventKey.new()
	th.physical_keycode = KEY_H
	th.pressed = true
	var guia_antes: bool = Ajustes.guia
	Ajustes.guia = false
	principal._unhandled_input(th)
	var h = principal.mundo.historia
	var donde = h.destino()
	_comprobar(Ajustes.guia and ui.guia != null, "H enciende la flecha guía")
	if donde != null:
		var estaba: Vector3 = j.global_position
		var yaw: Vector2 = j.mirada()
		ui.guia.rodear = false  # aquí se mira la flecha; los rodeos se prueban aparte
		j.global_position = donde + Vector3(0, 0, 100)
		j.mirar(0.0, 0.0)
		ui.guia.actualizar()
		_comprobar(absf(ui.guia.angulo) < 0.01 and ui.guia.texto == "100 m" and not ui.guia.llegado, "de frente la flecha apunta arriba y dice los metros")
		j.mirar(PI / 2.0, 0.0)
		ui.guia.actualizar()
		_comprobar(absf(ui.guia.angulo - PI / 2.0) < 0.01, "si te giras a la izquierda, la flecha señala a la derecha")
		var antes: int = ui.guia.pitidos
		j.global_position = donde + Vector3(0, 0, 2)
		ui.guia.actualizar()
		ui.guia.actualizar()
		_comprobar(ui.guia.llegado and ui.guia.texto.begins_with("Has llegado") and ui.guia.pitidos == antes + 1, "al llegar lo dice y pita una sola vez")
		j.global_position = estaba
		j.mirar(yaw.x, yaw.y)
		ui.guia.rodear = true
	else:
		ui.guia.actualizar()
		_comprobar(ui.guia.texto.begins_with("Sin flecha"), "sin sitio fijo lo explica")
	var paso_antes: int = h.misiones.paso
	h.misiones.paso = h.misiones.datos()["principales"].size() - 1  # la última: el Corazón
	_comprobar(h.destino() == h.lugares["cumbre"], "si el objetivo está en el Corazón, desde fuera guía al sello")
	h.misiones.paso = paso_antes
	principal._unhandled_input(th)
	ui.guia.actualizar()
	_comprobar(not Ajustes.guia and not ui.guia.visible, "H la apaga")
	Ajustes.guia = guia_antes
	_probar_rutas()
	var tm := InputEventKey.new()
	tm.physical_keycode = KEY_M
	tm.pressed = true
	principal._unhandled_input(tm)
	await get_tree().process_frame
	ui.mapa.explorar()
	_comprobar(ui.mapa.abierto and j.ui_abierta and ui.mapa.grande.visible, "M abre el mapa y te quedas quieto")
	var vistas: int = principal.mundo.explorado.count(1)
	_comprobar(vistas > 200 and vistas < 6000, "el mapa solo conoce los alrededores (%d celdas)" % vistas)
	_comprobar(ui.mapa.imagen.get_pixel(2, 2).is_equal_approx(ui.mapa.imagen.get_pixel(250, 2)), "lo no explorado es niebla")
	principal._unhandled_input(tm)
	_comprobar(not ui.mapa.abierto and not j.ui_abierta, "M lo cierra")
	var m = principal.mundo
	var nombres: Array = ui.mapa.lugares().map(func(s): return tr(s[2]))
	_comprobar("La cápsula y MERA" in nombres and "Cofre" in nombres, "el mapa marca la cápsula y el cofre que has visto")
	_comprobar(not "Campamento de Imani" in nombres and not "Pantano del Velo" in nombres, "lo que no has descubierto no sale")
	_comprobar(("Tu objetivo" in nombres) == (m.historia.destino() != null), "el objetivo sale en el mapa cuando es un sitio")
	var antes_de_mirar: PackedByteArray = m.explorado.duplicate()
	m.explorar(m.historia.lugares["imani"])
	var t = m.terreno
	m.explorar(Vector3(t.pantano.x, 0, t.pantano.y - 30.0))
	nombres = ui.mapa.lugares().map(func(s): return tr(s[2]))
	_comprobar("Campamento de Imani" in nombres and "Pantano del Velo" in nombres, "al llegar a un sitio queda apuntado")
	m.explorado = antes_de_mirar
	principal._unhandled_input(tm)
	await get_tree().process_frame
	for i in 2:
		await get_tree().process_frame
	_comprobar(get_viewport().get_visible_rect().encloses(ui.mapa._caja_marcas.get_global_rect()), "los botones de las marcas caben en la pantalla")
	var clic := InputEventMouseButton.new()
	clic.pressed = true
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.position = ui.mapa._marco().get_center() + Vector2(60, 40)
	ui.mapa._nombre.text = "mi veta"
	ui.mapa._raton(clic)
	_comprobar(m.marcas.size() == 1 and m.marcas[0]["nombre"] == "mi veta" and ui.mapa._en_pantalla(Vector2(m.marcas[0]["x"], m.marcas[0]["z"])).distance_to(clic.position) < 1.0, "un clic pone tu marca donde señalas")
	Guardado.guardar(m, j)
	_comprobar(Guardado.leer().get("marcas", []) == m.marcas, "tus marcas se guardan")
	clic.button_index = MOUSE_BUTTON_RIGHT
	ui.mapa._raton(clic)
	_comprobar(m.marcas.is_empty(), "y el clic derecho las quita")
	principal._unhandled_input(tm)
	Guardado.guardar(principal.mundo, j)
	_comprobar(Guardado.leer().get("explorado", PackedByteArray()) == principal.mundo.explorado, "lo explorado se guarda con la partida")
	Ajustes.minimapa = false
	await get_tree().process_frame
	_comprobar(not ui.mapa.mini.visible, "el minimapa se puede ocultar")
	Ajustes.minimapa = true
	var hora := Reloj.hora
	principal._alternar_pausa()
	await get_tree().process_frame
	_comprobar(get_tree().paused and ui._pantallas["pausa"].visible, "Esc pausa el juego y enseña el menú de pausa")
	var sed: float = j.cuerpo.sed
	var sitio: Vector3 = j.global_position
	for i in 30:
		await get_tree().physics_frame
		await get_tree().process_frame
	_comprobar(j.cuerpo.sed == sed and j.global_position == sitio, "en pausa el cuerpo y el jugador se detienen")
	_comprobar(Reloj.hora == hora, "con el juego en pausa el reloj no avanza")
	await get_tree().process_frame
	var pantalla := get_viewport().get_visible_rect()
	var de_pausa: Array = ui._pantallas["pausa"].find_children("*", "Button", true, false).filter(func(b): return b.visible)
	_comprobar(de_pausa.size() >= 7 and de_pausa.all(func(b): return pantalla.encloses(b.get_global_rect())), "todos los botones de la pausa caben en la pantalla")
	ui.abrir_guia("pausa")
	_comprobar(ui._pantallas["guia"].visible, "la guía se consulta desde la pausa")
	_comprobar(ui.atras() and ui._pantallas["pausa"].visible, "Esc en un submenú vuelve a la pausa")
	ui._abrir_controles("pausa")
	ui._capturar("saltar")
	var nueva := InputEventKey.new()
	nueva.physical_keycode = KEY_E
	nueva.pressed = true
	ui._input(nueva)
	_comprobar(Ajustes.teclas["saltar"][0] == KEY_E and Ajustes.teclas["interactuar"] == [KEY_SPACE], "una tecla repetida se intercambia, no queda en dos sitios")
	_comprobar("Interactuar" in ui._aviso_teclas.text, "y se avisa del conflicto")
	_comprobar(Ajustes.con_teclas("E · Dormir") == "Espacio · Dormir", "los avisos del juego enseñan tu tecla")
	var guardadas := ConfigFile.new()
	_comprobar(guardadas.load(Ajustes.ruta) == OK and guardadas.get_value("teclas", "saltar") == [KEY_E], "las teclas quedan guardadas")
	Ajustes.restaurar_teclas()
	Ajustes.asignar("bloquear", KEY_X)
	_comprobar(Ajustes.teclas["tirar"] == [KEY_Q] and Ajustes.teclas["esquivar"].is_empty(), "cambiar bloquear por la de esquivar no las deja repetidas")
	ui._restaurar_teclas()
	_comprobar(Ajustes.teclas["saltar"] == [KEY_SPACE] and Ajustes.teclas["esquivar"] == [KEY_X], "restaurar devuelve las de fábrica")
	_comprobar(ui.atras() and ui._pantallas["pausa"].visible, "Volver desde Controles regresa a la pausa")
	ui._abrir_opciones("pausa")
	ui._sens.value = 8.0
	ui._calidad.item_selected.emit(2)
	ui._chk_fps.toggled.emit(true)
	_comprobar(Ajustes.sensibilidad == 8.0 and Ajustes.calidad == 2 and Ajustes.mostrar_fps, "las opciones cambian los ajustes")
	_comprobar(principal.mundo.radio == 5, "la calidad Alta carga más mundo")
	ui._volumenes["Master"].value = 0.5
	ui._volumenes["Interfaz"].value = 0.0
	var general := AudioServer.get_bus_index("Master")
	var interfaz := AudioServer.get_bus_index("Interfaz")
	_comprobar(absf(AudioServer.get_bus_volume_linear(general) - 0.5) < 0.01 and AudioServer.get_bus_volume_linear(interfaz) < 0.001,
		"los deslizadores cambian el volumen de su canal")
	_comprobar(Ajustes.CANALES.all(func(c): return AudioServer.get_bus_index(c[0]) >= 0) and ui.guia._pitido.bus == &"Interfaz", "están los siete canales y el pitido va por Interfaz")
	Ajustes.guardar()
	var oido = load("res://nucleo/ajustes.gd").new()
	Ajustes.poner_volumen("Master", 1.0)
	add_child(oido)
	_comprobar(absf(oido.volumen["Master"] - 0.5) < 0.01 and absf(AudioServer.get_bus_volume_linear(general) - 0.5) < 0.01, "el volumen se recupera al arrancar")
	oido.free()
	Ajustes.poner_volumen("Master", 1.0)
	Ajustes.poner_volumen("Interfaz", 1.0)
	var musica = principal.musica
	if musica.hay():
		_comprobar(ui._volumenes.has("Música") and musica._pistas["costa"].bus == &"Música", "la música tiene su canal y su control")
		musica._process(musica.FUNDIDO)
		var p: Vector3 = principal.jugador.global_position
		_comprobar(musica.quiere() == "costa", "al despertar en la playa toca la de la Costa")
		var terreno = principal.mundo.terreno
		for r in ["pantano", "desierto", "montana", "cumbres"]:
			var centro: Vector3 = terreno.get(r)
			_comprobar(centro.z > 0.0 and musica.region(terreno, centro.x, centro.y) == r and musica._pistas.has(r), "hay música para " + r)
		var lumen := range(20, 1000, 20).any(func(x): return musica.region(terreno, x, 300.0) == "lumen")
		_comprobar(lumen and musica._pistas.has("lumen"), "hay música para el Bosque de Lumen")
		_comprobar(not musica._pistas["menu"].playing, "la del menú se apaga al entrar")
	var amb = principal.ambiente
	var aqui: Vector3 = principal.jugador.global_position
	var costa_z: float = principal.mundo.terreno.z_costa(aqui.x)
	_comprobar(ui._volumenes.has("Ambiente") and amb.mezcla(Vector3(aqui.x, 1.0, costa_z - 5.0))["olas"] > 0.9
		and amb.mezcla(Vector3(aqui.x, 1.0, costa_z - 300.0))["olas"] == 0.0, "las olas solo se oyen cerca del mar")
	var lluvia_antes: float = principal.mundo.intensidad_lluvia
	principal.mundo.intensidad_lluvia = 1.0
	var mojado: float = amb.mezcla(aqui)["lluvia"]
	principal.mundo.intensidad_lluvia = 0.0
	_comprobar(mojado > 0.0 and amb.mezcla(aqui)["lluvia"] == 0.0, "la lluvia solo suena cuando llueve")
	principal.mundo.intensidad_lluvia = lluvia_antes
	amb._process(amb.FUNDIDO)
	_comprobar(amb._capas["viento"].playing and amb._capas["viento"].stream.loop, "el viento suena en bucle")
	# Música de peligro: qué nivel pide cada animal. Aún no hay canciones de peligro: se prueba la lógica y el cambio de pista.
	var fauna = principal.mundo.fauna
	var yo: Vector3 = principal.jugador.global_position
	var tigre = fauna.crear("tigre", yo + Vector3(20, 0, 0))
	var potro = fauna.crear("troton", yo + Vector3(5, 0, 0))
	var caza = fauna.crear("rastrillo", yo + Vector3(4, 0, 0))
	var nivel_de := func(lista: Array): return musica.evaluar(lista, yo)[0]
	tigre.estado = "pastar"
	_comprobar(nivel_de.call([tigre]) == 1, "un tigre que no te ha visto es una amenaza (nivel 1)")
	tigre.estado = "alerta"
	_comprobar(nivel_de.call([tigre]) == 2, "un tigre que te ha visto es nivel 2")
	tigre.estado = "embestir"
	_comprobar(nivel_de.call([tigre]) == 3, "un tigre que embiste es combate (nivel 3)")
	potro.estado = "alerta"
	caza.estado = "huir"
	_comprobar(nivel_de.call([potro, caza]) == 0, "un trotón en alerta y un rastrillo huyendo no son peligro")
	potro.domado = true
	potro.estado = "embestir"
	_comprobar(nivel_de.call([potro]) == 0, "un animal domado nunca es peligro")
	tigre.estado = "pastar"
	tigre.global_position = yo + Vector3(100, 0, 0)
	_comprobar(nivel_de.call([tigre]) == 0, "un tigre lejos no cuenta")
	for a in [tigre, potro, caza]:
		fauna.retirar(a)
	# El cambio de pista con canciones inventadas: no son música, solo comprueban el cruce.
	var falso := AudioStreamPlayer.new()
	falso.stream = AudioStreamWAV.new()
	musica.add_child(falso)
	musica._pistas["combate"] = falso
	musica._espera["combate"] = 0.0
	musica.nivel = 3
	_comprobar(musica.quiere() == "combate", "en nivel 3 toca la de combate si existe")
	musica.nivel = 2
	_comprobar(musica.quiere() == musica.region(principal.mundo.terreno, yo.x, yo.z), "en nivel 2, sin la de detectado ni la de amenaza, sigue la de la región")
	musica._pistas.erase("combate")
	musica.nivel = 3
	_comprobar(musica.quiere() == musica.region(principal.mundo.terreno, yo.x, yo.z), "sin canciones de peligro sigue la música de la región")
	musica.nivel = 0
	falso.queue_free()
	var voces = principal.voces
	_comprobar(ui._volumenes.has("Criaturas") and voces.VOCES.values().all(func(v): return v.slice(1).all(func(n): return n == "" or ResourceLoader.exists("res://audio/sfx/animales/%s.ogg" % n))), "todas las voces tienen su archivo y su control")
	_comprobar(principal.mundo.fauna.animales.all(func(a): return voces.VOCES.has(a.especie)), "cada animal y jefe tiene voz")
	get_tree().paused = false
	var bicho = principal.mundo.fauna.crear("troton", principal.jugador.global_position + Vector3(4, 0, 0))
	voces._process(0.0)
	var antes_voz: int = voces.tocadas.get("caballo", 0)
	bicho.estado = "alerta"
	voces._process(0.0)
	_comprobar(voces.tocadas.get("caballo", 0) == antes_voz + 1, "un animal suena al ponerse en alerta")
	bicho.vida -= 1.0
	voces._process(0.0)
	_comprobar(voces.tocadas.get("caballo", 0) == antes_voz + 2, "y al herirlo")
	principal.mundo.fauna.retirar(bicho)
	get_tree().paused = true
	var reliquias = principal.reliquias
	reliquias._repaso = 0.0
	reliquias._process(0.0)
	var puntos := get_tree().get_nodes_in_group("interactuables").filter(func(n): return "accion" in n)
	var mera := puntos.filter(func(n): return "MERA" in n.texto)
	_comprobar(mera.size() == 1 and mera[0].get_meta("zumba") and mera[0].get_children().any(func(hijo): return hijo is AudioStreamPlayer3D and hijo.stream.loop), "la consola de MERA suena al acercarte")
	_comprobar(puntos.filter(func(n): return "Imani" in n.texto).all(func(n): return not n.get_meta("zumba")), "las personas no zumban")
	reliquias._plazo = 0.0
	var antes_crujido: int = reliquias.crujidos
	var sitio_antes: Vector3 = principal.jugador.global_position
	principal.jugador.global_position = principal.mundo.cofre_inicial.global_position
	reliquias._process(0.0)
	principal.jugador.global_position = sitio_antes
	_comprobar(reliquias.crujidos == antes_crujido + 1, "los restos de la nave crujen")
	var efectos = principal.efectos
	_comprobar(ui._volumenes.has("Efectos") and efectos._sonidos.size() == efectos.SONIDOS.size() \
		and efectos._sonidos.values().all(func(s): return s.stream.streams_count > 0 and s.stream.get_stream(0) != null), "todos los efectos se cargan y tienen su control")
	var antes_boton: int = efectos.tocados.get("boton", 0)
	ui._pantallas["opciones"].find_children("*", "Button", true, false)[-1].pressed.emit()
	_comprobar(efectos.tocados.get("boton", 0) == antes_boton + 1, "pulsar un botón suena")
	ui._abrir_opciones("pausa")
	var pj = principal.jugador
	var antes_atacar: int = efectos.tocados.get("atacar", 0)
	pj._espera_ataque = 0.0
	pj.aguante = 100.0
	pj.atacar(false)
	_comprobar(efectos.tocados.get("atacar", 0) == antes_atacar + 1, "atacar suena")
	ui._mostrar("sonido")
	_comprobar(ui.atras() and ui._pantallas["opciones"].visible, "Volver desde Sonido regresa a Configuración")
	var antes := [Ajustes.modo_pantalla, Ajustes.resolucion]
	ui._modo.select(Ajustes.COMPLETA)
	ui._aplicar_pantalla()
	_comprobar(ui._pantallas["confirmar"].visible and Ajustes.modo_pantalla == Ajustes.COMPLETA, "aplicar la pantalla pide confirmación")
	ui._process(ui.SEGUNDOS_PARA_CONFIRMAR + 1.0)
	_comprobar([Ajustes.modo_pantalla, Ajustes.resolucion] == antes and ui._pantallas["opciones"].visible, "sin confirmar, vuelve a como estaba")
	ui._modo.select(Ajustes.SIN_BORDES)
	ui._aplicar_pantalla()
	ui._confirmar_pantalla()
	var leido = load("res://nucleo/ajustes.gd").new()
	var cfg := ConfigFile.new()
	_comprobar(cfg.load(leido.ruta) == OK and cfg.get_value("pantalla", "modo") == Ajustes.SIN_BORDES, "al mantener, la pantalla queda guardada")
	_comprobar(leido.ruta != "user://ajustes.cfg", "las pruebas no tocan tus preferencias")
	leido.free()
	Ajustes.modo_pantalla = antes[0]
	Ajustes.resolucion = antes[1]
	ui._cerrar_opciones()
	_comprobar(ui._pantallas["pausa"].visible, "Volver regresa a la pausa")
	principal._alternar_pausa()
	await get_tree().process_frame
	_comprobar(not get_tree().paused and ui._hud.visible, "Continuar reanuda la partida")
	var andante = principal.jugador
	andante.usar_entrada_forzada = true
	andante.entrada_forzada = Vector2(0, -1)
	for i in 180:
		await get_tree().physics_frame
	andante.usar_entrada_forzada = false
	_comprobar(principal.efectos.tocados.keys().any(func(k): return k.begins_with("paso_")), "al andar se oyen pasos")
	await _guardado(ui)
	_comprobar(_guardado_completo, "la prueba de guardado llega hasta el final")
	# Dejar los ajustes como estaban.
	Ajustes.sensibilidad = 5.0
	Ajustes.calidad = 1
	Ajustes.mostrar_fps = false
	Ajustes.guardar()
	print("Todo bien: el juego completo funciona de principio a fin." if _fallos == 0 else "Han fallado %d comprobaciones." % _fallos)
	get_tree().quit(1 if _fallos else 0)


# Guardar, salir y volver a cargar tiene que dejar todo igual.
func _guardado(ui) -> void:
	var j = principal.jugador
	var m = principal.mundo
	var base := Vector3.ZERO  # un trozo de tierra seca donde quepa todo (el mundo de esta prueba es al azar)
	var salida: Vector3 = m.terreno.punto_inicial()
	for paso in range(20, 300, 4):
		var p := salida + Vector3(0, 0, -paso)
		if range(-3, 13).all(func(dx): return m.terreno.altura(p.x + dx, p.z) > 0.5 and m.terreno.altura(p.x + dx, p.z + 4) > 0.5):
			base = Vector3(p.x, m.terreno.altura(p.x, p.z), p.z)
			break
	_comprobar(base != Vector3.ZERO, "hay sitio seco para montar la prueba")
	m.fauna.automatica = false

	# Se cambia un poco de todo
	j.inventario.casillas.fill(null)
	j.equipo.casillas.fill(null)
	j.inventario.anadir("mochila_cuero", 1)
	j.vestir(j.inventario, 0)
	j.inventario.anadir("venda", 1)
	j.inventario.anadir("hacha_piedra", 1, 7)
	j.inventario.anadir("madera", 33)
	j.seleccion = 1
	m.cofre_inicial.inventario.anadir("piedra", 9)
	var cofre = m.colocar("cofre", base + Vector3(3, 0, 0))
	cofre.inventario.anadir("cuerda", 4)
	m.colocar("hoguera", base + Vector3(6, 0, 0))
	m.colocar("mesa", base + Vector3(9, 0, 0))
	j.cama = m.colocar("cama", base + Vector3(12, 0, 0))
	m.tirar("venda", 3, base + Vector3(-3, 0, 0))
	m.retirados[Vector3i(8, 11, 2)] = true
	m.golpes[Vector3i(8, 11, 5)] = 3.0
	var k := Vector4i(floori(base.x / 3.0), 0, floori(base.z / 3.0) - 4, 0)
	var kp := Vector4i(k.x, 0, k.z, 1)
	m.edificio.restaurar({
		k: {"tipo": "cimiento", "material": "piedra", "y": base.y + 0.5, "hp": 150.0, "est": 1.0},
		kp: {"tipo": "pared_puerta", "material": "madera", "y": base.y + 0.5, "hp": 40.0, "est": 0.96}}, [kp])
	var t = m.fauna.crear("troton", base + Vector3(0, 0, 4), true)
	t.domesticar()
	t.sigue = false
	t.inventario.anadir("baya", 12)
	m.historia.misiones.evento("hoguera")
	m.historia.misiones.evento("diario_2")
	m.historia.restaurar_piedras(["Ola"])
	m.fauna.guardian_vencido = true
	m.fauna.retirar(m.fauna.guardian)
	j.cuerpo.hambre = 41.0
	j.cuerpo.herir("fractura")
	j.global_position = base
	j.mirar(1.2, -0.5)
	Reloj.hora = 17.5
	var recetas: int = j.conocidas.size()
	var paso: int = m.historia.misiones.paso
	var semilla: int = m.terreno.semilla

	ui.guardar.emit()
	_comprobar(Guardado.existe() and ui._btn_guardar.text == "Partida guardada", "Guardar partida escribe el archivo y lo dice")
	principal._salir_al_menu()
	for i in 5:
		await get_tree().process_frame
	_comprobar(principal.jugador == null and ui._btn_cargar.visible, "en el menú aparece Continuar partida")
	ui._pulsar_nueva()
	_comprobar(principal.jugador == null and tr(ui._btn_nueva.text).begins_with("Seguro"), "Nueva partida pide confirmación si hay una guardada")

	ui.cargar.emit()
	for i in 600:
		await get_tree().process_frame
		if principal.jugador != null and ui._hud.visible:
			break
	j = principal.jugador
	m = principal.mundo
	_comprobar(m.terreno.semilla == semilla and not ui.dialogo.visible, "carga el mismo mundo, sin repetir la introducción")
	_comprobar(j.global_position.distance_to(base) < 0.5 and j.mirada().distance_to(Vector2(1.2, -0.5)) < 0.01 and absf(Reloj.hora - 17.5) < 0.05, "mismo sitio, misma mirada y misma hora")
	_comprobar(j.inventario.contar("madera") == 33 and j.inventario.peso_max == 80.0 and j.seleccion == 1 and j.inventario.casillas.any(func(c): return c != null and c.get("d", 0) == 7), "la mochila igual, con el desgaste y el peso extra")
	_comprobar(j.puestas() == ["mochila_cuero"] and j._modelo._mallas.size() == 1, "lo puesto sigue puesto y se ve")
	_comprobar(j.conocidas.size() == recetas and absf(j.cuerpo.hambre - 41.0) < 0.5 and j.cuerpo.males.has("fractura"), "recetas, hambre y heridas")
	_comprobar(m.cofre_inicial.inventario.contar("piedra") == 9, "el cofre de la cápsula")
	var cofres := []
	var sueltos := 0
	for n in m.get_children():
		if n.get_script() == Guardado.Cofre and n != m.cofre_inicial:
			cofres.append(n)
		if n.get_script() == Guardado.Suelto and n.id == "venda" and n.n == 3:
			sueltos += 1
	_comprobar(cofres.size() == 1 and cofres[0].inventario.contar("cuerda") == 4 and sueltos == 1, "tus cofres con lo suyo y lo que dejaste tirado")
	var estaciones := get_tree().get_nodes_in_group("estaciones").map(func(e): return e.tipo)
	_comprobar(estaciones.size() == 2 and "hoguera" in estaciones and "mesa" in estaciones, "la hoguera y la mesa")
	_comprobar(is_instance_valid(j.cama) and j.cama.global_position.distance_to(base + Vector3(12, 0, 0)) < 1.0, "tu cama sigue siendo tu punto de despertar")
	_comprobar(m.retirados.has(Vector3i(8, 11, 2)) and m.golpes[Vector3i(8, 11, 5)] == 3.0, "lo talado no reaparece y los golpes se recuerdan")
	_comprobar(m.edificio.nodos.size() == 2 and m.edificio.logica.piezas[k]["material"] == "piedra" and m.edificio.logica.piezas[kp]["hp"] <= 40.0, "las construcciones con su material y su daño")
	_comprobar(m.edificio.nodos[kp].get_children().any(func(p): return p.has_method("usar") and p.abierta), "la puerta sigue abierta")
	var domados: Array = m.fauna.animales.filter(func(a): return a.domado)
	_comprobar(domados.size() == 1 and domados[0].macho and not domados[0].sigue and domados[0].inventario.contar("baya") == 12, "tu trotón, con sus alforjas")
	_comprobar(m.historia.misiones.paso == paso and m.historia.misiones.hechos.has("diario_2") and m.historia.pulsadas == ["Ola"], "la historia donde la dejaste")
	_comprobar(m.fauna.guardian_vencido and m.fauna.texto_jefe() == "", "el jefe vencido no vuelve")

	# Si el archivo se estropea, queda la copia anterior
	principal.guardar()
	var f := FileAccess.open(Guardado.ruta, FileAccess.WRITE)
	f.store_string("basura")
	f.close()
	_comprobar(Guardado.leer().get("semilla", -1) == semilla, "si el archivo se rompe, se usa la copia anterior")

	# Automático: cada 5 minutos y al dormir
	Guardado.borrar()
	principal._sin_guardar = principal.CADA_CUANTO
	await get_tree().process_frame
	_comprobar(Guardado.existe(), "a los 5 minutos se guarda solo")
	Guardado.borrar()
	j.ha_dormido.emit()
	_comprobar(Guardado.existe(), "al dormir se guarda")
	Guardado.borrar()
	principal._notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_comprobar(Guardado.existe(), "al cerrar la ventana se guarda")
	principal._salir_al_menu()
	for i in 5:
		await get_tree().process_frame
	Guardado.borrar()
	_guardado_completo = true


# Un terreno de mentira: llano, con un lago hondo en medio y un muro empinado más al sur.
class Terreno:
	func altura(x: float, z: float) -> float:
		if x > 400.0 and x < 600.0 and z > 400.0 and z < 600.0:
			return -4.0
		if z > 800.0 and z < 820.0 and x < 700.0:
			return 5.0 + (z - 800.0) * 2.0
		return 5.0


func _probar_rutas() -> void:
	var r = preload("res://sistemas/rutas.gd").new(Terreno.new())
	r.preparar()
	r.esperar()
	var a := Vector2(300, 500)
	var b := Vector2(700, 500)
	var camino: PackedVector2Array = r.camino(a, b)
	var seco := true
	for p in camino:
		seco = seco and not (p.x > 404.0 and p.x < 596.0 and p.y > 404.0 and p.y < 596.0)
	_comprobar(camino.size() > 2 and seco, "el camino rodea el lago en vez de cruzarlo")
	var paso: Vector2 = r.siguiente(a, camino)
	_comprobar(absf((paso - a).angle_to(b - a)) > 0.3, "y la flecha señala el rodeo, no el objetivo")
	_comprobar(r.camino(Vector2(100, 200), Vector2(300, 200)).size() == 2, "sin nada en medio va en línea recta")
	var muro: PackedVector2Array = r.camino(Vector2(300, 760), Vector2(300, 880))
	var rodeado := false
	for p in muro:
		rodeado = rodeado or p.x > 696.0
	_comprobar(rodeado, "una ladera en la que resbalas se rodea por donde termina")
