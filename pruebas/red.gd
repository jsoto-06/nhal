extends Node
# Prueba de red con dos juegos a la vez en este ordenador (probar_red.sh los lanza):
#   --red-anfitrion  en uno y  --red-invitado  en el otro.

const Guardado := preload("res://nucleo/guardado.gd")

var principal
var anfitrion := true
var _fallos := 0
var _oido := []            # los avisos que le salen a este jugador


func _comprobar(bien: bool, que: String) -> void:
	if not bien:
		_fallos += 1
		print("FALLA: " + que)


# Espera hasta que se cumpla algo, como mucho "segundos".
func _hasta(condicion: Callable, segundos := 30.0) -> bool:
	var fin := Time.get_ticks_msec() + int(segundos * 1000)
	while Time.get_ticks_msec() < fin:
		if condicion.call():
			return true
		await get_tree().process_frame
	return false


func _andar(segundos: float) -> void:
	var j = principal.jugador
	j.usar_entrada_forzada = true
	j.entrada_forzada = Vector2(0, -1)
	await get_tree().create_timer(segundos).timeout
	j.entrada_forzada = Vector2.ZERO


func _ready() -> void:
	var red = principal.red
	if anfitrion:
		await principal.empezar_partida(4321)
		principal.interfaz.dialogo.cerrar()
		principal._abrir_red(true)
		_comprobar(red.es_anfitrion(), "el anfitrión abre la partida")
		print("ABIERTA")
		_comprobar(await _hasta(func(): return red.avatares.size() == 1, 60.0), "el anfitrión ve llegar al invitado")
		if red.avatares.size() == 1:
			var a = red.avatares.values()[0]
			var antes: Vector3 = a.position
			var antes_retirados: int = principal.mundo.retirados.size()  # antes de esperar: el invitado puede adelantarse
			await _andar(3.0)
			_comprobar(await _hasta(func(): return a.position.distance_to(antes) > 3.0), "el anfitrión ve andar al invitado")
			principal.jugador._modelo.golpear()
			_comprobar(await _hasta(func(): return a._modelo.golpes > 0), "el anfitrión ve golpear al invitado")
			principal.jugador.inventario.casillas[30] = {"id": "abrigo", "n": 1}
			_comprobar(principal.jugador.vestir(principal.jugador.inventario, 30), "el anfitrión se pone un abrigo")
			_comprobar(await _hasta(func(): return a.ropa == ["turbante", "capa_pieles"] and a.tintes == [1, 0] and a._modelo._mallas.size() == 2), "el anfitrión ve la ropa del invitado")
			_comprobar(await _hasta(func(): return a.ropa == ["capa_pieles"] and a._modelo._mallas.size() == 1), "y que se quita el turbante")
			var m = principal.mundo
			var j = principal.jugador
			# Con Superdios puesto aquí, el invitado paga y recupera como siempre (lo comprueba él) y esta mochila no cambia
			principal.jugador.cuerpo.dios = true
			var mochila: String = str(principal.jugador.inventario.casillas)
			# El invitado recoge una cosa, deja una hoguera y construye un cimiento: aquí se tiene que ver
			_comprobar(await _hasta(func(): return m.retirados.size() > antes_retirados), "lo que recoge el invitado desaparece aquí")
			_comprobar(await _hasta(func(): return "hoguera" in m.estaciones_cerca(a.position)), "la hoguera del invitado aparece aquí")
			_comprobar(await _hasta(func(): return m.edificio.logica.piezas.size() == 1), "el cimiento del invitado aparece aquí")
			# El suelo: lo que pica uno lo ve el otro
			_comprobar(await _hasta(func(): return not m.terreno.cambios.is_empty()), "lo que pica el invitado cambia el suelo aquí")
			m.remover({Vector2i(300, 300): 1.5})
			# Y al revés: el anfitrión tira algo al suelo
			m.tirar("piedra", 4, a.position)
			_comprobar(await _hasta(func(): return m.edificio.logica.piezas.is_empty()), "el invitado derriba y aquí se cae")
			_comprobar(str(principal.jugador.inventario.casillas) == mochila and not a.has_method("construye_gratis"), "la mochila del anfitrión con Superdios no cambia")
			principal.jugador.cuerpo.dios = false
			# Cofre: mientras lo tiene el invitado, está ocupado; lo que mete se queda
			var cofre = m.cofre_inicial
			_comprobar(await _hasta(func(): return cofre.has_meta("usa")), "el invitado abre el cofre")
			_comprobar(await _hasta(func(): return not cofre.has_meta("usa")), "y lo suelta al cerrarlo")
			_comprobar(cofre.inventario.contar("fibra") == 7, "lo que metió el invitado está en el cofre")
			# Animales: aparece uno al lado del invitado, va a por él y el invitado lo caza
			m.fauna.automatica = false
			for animal in m.fauna.animales.duplicate():
				if not animal.has_method("texto_barra"):  # los jefes se quedan
					m.fauna.retirar(animal)
			_comprobar(m.fauna.presa(a.position + Vector3(1, 0, 0)) == a, "los animales también ven al invitado")
			var presa = m.fauna.crear("rastrillo", a.position + Vector3(1.6, 0, 0))
			presa.vida = 3.0
			presa.set_physics_process(false)  # quieto: si no, a veces se mete en su madriguera antes del golpe
			var rastro: WeakRef = weakref(presa)
			_comprobar(await _hasta(func(): return rastro.get_ref() == null, 40.0), "el invitado lo caza")
			var macho = m.fauna.crear("troton", a.position + Vector3(6, 0, 0), true)
			await _hasta(func(): return false, 1.0)
			macho.avisar_manada(true)
			# Un lobo casi amansado: el invitado le da de comer, se lo gana y le manda esperar
			var lobo = m.fauna.crear("lobo", a.position + Vector3(-1.5, 0, 0))
			lobo.confianza = 5
			lobo.set_physics_process(false)
			_comprobar(await _hasta(func():
				lobo._espera_comida = 0.0
				lobo.global_position = a.position + Vector3(-1.5, 0, 0)
				return lobo.domado, 60.0) and lobo._amo() == a, "el invitado se gana un lobo, y es suyo")
			_comprobar(await _hasta(func(): return not lobo.sigue, 20.0), "y le obedece")
			# Historia: el invitado habla con MERA y la historia avanza para los dos
			var h = m.historia
			_comprobar(await _hasta(func(): return h.misiones.hechos.has("mera"), 60.0), "lo que habla el invitado cuenta en la partida")
			_comprobar(principal.interfaz.dialogo.visible and not get_tree().paused, "el anfitrión lee el diálogo sin detener el juego")
			principal.interfaz.dialogo.cerrar()
			# El invitado juega en inglés: lo que provoca se lee aquí en español
			_comprobar(red._idiomas.values() == ["en"], "sabe en qué idioma juega el invitado")
			_comprobar(await _hasta(func(): return principal.interfaz.dialogo.visible), "el invitado vuelve a hablar con MERA")
			var dicho: String = principal.interfaz.dialogo._que.text
			_comprobar(dicho.begins_with("Lo siguiente:") or dicho.begins_with("Para la baliza"), "y aquí se lee en español: " + dicho)
			_comprobar(a.get_children().any(func(n): return n is Label3D and tr(n.text) == "Jugador 2"), "su nombre, también")
			principal.interfaz.dialogo.cerrar()
			# Jefe: despierta el Ahogado y va a por quien esté allí
			var jefe = m.fauna.ahogado
			h.misiones.hechos["nodo"] = true
			_comprobar(await _hasta(func(): return jefe.estado != "escondido", 40.0), "el jefe despierta con el invitado")
			var vida: float = jefe.vida
			var rastro_jefe: WeakRef = weakref(jefe)
			_comprobar(await _hasta(func(): return rastro_jefe.get_ref() == null or rastro_jefe.get_ref().vida < vida, 40.0), "los golpes del invitado le hieren")
			if rastro_jefe.get_ref():
				rastro_jefe.get_ref().vida = 1.0
			_comprobar(await _hasta(func(): return m.fauna.ahogado_vencido and h.misiones.hechos.has("ahogado"), 40.0), "el invitado lo remata y la historia lo apunta")
			_comprobar(await _hasta(func(): return red.avatares.is_empty(), 40.0), "al irse el invitado desaparece")
			var suyo := func(): return m.visitantes.values().filter(func(v): return v["casillas"].any(func(c): return c != null and c["id"] == "madera"))
			_comprobar(is_instance_valid(lobo) and lobo.dueno == 1 and not lobo.sigue, "su lobo se queda y pasa al anfitrión")
			_comprobar(suyo.call().size() == 1 and m.get_children().all(func(n): return not n.has_method("recoger") or not n.id in ["madera", "capa_pieles", "turbante"]), "lo que llevaba queda apuntado, no por el suelo")
			_comprobar(Guardado.guardar(m, j) and Guardado.leer()["visitantes"].size() == 1 and Guardado.leer()["animales"][0]["clave"] != "", "y se guarda con la partida")
			# Vuelve: recoge lo suyo y su lobo
			_comprobar(await _hasta(func(): return red._mochilas.size() == 1, 60.0), "el invitado vuelve")
			_comprobar(m.visitantes.is_empty() and lobo.dueno == red._claves.keys()[0], "se lleva sus cosas (aquí no queda copia) y su lobo es suyo otra vez")
			_comprobar(await _hasta(func(): return red.avatares.is_empty(), 40.0), "y se va de nuevo")
			# Se le cortó la conexión y aquí aún no se nota: al volver, la de antes se cierra y no hay dos
			var clave: String = m.visitantes.keys()[0]
			red._claves[999] = clave
			red._mochilas[999] = m.visitantes[clave]["casillas"]
			red._personas[999] = m.visitantes[clave]["persona"]
			m.visitantes.clear()
			_comprobar(await _hasta(func(): return red._listos.size() == 1, 60.0), "vuelve tras un corte")
			_comprobar(not red._claves.has(999) and red._claves.size() == 1 and m.visitantes.is_empty(), "y no está dos veces")
			await _hasta(func(): return red.avatares.is_empty(), 40.0)
			_comprobar(suyo.call().size() == 1, "y sus cosas siguen siendo unas")
	else:
		var motivo := [""]
		red.fallo.connect(func(m): motivo[0] = m)
		Guardado.borrar()
		_comprobar(red.unirse("127.0.0.1"), "el invitado llama")
		var entro := await _hasta(func(): return principal.jugador != null and red.jugador != null and red.avatares.size() == 1)
		_comprobar(entro, "el invitado entra y ve al anfitrión " + motivo[0])
		if entro:
			var j = principal.jugador
			var m = principal.mundo
			_comprobar(m.terreno.semilla == 4321, "en el mismo mundo")
			j.mensaje.connect(func(t): _oido.append(t))
			_comprobar(j.invitado and not principal.interfaz.dialogo.visible and m.fauna.animales.all(func(x): return x.marioneta), "de visita: sin diálogos ni animales propios")
			var a = red.avatares.values()[0]
			_comprobar(j.global_position.distance_to(a.position) < 8.0, "aparece junto al anfitrión")
			var antes: Vector3 = a.position
			await _andar(3.0)
			_comprobar(await _hasta(func(): return a.position.distance_to(antes) > 3.0), "el invitado ve andar al anfitrión")
			j._modelo.golpear()
			_comprobar(await _hasta(func(): return a._modelo.golpes > 0), "el invitado ve golpear al anfitrión")
			j.inventario.casillas[30] = {"id": "capa_pieles", "n": 1}
			j.inventario.casillas[31] = {"id": "turbante", "n": 1}
			_comprobar(j.vestir(j.inventario, 30) and j.vestir(j.inventario, 31), "el invitado se viste")
			_comprobar(await _hasta(func(): return a.ropa == ["abrigo"] and a._modelo._mallas.size() == 1), "el invitado ve el abrigo del anfitrión")
			j.inventario.casillas[28] = {"id": "seta_roja", "n": 3}
			_comprobar(j.tenir(0, 1) == "" and j.inventario.contar("seta_roja") == 0, "y tiñe el turbante de rojo")
			await get_tree().create_timer(2.0).timeout
			var libre: int = j.inventario.casillas.find(null)
			_comprobar(j.desvestir(0) and j.puestas() == ["capa_pieles"], "y se quita el turbante")
			j.inventario.casillas[29] = j.inventario.sacar_casilla(libre)  # la prueba pisa luego la primera casilla
			await _foto(j, a)
			# Recoger una cosa pequeña cercana
			var cosa := _cosa_cercana(m, j.global_position)
			_comprobar(not cosa.is_empty(), "hay algo que recoger cerca")
			if not cosa.is_empty():
				m.interactuar(cosa, j.inventario, j.herramienta())
				_comprobar(await _hasta(func(): return m.retirados.has(cosa["clave"]) and not red.pendiente), "lo recogido desaparece y llega a la mochila")
				_comprobar(j.inventario.casillas.any(func(c): return c != null), "la mochila tiene lo recogido")
			# Colocar una hoguera
			j.inventario.anadir("hoguera", 1)
			j.seleccion = j.inventario.casillas.find_custom(func(c): return c != null and c["id"] == "hoguera")
			_comprobar(j.colocar() and not j.colocar(), "pide colocar la hoguera una sola vez")
			_comprobar(await _hasta(func(): return j.inventario.contar("hoguera") == 0 and "hoguera" in j.estaciones_cerca()), "la hoguera aparece y se paga")
			# Construir un cimiento
			j.inventario.anadir("madera", 20)
			var madera: int = j.inventario.contar("madera")
			j.pieza_actual = 0
			j.material_actual = "madera"
			for d in [Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(0, 0, 4), Vector3(0, 0, -4), Vector3(3, 0, 3), Vector3(-3, 0, -3)]:
				j.actualizar_fantasma(j.global_position + d)
				if j.motivo_construir() == "":
					break
			_comprobar(j.construir_colocar(), "pide construir un cimiento " + j.motivo_construir())
			_comprobar(await _hasta(func(): return m.edificio.nodos.size() == 1 and j.inventario.contar("madera") < madera), "el cimiento aparece y se paga")
			# Encima, una pared; se cambia por una ventana y se gira. Y una cama que se pone y se recoge.
			var centro: Vector3 = m.edificio.nodos.values()[0].position
			var borde := centro + Vector3(0, 1.3, 1.5)
			j.elegir_pieza(j.PIEZAS.find("pared"))
			j.actualizar_fantasma(borde)
			_comprobar(j.construir_colocar() and await _hasta(func(): return m.edificio.nodos.size() == 2), "la pared del invitado aparece")
			var k_pared: Vector4i = m.edificio.pieza_cerca(borde, 2.2)
			j.elegir_pieza(j.PIEZAS.find("pared_ventana"))
			j.construir_cambiar(borde)
			_comprobar(await _hasta(func(): return m.edificio.logica.piezas[k_pared]["tipo"] == "pared_ventana"), "la cambia por una ventana")
			j.construir_cambiar(borde)
			_comprobar(await _hasta(func(): return m.edificio.logica.piezas[k_pared].get("giro") == 2) and j.inventario.contar("madera") == madera - 7, "y la gira sin pagar más")
			j.inventario.anadir("cama", 1)
			var cama_en: Vector3 = j.global_position + Vector3(0, 0, 1.5)
			j._dejar("cama", cama_en, 0.0)
			_comprobar(await _hasta(func(): return m.objeto_en(cama_en) != null and j.inventario.contar("cama") == 0), "pone una cama")
			j.construir_demoler(cama_en)
			_comprobar(await _hasta(func(): return m.objeto_en(cama_en) == null and j.inventario.contar("cama") == 1), "y la recoge")
			# Picar el suelo: lo decide el anfitrión y cambia en los dos
			j.inventario.casillas[20] = {"id": "pico_piedra", "n": 1, "d": 40}
			j.seleccion = 20
			await _hasta(func(): return not red.pendiente)
			var picado := func() -> bool: return m.terreno.cambios.has(Vector2i(300, 300)) and m.terreno.cambios.size() > 1
			for giro in 8:
				if m.terreno.cambios.is_empty():
					j.mirar(giro * TAU / 8.0, -0.3)
					j._nivel_t = -100.0
					j.global_position.y += 0.0
					red.pedir("picar_suelo", [j._punto_de_picar(), j.global_position.y + 0.5])
					await _hasta(func(): return not red.pendiente)
			_comprobar(await _hasta(picado), "el suelo picado llega al invitado")
			j.seleccion = 0
			# Lo que tira el anfitrión se ve y se coge
			_comprobar(await _hasta(func(): return _monton(m) != null), "se ve lo que tira el anfitrión")
			var monton = _monton(m)
			if monton:
				red.pedir("coger", [monton.get_meta("red")])
				_comprobar(await _hasta(func(): return j.inventario.contar("piedra") >= 4 and _monton(m) == null), "se coge y desaparece")
			# Derribar
			if not m.edificio.nodos.is_empty():
				j.construir_demoler(centro)
				_comprobar(await _hasta(func(): return m.edificio.nodos.is_empty() and j.inventario.contar("madera") == madera), "se derriba y devuelve la madera")
			# Cofre
			j.inventario.anadir("fibra", 7)
			red.pedir("abrir", [-1])
			_comprobar(await _hasta(func(): return j.cofre_abierto == m.cofre_inicial), "se abre el cofre del anfitrión")
			if j.cofre_abierto:
				await get_tree().create_timer(0.5).timeout
				var casilla: int = j.inventario.casillas.find_custom(func(c): return c != null and c["id"] == "fibra")
				var cuantas: int = j.inventario.casillas[casilla]["n"]
				j.inventario.anadir("fibra", 0)
				principal.interfaz.panel.pasar_al_otro_lado({"inv": j.inventario, "idx": casilla})
				_comprobar(cuantas >= 7 and m.cofre_inicial.inventario.contar("fibra") == cuantas, "la fibra pasa al cofre")
				var sobra: int = cuantas - 7
				if sobra > 0:
					m.cofre_inicial.inventario.quitar("fibra", sobra)
				await get_tree().create_timer(0.5).timeout
				principal.interfaz.panel.cerrar()
			# Necesidades
			var hambre: float = j.cuerpo.hambre
			await get_tree().create_timer(1.0).timeout
			_comprobar(j.cuerpo.hambre < hambre, "el invitado también pasa hambre")
			# Cazar lo que ponga el anfitrión
			_comprobar(await _hasta(func(): return not m.fauna.animales.is_empty()), "se ven los animales del anfitrión")
			var fin := Time.get_ticks_msec() + 30000
			while Time.get_ticks_msec() < fin and m.fauna.animales.any(func(x): return x.especie == "rastrillo"):
				for x in m.fauna.animales:
					if x.especie == "rastrillo":
						j.mirar(atan2(j.global_position.x - x.global_position.x, j.global_position.z - x.global_position.z), -0.3)
						if j.global_position.distance_to(x.global_position) > 1.8:
							j.global_position = x.global_position + Vector3(1.4, 0.3, 0)
							j.mirar(PI / 2.0, -0.3)
				j.aguante = 100.0
				j.atacar(false)
				await get_tree().create_timer(0.7).timeout
			_comprobar(not m.fauna.animales.any(func(x): return x.especie == "rastrillo"), "se caza entre los dos")
			# Un golpe del anfitrión le quita salud
			var salud: float = j.cuerpo.salud
			_comprobar(await _hasta(func(): return j.cuerpo.salud < salud - 1.0, 40.0), "un animal enfadado le hace daño")
			# Ganarse al lobo
			var lobos := func(): return m.fauna.animales.filter(func(x): return x.especie == "lobo")
			_comprobar(await _hasta(func(): return not lobos.call().is_empty()), "ve al lobo")
			j.set_physics_process(false)
			j.inventario.casillas[0] = {"id": "carne_asada", "n": 5}
			j.seleccion = 0
			j.agachado = true
			await get_tree().create_timer(0.5).timeout
			var otro_intento := [0]
			_comprobar(await _hasta(func():
				j.cuerpo.reiniciar()
				var w: Array = lobos.call()
				if not w.is_empty() and not w[0].domado and Time.get_ticks_msec() > otro_intento[0]:
					otro_intento[0] = Time.get_ticks_msec() + 700
					red.pedir("tratar", [w[0].get_meta("red")])
				return not w.is_empty() and w[0].domado, 40.0), "se gana al lobo dándole carne")
			_comprobar(await _hasta(func(): return j.inventario.contar("carne_asada") == 4), "y la carne se gasta")
			j.mandar()
			_comprobar(await _hasta(func(): return not lobos.call()[0].sigue), "con T le manda esperar")
			j.agachado = false
			j.set_physics_process(true)
			# Historia
			var h = m.historia
			j.cuerpo.reiniciar()
			j.global_position = h.lugares["consola"] + Vector3(1.5, 0.3, 0)
			await get_tree().create_timer(1.0).timeout
			j.mirar(PI / 2.0, -0.3)
			j.interactuar()
			_comprobar(await _hasta(func(): return h.misiones.hechos.has("mera")), "el invitado habla con MERA")
			_comprobar(await _hasta(func(): return principal.interfaz.dialogo.visible) and not get_tree().paused, "y lee el diálogo")
			principal.interfaz.dialogo.cerrar()
			_comprobar(h.texto_objetivo().begins_with("Objective: "), "ve el objetivo, en inglés")
			await get_tree().create_timer(1.5).timeout  # que al anfitrión le dé tiempo a cerrar el suyo
			j.interactuar()
			_comprobar(await _hasta(func(): return principal.interfaz.dialogo.visible), "habla otra vez con MERA")
			var dicho: String = principal.interfaz.dialogo._que.text
			_comprobar(dicho.begins_with("Next:") or dicho.begins_with("The beacon still needs"), "y le contesta en inglés: " + dicho)
			principal.interfaz.dialogo.cerrar()
			_comprobar(a.get_children().any(func(n): return n is Label3D and tr(n.text) == "Host"), "el nombre del anfitrión, en inglés")
			for aviso in [tr("aviso.espera"), tr("aviso.colocas") % tr("objeto.hoguera"), tr("obra.recoges") % tr("objeto.cama")]:
				_comprobar(aviso in _oido, "le llega en inglés: " + aviso)
			var raros := _oido.filter(func(t): return RegEx.create_from_string("[áéíóúñ¡¿]|\\b(de|la|el|al|los|una?|que|no se|te)\\b").search(t.to_lower()) != null)
			_comprobar(raros.is_empty() and _oido.size() > 5, "ningún aviso en español (%d) %s" % [_oido.size(), raros])
			# Jefe
			var sitio: Vector3 = h.lugares["nodo"] + Vector3(0, 0.5, -3)
			m.generar_sincrono(sitio, 1)
			j.global_position = sitio
			var jefe = m.fauna.ahogado
			_comprobar(await _hasta(func(): return jefe.visible and jefe.estado != "escondido", 40.0), "se ve despertar al jefe")
			_comprobar(m.fauna.texto_jefe() != "", "con su barra de vida")
			var rastro: WeakRef = weakref(jefe)
			fin = Time.get_ticks_msec() + 60000
			while Time.get_ticks_msec() < fin and not m.fauna.ahogado_vencido and rastro.get_ref():
				var x = rastro.get_ref()
				j.cuerpo.reiniciar()
				j.global_position = x.global_position + Vector3(2.2, 0.3, 0)
				j.mirar(PI / 2.0, -0.3)
				j.aguante = 100.0
				await get_tree().create_timer(0.3).timeout
				j.atacar(false)
				await get_tree().create_timer(0.5).timeout
			_comprobar(await _hasta(func(): return m.fauna.ahogado_vencido and h.misiones.hechos.has("ahogado")), "el jefe cae también para el invitado")
			principal.interfaz.dialogo.cerrar()
			_comprobar(not principal.guardar() and not Guardado.existe(), "el invitado no guarda encima de su partida")
			var llevaba := str(j.inventario.casillas + j.equipo.casillas)
			var sabia: int = j.conocidas.size()
			_comprobar(llevaba.contains("turbante") and llevaba.contains("capa_pieles") and llevaba.contains("madera"), "se va con sus cosas")
			j.cuerpo.hambre = 37.0
			await get_tree().create_timer(5.5).timeout
			principal._salir_al_menu()
			_comprobar(principal.jugador == null and not red.activa() and not Guardado.existe(), "salir deja todo como estaba")
			for vez in 2:  # la segunda, como si se hubiera cortado la conexión
				await get_tree().create_timer(3.0).timeout
				red.unirse("127.0.0.1")
				_comprobar(await _hasta(func(): return red._devuelto, 60.0), "vuelve a entrar")
				j = principal.jugador
				_comprobar(j != null and str(j.inventario.casillas + j.equipo.casillas) == llevaba and j.puestas() == ["capa_pieles"], "y tiene lo mismo que llevaba, con su ropa puesta")
				_comprobar(j != null and j.conocidas.size() == sabia and absf(j.cuerpo.hambre - 36.0) < 2.0, "sus recetas y su hambre")
				_comprobar(await _hasta(func(): return principal.mundo.fauna.animales.any(func(x): return x.especie == "lobo" and x.dueno == red.multiplayer.get_unique_id())), "y su lobo")
				await get_tree().create_timer(1.0).timeout
				principal._salir_al_menu()
	print("RED %s: %s" % ["anfitrión" if anfitrion else "invitado", "todo bien" if _fallos == 0 else "%d fallos" % _fallos])
	red.cerrar()
	get_tree().quit()


# Con ventana y "--salida=carpeta", guarda una imagen de lo que ve el invitado.
func _foto(j, a) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--salida="):
			await get_tree().create_timer(4.0).timeout
			j.global_position = a.position + Vector3(1.2, 0.3, 4.0)
			j.mirar(0.0, -0.25)
			await get_tree().create_timer(2.0).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.substr(9) + "/31_multijugador.png")


func _monton(m) -> Node:
	for n in m.get_children():
		if n.has_method("recoger") and n.id == "piedra" and not n.is_queued_for_deletion():
			return n
	return null


# Algo que se coge con la mano (rama, piedra o fibra) en los trozos de alrededor.
func _cosa_cercana(m, pos: Vector3) -> Dictionary:
	for t in m.trozos.values():
		var r: PackedFloat32Array = t.recolectables
		for k in range(r.size() / 9):
			var clave := Vector3i(t.cx, t.cz, k)
			if int(r[k * 9]) <= 2 and not m.retirados.has(clave) and Vector2(r[k * 9 + 1] - pos.x, r[k * 9 + 3] - pos.z).length() < 60.0:
				return {"clave": clave, "tipo": int(r[k * 9]), "esc": r[k * 9 + 4]}
	return {}
