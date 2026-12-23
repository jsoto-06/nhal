extends Node
# La ropa: fabricar, ponérsela, quitársela, verla en el cuerpo, que haga efecto y que se guarde.
#   godot --headless --path . res://pruebas/ropa.tscn -- --foto

const Guardado := preload("res://nucleo/guardado.gd")
const Inventario := preload("res://sistemas/inventario.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Ropa := preload("res://arte/ropa.gd")
const Red := preload("res://nucleo/red.gd")
const TEJEDOR := ["yelmo_tejedor", "coraza_tejedora", "perneras_tejedoras", "botas_tejedoras", "guantes_tejedores", "manto_tejedor", "nucleo_tejedor"]
var _mal := 0


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Guardado.ruta = "user://pruebas_ropa.sav"
	Guardado.borrar()
	var p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	p.interfaz.dialogo.cerrar()
	var j = p.jugador
	var inv = j.inventario
	var panel = p.interfaz.panel
	inv.casillas.fill(null)

	for id in Objetos.ids():
		if Objetos.hueco(id) != "":
			_ver("%s tiene hueco conocido y forma en 3D" % id, Objetos.hueco(id) in j.HUECOS and Ropa.existe(id))

	# Cada prenda se puede fabricar, hace algo y se descubre
	var Recetas = load("res://sistemas/recetas.gd")
	for id in Objetos.ids():
		if Objetos.hueco(id) == "":
			continue
		var r: Dictionary = Recetas.todas().get(id, {})
		var bolsa := Inventario.new(20)
		for ing in r.get("ingredientes", {}):
			bolsa.anadir(ing, r["ingredientes"][ing])
		_ver("%s se fabrica, sirve de algo y tiene dibujo" % id, Recetas.fabricar(id, bolsa, [r.get("estacion")])["ok"] and bolsa.contar(id) == 1
			and Objetos.efectos_texto(id) != "" and Objetos.icono(id) != null)
	for h in j.HUECOS:
		_ver("hay algo que ponerse en: " + h, Objetos.ids().any(func(id): return Objetos.hueco(id) == h))
	for conjunto in [["capucha_piel", "chaleco_piel", "pantalon_piel", "botas_piel", "guantes_piel", "capa_pieles", "cinturon_bolsas"], ["turbante", "camisa_fibra", "pantalon_fibra", "sandalias_fibra", "mitones_fibra"], ["abrigo", "pantalon_piel", "cinturon_bolsas"],
			["casco_cuero", "peto_cuero", "pantalon_curtido", "botas_curtidas", "guantes_curtidos"], ["sombrero_velo"], ["turbante", "tunica_desierto", "guantes_curtidos", "botas_duna", "gafas_vidrio"],
			["gorro_cumbres", "parka_cumbres", "pantalon_cumbres", "botas_cumbres", "guantes_cumbres", "mochila_cuero"], TEJEDOR]:
		j._modelo.vestir(conjunto)
		_ver("un conjunto de %d se ve entero" % conjunto.size(), j._modelo._mallas.size() == conjunto.size())
	j._modelo.vestir(["abrigo", "pantalon_piel"])
	_ver("bajo el abrigo, el pantalón va sin cintura", j._modelo._mallas[1].mesh.resource_path.contains("con_abrigo"))
	j._modelo.vestir([])

	# Fabricar y ponerse
	inv.anadir("fibra", 6)
	_ver("se fabrica un turbante", j.fabricar("turbante") and inv.contar("turbante") == 1)
	_ver("en la mochila no se ve ni cuenta como puesto", j.puestas().is_empty() and j._modelo._mallas.is_empty())
	panel.abrir()
	panel.vestir(panel._casillas_ui[0])
	_ver("con clic derecho te lo pones", j.puestas() == ["turbante"] and inv.contar("turbante") == 0)
	_ver("y se ve en el cuerpo", j._modelo._mallas.size() == 1 and j._modelo._mallas[0].mesh.get_surface_count() > 0)

	# Cada cosa en su hueco
	inv.anadir("piedra", 3)
	inv.anadir("abrigo", 1)
	_ver("una piedra no se viste", not Inventario.mover(inv, 0, j.equipo, 1) and not j.vestir(inv, 0) and inv.contar("piedra") == 3)
	_ver("un abrigo no va en la cabeza", not Inventario.mover(inv, 1, j.equipo, 0) and inv.contar("abrigo") == 1)
	_ver("ni se cambia una piedra por lo puesto", not Inventario.mover(j.equipo, 0, inv, 0) and j.puestas() == ["turbante"])
	_ver("el abrigo se pone en el torso", j.vestir(inv, 1) and j.puestas() == ["turbante", "abrigo"])

	# La espalda: capa o mochila, y cambiarlas de golpe
	inv.anadir("mochila_cuero", 1)
	inv.anadir("capa_pieles", 1)
	var donde := func(id): return inv.casillas.find_custom(func(c): return c != null and c["id"] == id)
	j.vestir(inv, donde.call("mochila_cuero"))
	_ver("la mochila puesta deja cargar 80 kg", inv.peso_max == 80.0 and not j._modelo._bolsa.visible)
	j.vestir(inv, donde.call("capa_pieles"))
	_ver("al ponerte la capa, la mochila vuelve a la bolsa", inv.contar("mochila_cuero") == 1 and j.puestas() == ["turbante", "abrigo", "capa_pieles"] and inv.peso_max == 60.0)

	# Quitarse la mochila con más peso del que se puede sin ella: se puede mover, no cargar más
	j.vestir(inv, donde.call("mochila_cuero"))
	inv.anadir("madera", 33)
	j.desvestir(5)
	var hueco: int = inv.casillas.find(null)
	_ver("pasado de peso puedes ordenar la mochila, no coger más", inv.peso_total() > 60.0 and Inventario.mover(inv, donde.call("madera"), inv, hueco) and inv.cuanto_cabe("piedra", 1) == 0)
	inv.quitar("madera", 33)
	j.vestir(inv, donde.call("capa_pieles"))

	# Mochila llena: no se pierde nada al quitarse algo
	var antes: Array = inv.casillas.duplicate(true)
	for i in inv.casillas.size():
		if inv.casillas[i] == null:
			inv.casillas[i] = {"id": "venda", "n": 1}
	_ver("con la mochila llena no te lo quitas y no se pierde", not j.desvestir(0) and j.puestas().size() == 3)
	inv.casillas = antes

	# Efecto: puesto abriga, guardado no
	var frio := {"noche": true, "frio_altura": 20.0}
	var con: Dictionary = frio.duplicate()
	con["abriga"] = j.ropa("frio")
	_ver("la capa puesta abriga", j.cuerpo.temperatura_objetivo(con) > j.cuerpo.temperatura_objetivo(frio))

	_ver("varias prendas suman", j.ropa("frio") == 68.0 and j.ropa("golpes") == 20.0)
	_ver("y hay un tope", Objetos.sumar(["abrigo", "capa_pieles", "abrigo", "capa_pieles"], "lluvia") == 90.0)
	var lluvia := {"noche": true, "lluvia": 1.0}
	var seco: Dictionary = lluvia.duplicate()
	seco["impermeable"] = j.ropa("lluvia") / 100.0
	_ver("la ropa quita frío de la lluvia", j.cuerpo.temperatura_objetivo(seco) > j.cuerpo.temperatura_objetivo(lluvia) + 10.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ver("en el juego el cuerpo nota la ropa puesta", j.ambiente.get("abriga") == 68.0 and j.ambiente.get("impermeable") == 0.75)
	j.esquivando = 0.0
	j.bloqueando = false
	j.cuerpo.salud = 100.0
	j.recibir_golpe(20.0, j.global_position + Vector3.RIGHT, "una prueba")
	_ver("un golpe de 20 te quita 16", absf(j.cuerpo.salud - 84.0) < 0.1)
	j.cuerpo.reiniciar()

	# Los peligros de cada región
	var t = p.mundo.terreno
	var sitio: Vector3 = j.global_position
	var lluvia_de_antes: float = p.mundo.intensidad_lluvia
	var probar := func(x: float, z: float, hora: float, prendas: Array) -> void:
		j.equipo.casillas.fill(null)
		for id in prendas:
			j.equipo.casillas[j.HUECOS.find(Objetos.hueco(id))] = {"id": id, "n": 1}
		j.global_position = Vector3(x, t.altura(x, z) + 2.0, z)
		Reloj.hora = hora
		p.mundo.intensidad_lluvia = 1.0
		p.mundo.lluvia_objetivo = 1.0
		j._supervivencia(0.01)
	probar.call(t.desierto.x + 45.0, t.desierto.y, 12.0, [])
	_ver("en el desierto el mal tiempo es una tormenta de arena, no lluvia", j.ambiente["arena"] > 0.9 and j.ambiente["lluvia"] == 0.0 and p.mundo.texto_clima() == "Tormenta de arena")
	_ver("y avisa", ", ".join(j.cuerpo.estados()).contains("Tormenta de arena"))
	j.cuerpo.salud = 60.0
	j.cuerpo.avanzar(20.0, j.ambiente)
	_ver("sin cubrirte hace daño", j.cuerpo.salud < 55.0)
	for i in 30:
		j.cuerpo.avanzar(20.0, {"arena": 1.0})
		j.cuerpo.hambre = 80.0
		j.cuerpo.sed = 80.0
	_ver("pero por sí sola no mata", absf(j.cuerpo.salud - 25.0) < 0.1)
	probar.call(t.desierto.x + 45.0, t.desierto.y, 12.0, ["turbante", "tunica_desierto", "botas_duna", "gafas_vidrio"])
	_ver("la ropa del desierto para la arena y el sol", j.ambiente["arena"] == 0.0 and j.ropa("sol") == 100.0)
	probar.call(t.pantano.x, t.pantano.y, 0.0, [])
	_ver("de noche en el pantano pican los insectos y llueve", j.ambiente["insectos"] and j.ambiente["lluvia"] == 1.0 and j.ambiente["arena"] == 0.0)
	probar.call(t.pantano.x, t.pantano.y, 0.0, ["sombrero_velo", "peto_cuero", "pantalon_curtido", "botas_curtidas"])
	_ver("bien cubierto, no", not j.ambiente["insectos"])
	_ver("el conjunto de las Cumbres aguanta la noche en lo más alto sin capa",
		j.cuerpo.temperatura_objetivo({"noche": true, "frio_altura": 55.0, "abriga": Objetos.sumar(["gorro_cumbres", "parka_cumbres", "pantalon_cumbres", "botas_cumbres", "guantes_cumbres"], "frio")}) >= 35.0)
	# El traje de los Tejedores: caídas, aguante y luz
	probar.call(sitio.x, sitio.z, 12.0, [])
	j.cuerpo.reiniciar()
	j.aterrizar(12.9)
	var dano_sin: float = 100.0 - j.cuerpo.salud
	j.cuerpo.reiniciar()
	probar.call(sitio.x, sitio.z, 12.0, ["botas_tejedoras"])
	j.cuerpo.salud = 100.0
	j.aterrizar(12.9)
	_ver("las botas tejedoras amortiguan las caídas", dano_sin > 5.0 and absf((100.0 - j.cuerpo.salud) - dano_sin * 0.4) < 0.5)
	probar.call(t.desierto.x + 45.0, t.desierto.y, 12.0, TEJEDOR)
	inv.cambiado.emit()
	j.cuerpo.reiniciar()
	j.aterrizar(40.0)
	_ver("con el manto, del todo", j.cuerpo.salud == 100.0 and j.cuerpo.males.is_empty())
	_ver("el traje entero para el sol, la arena y más de la mitad de los golpes", j.ropa("sol") == 100.0 and j.ambiente["arena"] == 0.0 and j.ropa("golpes") == 60.0)
	_ver("el yelmo alumbra", j._modelo._luz != null and j._modelo._luz.visible)
	j.aguante = 0.0
	j._pausa_recarga = 0.0
	j.actualizar_aguante(1.0, false)
	_ver("el núcleo recupera el aguante más deprisa", absf(j.aguante - 16.0) < 0.1)
	j.aguante = 100.0
	j._modelo.vestir([])
	_ver("y se apaga al quitárselo", not j._modelo._luz.visible)
	p.mundo.intensidad_lluvia = lluvia_de_antes
	p.mundo.lluvia_objetivo = lluvia_de_antes
	j.global_position = sitio
	j.equipo.casillas.fill(null)
	for par in [[0, "turbante"], [1, "abrigo"], [5, "capa_pieles"]]:
		j.equipo.casillas[par[0]] = {"id": par[1], "n": 1}
	j.cuerpo.reiniciar()
	inv.cambiado.emit()

	# La ficha compara con lo que llevas en ese hueco
	var ficha: String = panel.texto_ficha("mochila_cuero", false)
	_ver("la ficha dice lo que ganas y lo que pierdes", ficha.contains("mejor +20 kg") and ficha.contains("peor -40)") and ficha.contains("capa de pieles"))
	_ver("la de una prenda puesta no compara", not panel.texto_ficha("abrigo", true).contains("mejor") and panel.texto_ficha("abrigo", true).contains("puesta"))
	panel._ver_personaje(true)
	_ver("el vestidor enseña lo mismo que llevas", panel._vestidor._modelo._mallas.size() == 3 and panel._vestidor._suma.text.contains("+68"))
	panel.pasar_raton(panel._casillas_ui[donde.call("mochila_cuero")])
	_ver("la ficha sale con el ratón encima de una prenda", panel._ficha.visible)
	panel.pasar_raton(panel._casillas_ui[0])
	_ver("y no con una piedra", not panel._ficha.visible)
	panel._ver_personaje(false)

	# Teñir
	var sin_tinte := []
	for id in Objetos.ids():
		if Objetos.hueco(id) != "" and not preload("res://arte/ropa.gd").tenible(id):
			sin_tinte.append(id)
	print("no se tiñen: ", sin_tinte)
	_ver("casi toda la ropa se puede teñir", sin_tinte.size() < 6)
	_ver("sin seta roja no se tiñe", j.tenir(1, 1).begins_with("Te falta") and j.tintes() == [0, 0, 0])
	inv.anadir("seta_roja", 4)
	_ver("teñir gasta el material", j.tenir(1, 1) == "" and inv.contar("seta_roja") == 1 and j.tintes() == [0, 1, 0])
	_ver("se ve en el cuerpo y en el vestidor", j._modelo._tintes == [0, 1, 0] and j._modelo._mallas[1].get_surface_override_material(0) != load("res://arte/ropa.gd")._material(j._modelo._mallas[1].mesh.surface_get_name(0)))
	var rojo := Inventario.new(3)
	_ver("el color va con la prenda al pasarla a un cofre", Inventario.mover(j.equipo, 1, rojo, 0) and Inventario.trasladar(rojo, 0, inv) == 1)
	var abr: int = donde.call("abrigo")
	_ver("y al tirarla y recogerla", inv.casillas[abr]["d"] == 1)
	j.tirar(abr)
	var suelto = p.mundo.get_children().filter(func(n): return n.has_method("recoger") and n.id == "abrigo")[0]
	suelto.recoger(inv)
	abr = donde.call("abrigo")
	j.seleccion = abr
	j._desgastar("")
	j.seleccion = 0
	_ver("tampoco lo pierde al dar golpes con ella en la mano", inv.casillas[abr]["d"] == 1)
	j.equipo.casillas[1] = {"id": "abrigo", "n": 1}
	_ver("se cambia un abrigo por otro de otro color", j.vestir(inv, abr) and j.tintes()[1] == 1 and not inv.casillas[abr].has("d"))
	inv.casillas[abr] = null
	inv.quitar("seta_roja", 1)

	# La red: lo que llega de fuera no puede colar cosas raras
	_ver("la ropa viaja entera", Red._ropa_de(Red._ropa_en_bytes(j.puestas())) == j.puestas())
	_ver("y lo que no es ropa se descarta", Red._ropa_de(PackedByteArray([0, 1, 255])).is_empty())

	# Guardar y cargar
	panel.cerrar()
	_ver("se guarda", Guardado.guardar(p.mundo, j))
	var d := Guardado.leer()
	j.equipo.casillas.fill(null)
	inv.casillas.fill(null)
	inv.cambiado.emit()
	_ver("(vaciado antes de cargar)", j._modelo._mallas.is_empty())
	d["cosas"] = []
	d["animales"] = []
	Guardado.aplicar_jugador(d, p.mundo, j)
	_ver("al cargar sigue puesto y se ve", j.puestas() == ["turbante", "abrigo", "capa_pieles"] and j._modelo._mallas.size() == 3 and j.tintes() == [0, 1, 0])
	_ver("y la mochila no se duplica", inv.contar("mochila_cuero") == 1 and inv.contar("capa_pieles") == 0)
	# Una partida de antes de la ropa: lo que llevabas en la mochila se te pone
	d["jugador"].erase("equipo")
	d["jugador"]["casillas"] = inv.casillas.duplicate(true)
	d["jugador"]["casillas"][10] = {"id": "abrigo", "n": 1}
	Guardado.aplicar_jugador(d, p.mundo, j)
	_ver("una partida antigua te viste con lo que llevabas", j.puestas() == ["abrigo", "mochila_cuero"] and inv.contar("abrigo") == 0 and inv.peso_max == 80.0)
	Guardado.borrar()

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			for par in [[0, "yelmo_tejedor"], [1, "coraza_tejedora"], [2, "perneras_tejedoras"], [3, "botas_tejedoras"], [4, "guantes_tejedores"], [6, "nucleo_tejedor"]]:
				j.equipo.casillas[par[0]] = {"id": par[1], "n": 1, "d": 1}
			for id in ["cuero_curtido", "casco_cuero", "peto_cuero", "pantalon_curtido", "botas_curtidas", "guantes_curtidos", "sombrero_velo", "tunica_desierto", "botas_duna", "gafas_vidrio"]:
				inv.anadir(id, 1)
			inv.anadir("capa_pieles", 1, 4)
			inv.anadir("baya", 8)
			inv.cambiado.emit()
			panel.abrir()
			panel._ver_personaje(true)
			for i in 40: await get_tree().process_frame
			panel.pasar_raton(panel._casillas_ui[inv.casillas.find_custom(func(c): return c != null and c["id"] == "capa_pieles")])
			for i in 5: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.substr(9) + "/ropa_ficha.png")
			panel.pasar_raton(null)
			panel.elegir_prenda(1)
			panel._vestidor._contar_tinte(5)
			for i in 5: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.trim_prefix("--salida=") + "/ropa_panel.png")
			panel.cerrar()
			for q in [["pantano", t.pantano, 6.8, ["sombrero_velo", "peto_cuero", "pantalon_curtido", "botas_curtidas", "guantes_curtidos", "mochila_cuero"], 0.0], ["desierto", t.desierto, 11.0, ["turbante", "tunica_desierto", "pantalon_fibra", "botas_duna", "guantes_curtidos", "gafas_vidrio"], 1.0],
					["cumbres", t.cumbres, 11.0, ["gorro_cumbres", "parka_cumbres", "pantalon_cumbres", "botas_cumbres", "guantes_cumbres", "mochila_cuero"], 0.0],
					["noche", Vector3(sitio.x - 20.0, sitio.z - 30.0, 0), 23.0, TEJEDOR, 0.0]]:
				probar.call(q[1].x + 45.0, q[1].y + 20.0, q[2], q[3])
				p.mundo.intensidad_lluvia = q[4]
				p.mundo.lluvia_objetivo = q[4]
				inv.cambiado.emit()
				j.mirar(j.rumbo() + PI - 0.5, -0.12)
				j._brazo.spring_length = 3.2
				for i in 200: await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(a.trim_prefix("--salida=") + "/ropa_%s.png" % q[0])
			j.global_position = sitio
			p.mundo.intensidad_lluvia = 0.0
			p.mundo.lluvia_objetivo = 0.0
			Reloj.hora = 11.0
			j.mirar(j.rumbo() + PI - 0.5, -0.12)
			j._brazo.spring_length = 3.2
			for i in 90: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.trim_prefix("--salida=") + "/ropa_juego.png")
	print("ROPA: todo bien" if _mal == 0 else "ROPA: %d MAL" % _mal)
	get_tree().quit(1 if _mal else 0)
