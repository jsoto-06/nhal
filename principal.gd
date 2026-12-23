extends Node
# Une las piezas: el menú, el mundo y el jugador. Con "--prueba" o "--captura" arranca esos modos en vez del juego.

const Interfaz := preload("res://interfaz/interfaz.gd")
const Mundo := preload("res://mundo/mundo.gd")
const Jugador := preload("res://entidades/jugador.gd")
const Guardado := preload("res://nucleo/guardado.gd")
const Red := preload("res://nucleo/red.gd")
const Musica := preload("res://audio/musica.gd")
const Efectos := preload("res://audio/efectos.gd")
const Ambiente := preload("res://audio/ambiente.gd")
const Voces := preload("res://audio/voces.gd")
const Reliquias := preload("res://audio/reliquias.gd")
const CADA_CUANTO := 300.0  # guardado automático cada 5 minutos de juego

var interfaz
var mundo
var jugador
var red
var musica
var efectos
var ambiente
var voces
var reliquias
var _sin_guardar := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # para poder salir de la pausa con Esc
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():  # las pruebas y las capturas nunca tocan tu partida
		Guardado.ruta = "user://pruebas.sav"
	if "--prueba" in args:
		add_child(preload("res://pruebas/prueba.gd").new())
		return
	if "--captura" in args:
		var c := preload("res://pruebas/captura.gd").new()
		c.principal = self
		add_child(c)
		return
	musica = Musica.new()
	musica.principal = self
	add_child(musica)
	efectos = Efectos.new()
	efectos.principal = self
	add_child(efectos)  # antes que la interfaz, para que sus botones suenen
	ambiente = Ambiente.new()
	ambiente.principal = self
	add_child(ambiente)
	voces = Voces.new()
	voces.principal = self
	add_child(voces)
	reliquias = Reliquias.new()
	reliquias.principal = self
	add_child(reliquias)
	interfaz = Interfaz.new()
	interfaz.hay_musica = musica.hay()
	add_child(interfaz)
	red = Red.new()
	add_child(red)
	red.bienvenido.connect(_entrar_de_visita)
	red.fallo.connect(_fallo_de_red)
	interfaz.unirse.connect(_unirse)
	interfaz.abrir_red.connect(func(): _abrir_red())
	if "--red-anfitrion" in args or "--red-invitado" in args:
		var r := preload("res://pruebas/red.gd").new()
		r.principal = self
		r.anfitrion = "--red-anfitrion" in args
		if not r.anfitrion:
			Guardado.ruta = "user://pruebas_invitado.sav"
		add_child(r)
	if "--humo" in args:
		var h := preload("res://pruebas/humo.gd").new()
		h.principal = self
		add_child(h)
	if "--medir" in args:
		var medidor := preload("res://pruebas/medir.gd").new()
		medidor.principal = self
		add_child(medidor)
		return
	interfaz.nueva_partida.connect(func(): empezar_partida(randi() % 100000))
	interfaz.continuar.connect(_alternar_pausa)
	interfaz.cargar.connect(continuar_partida)
	interfaz.guardar.connect(guardar)
	interfaz.al_menu.connect(_salir_al_menu)
	interfaz.salir.connect(_salir_del_juego)


func continuar_partida() -> void:
	var datos := Guardado.leer()
	if not datos.is_empty():
		await empezar_partida(datos["semilla"], datos)


# --- Red local ---

func _abrir_red(solo_este_ordenador := false) -> void:
	if jugador == null or jugador.invitado or red.activa():
		return
	if red.crear(solo_este_ordenador):
		red.mundo = mundo
		red.jugador = jugador
		_seguir_para_los_demas()
		interfaz.dialogo.pausa = false
		mundo.historia.dialogo.connect(red.contar_dialogo)
		interfaz.red_abierta(Red.direcciones())
	else:
		interfaz.red_abierta([], "red.no_abierta")


# Con gente dentro, la pausa del anfitrión es solo suya: el mundo sigue mientras mira el menú o lee la guía.
func _seguir_para_los_demas() -> void:
	mundo.process_mode = Node.PROCESS_MODE_ALWAYS
	Reloj.process_mode = Node.PROCESS_MODE_ALWAYS
	PhysicsServer3D.set_active(true)  # la pausa la apaga entera


func _unirse(direccion: String) -> void:
	if not red.unirse(direccion.strip_edges()):
		interfaz.mostrar_unirse("red.direccion_mal")
	else:
		interfaz.mostrar_cargando()


func _entrar_de_visita(semilla: int, hora: float, lluvia: float, donde: Vector3) -> void:
	await empezar_partida(semilla, {}, true)
	if not red.activa():  # el anfitrión se fue mientras cargaba
		_fallo_de_red("red.cerrada")
		return
	Reloj.hora = hora
	mundo.intensidad_lluvia = lluvia
	mundo.lluvia_objetivo = lluvia
	var sitio := donde + Vector3(1.5, 0.3, 0)
	mundo.generar_sincrono(sitio, 2)
	jugador.global_position = sitio
	red.mundo = mundo
	red.jugador = jugador
	mundo.remoto = red
	jugador.inventario.cambiado.connect(red.enviar_mochila)
	interfaz.dialogo.pausa = false
	red._listo.rpc_id(1)


func _fallo_de_red(motivo: String) -> void:
	if jugador and not jugador.invitado:
		return
	_quitar_partida()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	interfaz.mostrar_unirse(motivo)


func guardar(avisar := true) -> bool:
	if jugador == null or jugador.invitado:  # de visita no se toca tu partida
		return false
	_sin_guardar = 0.0
	if red:
		red.apuntar_visitas()
	var bien := Guardado.guardar(mundo, jugador)
	if interfaz and (avisar or not bien):
		interfaz.aviso_guardado(tr("pausa.guardada" if bien else "pausa.no_guardada"))
	return bien


func _process(delta: float) -> void:
	if jugador and interfaz:
		jugador.leyendo = interfaz.dialogo.visible
	if jugador and not get_tree().paused:
		_sin_guardar += delta
		if _sin_guardar >= CADA_CUANTO:
			guardar()


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_CLOSE_REQUEST:
		guardar(false)  # al cerrar la ventana no se pierde nada


func empezar_partida(semilla: int, datos := {}, de_visita := false) -> void:
	if interfaz:
		interfaz.mostrar_cargando()
		await get_tree().process_frame
		await get_tree().process_frame  # dos imágenes, para que se vea el aviso antes del trabajo largo
	_quitar_partida(de_visita)
	mundo = Mundo.new()
	mundo.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(mundo)
	mundo.iniciar(semilla)
	var salida: Vector3 = mundo.terreno.punto_inicial()
	Reloj.hora = 8.0
	if not datos.is_empty():
		Guardado.aplicar_mundo(datos, mundo)
		salida = datos["jugador"]["pos"]
	mundo.generar_sincrono(salida, 2)
	jugador = Jugador.new()
	jugador.mundo = mundo
	jugador.invitado = de_visita
	jugador.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(jugador)
	jugador.global_position = salida + Vector3.UP * 0.5
	mundo.jugador = jugador
	if not datos.is_empty():
		Guardado.aplicar_jugador(datos, mundo, jugador)
	jugador.ha_dormido.connect(guardar)
	_sin_guardar = 0.0
	Reloj.escala = 1.0
	Reloj.activo = true
	if interfaz:
		interfaz.mostrar_juego(jugador, mundo)
		if de_visita:  # los animales y los jefes son del anfitrión; todavía no se comparten
			mundo.fauna.automatica = false
			mundo.clima_automatico = false
			for a in mundo.fauna.animales:  # solo están los jefes: copian a los del anfitrión
				a.marioneta = true
				a.destino = a.global_position
			interfaz.dialogo.cerrar()
		elif datos.is_empty():
			interfaz.dialogo.mostrar(mundo.historia.misiones.datos()["intro"])
		else:
			interfaz.dialogo.cerrar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _quitar_partida(seguir_en_red := false) -> void:
	if red and not seguir_en_red:
		red.cerrar()
	if red:
		red.mundo = null
		red.jugador = null
	Reloj.activo = false
	Reloj.process_mode = Node.PROCESS_MODE_INHERIT
	if interfaz:
		interfaz.dialogo.cerrar()
		interfaz.dialogo.pausa = true
	get_tree().paused = false
	for n in [mundo, jugador]:
		if n:
			n.queue_free()
	mundo = null
	jugador = null


func _salir_al_menu() -> void:
	guardar(false)
	_quitar_partida()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	interfaz.mostrar_menu()


func _salir_del_juego() -> void:
	guardar(false)
	get_tree().quit()


func _alternar_pausa() -> void:
	if jugador == null:
		return
	get_tree().paused = not get_tree().paused
	if get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if red.es_anfitrion():
			_seguir_para_los_demas()
		interfaz.mostrar_pausa()
	else:
		interfaz.mostrar_juego(jugador, mundo)


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if interfaz and (e.physical_keycode == KEY_ESCAPE or Ajustes.es(e, "pausa")) and interfaz.atras():
		return
	if jugador == null:
		return
	if e.physical_keycode == KEY_ESCAPE or Ajustes.es(e, "pausa"):
		if interfaz.mapa.abierto:
			interfaz.mapa.cerrar()
		elif interfaz.panel.esta_abierto():
			interfaz.panel.cerrar()
		else:
			_alternar_pausa()
	elif Ajustes.es(e, "mapa"):
		if not get_tree().paused:
			interfaz.panel.cerrar()
			interfaz.mapa.alternar()
	elif Ajustes.es(e, "guiar"):
		if not get_tree().paused:
			interfaz.alternar_guia()
			interfaz.panel.avisar("guia.activada" if Ajustes.guia else "guia.desactivada")
	elif Ajustes.es(e, "diario"):
		if not get_tree().paused:
			interfaz.panel.cerrar()
			interfaz.dialogo.mostrar(mundo.historia.misiones.paginas())
	elif e.physical_keycode == KEY_F2:
		if not jugador.invitado:
			Reloj.escala = 1.0 if Reloj.escala > 1.0 else 60.0
	elif e.physical_keycode == KEY_F3:
		if not jugador.invitado:
			mundo.alternar_lluvia()
