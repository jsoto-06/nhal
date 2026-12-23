extends Node
# Arranca una partida de verdad con ventana, hace capturas a distintas horas y mide las imágenes por segundo:
#   ..\godot\Godot_v4.8-stable_win64_console.exe --path . --resolution 1280x720 -- --captura --salida=C:\carpeta

var principal


func _ready() -> void:
	var carpeta := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			carpeta = a.substr(9)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var ui = preload("res://interfaz/interfaz.gd").new()
	add_child(ui)
	for i in 5:
		await get_tree().process_frame
	await _pantalla(carpeta, "0a_menu")
	ui._abrir_opciones("menu")
	await _pantalla(carpeta, "0b_opciones")
	ui._mostrar("sonido")
	await _pantalla(carpeta, "0c_sonido")
	ui._mostrar("")
	await principal.empezar_partida(12345)
	var j = principal.jugador
	var m = principal.mundo
	Reloj.activo = false
	await _esperar_mundo(m)
	await _foto(carpeta, "1_manana", 9.0, 0.0, -0.25, 0.0, j)
	await _foto(carpeta, "2_bosque", 11.0, 0.0, -0.2, 0.0, j, Vector3(0, 0, -150))
	await _foto(carpeta, "3_atardecer", 19.4, PI / 2, -0.15, 0.0, j, Vector3(0, 0, 0))
	await _foto(carpeta, "4_noche", 0.5, 0.0, -0.3, 0.0, j, Vector3(0, 0, 0))
	await _foto(carpeta, "5_lluvia", 14.0, PI, -0.2, 1.0, j, Vector3(0, 0, 0))
	ui.mostrar_juego(j, m)
	j.inventario.anadir("hacha_piedra", 1)
	j.inventario.anadir("pico_piedra", 1)
	j.inventario.anadir("madera", 14)
	j.inventario.anadir("piedra", 9)
	j.inventario.anadir("rama", 7)
	j.inventario.anadir("fibra", 23)
	m.cofre_inicial.inventario.anadir("madera", 20)
	j.global_position = m.cofre_inicial.global_position + Vector3(0.9, 0.5, 1.4)
	j.mirar(PI + 0.5, -0.3)
	await _esperar_mundo(m)
	await _foto(carpeta, "9_cofre_cerca", 10.0, PI + 0.5, -0.3, 0.0, j)
	ui.panel.abrir(m.cofre_inicial)
	await _pantalla(carpeta, "9b_mochila_cofre")
	ui.panel.cerrar()
	j.inventario.anadir("cuerda", 2)
	j.inventario.anadir("madera", 6)
	var mesa = m.colocar("mesa", j.global_position + Vector3(-1.6, 0, -1.2))
	var fuego = m.colocar("hoguera", j.global_position + Vector3(2.4, 0, -0.6))
	ui.panel.abrir()
	await _pantalla(carpeta, "10_fabricar")
	ui.panel.cerrar()
	await _refugio(carpeta, ui, j, m)
	Reloj.hora = 22.0
	await _foto(carpeta, "11_noche_hoguera", 22.0, PI + 0.9, -0.2, 0.0, j)
	await _foto(carpeta, "7_interfaz", 9.0, 0.0, -0.25, 0.0, j, Vector3(0, 0, 0))
	ui.mostrar_pausa()
	await _pantalla(carpeta, "8_pausa")
	ui.mostrar_juego(j, m)
	await _foto(carpeta, "6_mar", 13.0, PI, -0.1, 0.0, j, Vector3(0, 0, 60))
	# Rendimiento: unos segundos mirando al bosque, con trozos ya cargados.
	Reloj.hora = 11.0
	m.lluvia_objetivo = 0.0
	m.intensidad_lluvia = 0.0
	j.global_position = m.terreno.punto_inicial() + Vector3(0, 1.0, -150)
	await _esperar_mundo(m)
	var t0 := Time.get_ticks_msec()
	var imagenes := 0
	var peor := 0.0
	var anterior := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6000:
		j.mirar(imagenes * 0.01, -0.2)
		await get_tree().process_frame
		imagenes += 1
		var ahora := Time.get_ticks_msec()
		peor = maxf(peor, ahora - anterior)
		anterior = ahora
	print("RENDIMIENTO: %.0f imágenes por segundo de media, la imagen más lenta tardó %.0f ms, %d trozos cargados" % [imagenes / 6.0, peor, m.trozos.size()])
	get_tree().quit()


func _esperar_mundo(m) -> void:
	for i in 600:
		await get_tree().process_frame
		OS.delay_msec(10)
		if not m.hay_trabajo_pendiente() and i > 30:
			break
	for i in 10:
		await get_tree().process_frame


func _foto(carpeta: String, nombre: String, hora: float, yaw: float, pitch: float, lluvia: float, j, desplazar := Vector3.ZERO) -> void:
	var m = principal.mundo
	if desplazar != Vector3.ZERO:
		var p: Vector3 = m.terreno.punto_inicial() + desplazar
		p.y = m.terreno.altura(p.x, p.z) + 1.0
		j.global_position = p
		j.velocity = Vector3.ZERO
	Reloj.hora = hora
	m.clima_automatico = false
	m.lluvia_objetivo = lluvia
	m.intensidad_lluvia = lluvia
	j.mirar(yaw, pitch)
	await _esperar_mundo(m)
	for i in 20:
		await get_tree().process_frame
	var imagen := get_viewport().get_texture().get_image()
	imagen.save_png(carpeta.path_join(nombre + ".png"))
	print("captura ", nombre)


func _pantalla(carpeta: String, nombre: String) -> void:
	for i in 5:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))
	print("captura ", nombre)


# Levanta un refugio de verdad con la misma API que usa el jugador y lo fotografía.
func _refugio(carpeta: String, ui, j, m) -> void:
	var Jug = preload("res://entidades/jugador.gd")
	var Cons = preload("res://sistemas/construccion.gd")
	var o: Vector3 = m.terreno.punto_inicial()
	var base := Vector3.ZERO
	for paso in 40:
		for signo in [1, -1]:
			var p := Vector3(o.x + signo * paso * 3.0, 0, o.z - 14.0 - paso)
			var lg = Cons.new()
			var a: Array = lg.candidatos("cimiento", p, m.terreno)
			var b: Array = lg.candidatos("cimiento", p + Vector3(3, 0, 0), m.terreno)
			if a[0]["motivo"] == "" and b[0]["motivo"] == "" and a[0]["key"] + Vector4i(1, 0, 0, 0) == b[0]["key"] or false:
				if base == Vector3.ZERO:
					base = Vector3(a[0]["centro"].x, a[0]["y"], a[0]["centro"].z)
	var inv = j.inventario
	inv.peso_max = 0.0
	inv.casillas.fill(null)
	inv.anadir("martillo", 1)
	inv.anadir("madera", 80)
	inv.anadir("piedra", 40)
	j.seleccion = 0
	j.usar_entrada_forzada = true
	j.alternar_construir()
	var ix := floori(base.x / 3.0)
	var iz := floori(base.z / 3.0)
	var cx0 := ix * 3.0 + 1.5
	var cz0 := iz * 3.0 + 1.5
	var y0: float = base.y
	j.global_position = base + Vector3(0, 1, 7)
	var poner := func(tipo: String, punto: Vector3, mat := "madera"):
		j.pieza_actual = Jug.PIEZAS.find(tipo)
		j.material_actual = mat
		j.actualizar_fantasma(punto)
		j.construir_colocar()
	poner.call("cimiento", Vector3(cx0, y0, cz0))
	poner.call("cimiento", Vector3(cx0 + 3, y0, cz0))
	for x in [cx0, cx0 + 3.0]:
		poner.call("pared", Vector3(x, y0 + 1.5, iz * 3.0))
	poner.call("pared_ventana", Vector3(cx0 + 3, y0 + 1.5, iz * 3.0 + 3), "piedra")
	poner.call("pared_puerta", Vector3(cx0, y0 + 1.5, iz * 3.0 + 3))
	poner.call("pared", Vector3(ix * 3.0, y0 + 1.5, cz0), "piedra")
	poner.call("pared", Vector3(ix * 3.0 + 6, y0 + 1.5, cz0), "piedra")
	poner.call("techo", Vector3(cx0, y0 + 3, cz0))
	poner.call("techo", Vector3(cx0 + 3, y0 + 3, cz0))
	# Un suelo en voladizo, para ver el fantasma
	j.global_position = Vector3(cx0 + 1.5, y0 + 0.5, cz0 - 6.5)
	j.pieza_actual = Jug.PIEZAS.find("suelo")
	j.material_actual = "madera"
	j.actualizar_fantasma(Vector3(cx0 + 6, y0, cz0))
	j.mensaje.emit("")
	await _foto(carpeta, "12_refugio", 14.0, PI, -0.22, 0.0, j)
	Reloj.hora = 21.0
	await _foto(carpeta, "13_refugio_noche", 21.0, PI, -0.22, 0.0, j)
	j.alternar_construir()
	m.edificio.ocultar_fantasma()
	# Supervivencia: cama y hoguera dentro y fuera del refugio, plantas, barras y avisos
	m.colocar("cama", Vector3(cx0 + 3, y0 + 0.5, cz0))
	m.colocar("hoguera", Vector3(cx0 + 0.5, y0, cz0 - 5.0))
	j.cuerpo.hambre = 35.0
	j.cuerpo.sed = 15.0
	j.cuerpo.calor = 30.0
	j.cuerpo.herir("corte")
	j.global_position = Vector3(cx0 + 1.5, y0 + 0.3, cz0 - 7.5)
	await _foto(carpeta, "14_supervivencia", 19.0, PI, -0.3, 0.0, j)
	var planta := Vector3.ZERO
	for t in m.trozos.values():
		for k in t.recolectables.size() / 9:
			var p := Vector3(t.recolectables[k * 9 + 1], t.recolectables[k * 9 + 2], t.recolectables[k * 9 + 3])
			if int(t.recolectables[k * 9]) == 5 and (planta == Vector3.ZERO or p.distance_to(o) < planta.distance_to(o)):
				planta = p
	j.global_position = planta + Vector3(1.3, 0.3, 1.6)
	await _foto(carpeta, "15_bayas", 12.0, 0.0, -0.45, 0.0, j)
	j.morir()
	await _foto(carpeta, "16_muerte", 12.0, 0.0, -0.3, 0.0, j)
	# Animales y jefe
	j.aviso_muerte = 0.0
	m.fauna.automatica = false
	for a in m.fauna.animales.duplicate():
		if a != m.fauna.guardian:
			m.fauna.retirar(a)
	j.cuerpo.reiniciar()
	j.inventario.casillas.fill(null)
	j.inventario.anadir("lanza", 1)
	j.seleccion = 0
	var pradera: Vector3 = o + Vector3(0, 0, -40)
	pradera.y = m.terreno.altura(pradera.x, pradera.z)
	j.global_position = pradera + Vector3(0, 0.3, 0)
	m.generar_sincrono(j.global_position, 2)
	m.fauna.crear_manada(pradera + Vector3(-1, 0, -9))
	m.fauna.crear("rastrillo", pradera + Vector3(3, 0, -6))
	await _foto(carpeta, "17_manada", 12.0, 0.0, -0.3, 0.0, j)
	var g = m.fauna.guarida
	m.generar_sincrono(g, 2)
	j.global_position = g + Vector3(0, 0.5, 11)
	await _foto(carpeta, "18_guardian", 12.0, 0.0, -0.3, 0.0, j)
	# Historia
	var h = m.historia
	for par in [["19_consola", "consola", 12.0, 3.5], ["20_ruina", "ruina", 23.0, 7.0]]:
		var lugar: Vector3 = h.lugares[par[1]]
		m.generar_sincrono(lugar, 2)
		j.global_position = lugar + Vector3(0, 0.5, par[3])
		if par[1] == "consola":
			ui.dialogo.mostrar(h.misiones.datos()["principales"][2]["al_cumplir"].slice(1))
		await _foto(carpeta, par[0], par[2], 0.0, -0.25, 0.0, j)
		ui.dialogo.cerrar()
	for par in [["21_imani", "imani", 10.0, 4.0], ["22_nodo", "nodo", 19.0, 9.0], ["23_sable", "sable", 11.0, 4.0], ["24_cumbre", "nodo2", 13.0, 14.0], ["25_teo", "teo", 17.0, 7.0], ["26_vidrio", "nodo3", 12.0, 9.0], ["28_reunion", "reunion", 18.0, 4.0], ["29_cumbres", "cumbre", 12.0, 12.0], ["30_corazon", "corazon", 12.0, 8.0]]:
		var sitio: Vector3 = h.lugares[par[1]]
		h.misiones.hechos["nodo"] = par[1] == "nodo"
		if par[1] == "nodo3":
			h.misiones.hechos["nodo3"] = true
		m.generar_sincrono(sitio, 2)
		j.global_position = sitio + Vector3(0, 0.5, par[3])
		await _foto(carpeta, par[0], par[2], 0.0, -0.2, 0.0, j)
		if par[1] == "nodo3":  # el reflejo en plena pelea
			m.fauna.poner_espejismo(sitio + Vector3(5, 0, 1))  # arriba se retiraron todos los animales
			var fantasma = m.fauna.espejismo
			fantasma.visible = true
			fantasma.cambiar("perseguir")
			await _foto(carpeta, "27_reflejo", 12.0, 0.0, -0.45, 0.0, j)
