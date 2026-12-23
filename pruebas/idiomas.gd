extends Node
# Los idiomas: que no falte ni sobre ningún texto, que se cambien al momento, que se recuerden y que quepan.
#   godot --headless --path . res://pruebas/idiomas.tscn -- --foto      (con ventana y "--salida=<carpeta>" hace fotos)

const Guardado := preload("res://nucleo/guardado.gd")
# Pantallas ya traducidas enteras. Cada etapa añade las suyas.
const LISTAS := ["menu", "creditos", "unirse", "cargando", "pausa", "opciones", "sonido", "confirmar", "controles"]
# Archivos que ya no llevan ningún texto escrito dentro. Cada etapa añade los suyos.
const TRADUCIDOS := ["interfaz/interfaz.gd", "interfaz/panel_inventario.gd", "interfaz/vestidor.gd", "interfaz/menu_piezas.gd", "interfaz/mapa.gd", "interfaz/guia.gd",
	"nucleo/ajustes.gd", "nucleo/mando.gd", "nucleo/texto.gd", "mundo/mundo.gd", "sistemas/objetos.gd", "sistemas/recetas.gd", "sistemas/construccion.gd", "sistemas/necesidades.gd",
	"sistemas/picar.gd", "sistemas/casa_moderna.gd", "sistemas/truco_dios.gd", "entidades/puerta.gd", "entidades/cama.gd", "entidades/cofre.gd", "entidades/objeto_suelto.gd",
	"entidades/criatura.gd", "entidades/guardian.gd", "entidades/ahogado.gd", "entidades/gorm.gd", "entidades/espejismo.gd", "entidades/hiemal.gd", "entidades/coro.gd",
	"mundo/fauna.gd", "interfaz/tutorial.gd", "interfaz/guia_supervivencia.gd",
	"mundo/historia.gd", "sistemas/misiones.gd", "entidades/punto_historia.gd", "interfaz/dialogo.gd", "arte/ruinas.gd",
	"nucleo/red.gd", "principal.gd", "entidades/avatar.gd", "interfaz/creditos.gd"]
const Texto := preload("res://nucleo/texto.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Recetas := preload("res://sistemas/recetas.gd")
const Construccion := preload("res://sistemas/construccion.gd")
const Jugador := preload("res://entidades/jugador.gd")
const Mapa := preload("res://interfaz/mapa.gd")
const Tutorial := preload("res://interfaz/tutorial.gd")
const Misiones := preload("res://sistemas/misiones.gd")
const Guia := preload("res://interfaz/guia_supervivencia.gd")
var _mal := 0
var _textos := {}   # idioma -> {id: [formas]}
var _de_otros := {}
var _ui


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


func _foto(nombre: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.substr(9) + "/idioma_%s.png" % nombre)


# Lee el archivo tal cual: id -> sus formas (una, o singular y plural).
func _leer(idioma: String) -> Dictionary:
	var salida := {}
	var id := ""
	for l in FileAccess.get_file_as_string("res://idiomas/%s.po" % idioma).split("\n"):
		if l.begins_with("msgid \""):
			id = l.substr(7, l.length() - 8)
			_ver("%s: «%s» no está repetido" % [idioma, id], false) if salida.has(id) else null
			salida[id] = []
		elif l.begins_with("msgstr"):
			salida[id].append(l.substr(l.find("\"") + 1).trim_suffix("\"").c_unescape())
	salida.erase("")
	return salida


# Lo que se rellena después (%s, %d, {tecla}), ordenado: tiene que ser lo mismo en todos los idiomas.
func _huecos(t: String) -> Array:
	var r := RegEx.create_from_string("%[-+0-9.]*[sdf]|\\{[a-z_0-9]+\\}")
	var h := r.search_all(t).map(func(m): return m.get_string())
	h.sort()
	return h


func _archivos(carpeta: String) -> Array:
	var salida := []
	for f in DirAccess.get_files_at(carpeta):
		if f.ends_with(".gd"):
			salida.append(carpeta.path_join(f))
	for d in DirAccess.get_directories_at(carpeta):
		if not d in ["pruebas", "addons", "demo", "capturas"] and not d.begins_with("."):
			salida += _archivos(carpeta.path_join(d))
	return salida


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().unfocusable = true
	for i in Ajustes.IDIOMAS:
		_textos[i[0]] = _leer(i[0])
	_los_textos()
	_los_nombres()
	_el_sistema()
	var p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	_ui = p.interfaz
	await _el_selector()
	await _las_pantallas()
	await _la_partida(p)
	Ajustes.poner_idioma("es_ES")
	Ajustes.guardar()
	print("IDIOMAS: %s" % ("todo bien" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit()


func _los_textos() -> void:
	var es: Dictionary = _textos["es_ES"]
	_ver("hay textos (%d)" % es.size(), es.size() > 40)
	for idioma in _textos:
		var t: Dictionary = _textos[idioma]
		var faltan := es.keys().filter(func(id): return not t.has(id)) + t.keys().filter(func(id): return not es.has(id))
		_ver("%s tiene los mismos textos %s" % [idioma, faltan], faltan.is_empty())
		for id in t:
			if t[id].any(func(f): return f.strip_edges() == "") or t[id].size() != es.get(id, []).size():
				_ver("%s: «%s» está entero" % [idioma, id], false)
			elif t[id].any(func(f): return _huecos(f) != _huecos(es[id][0])):
				_ver("%s: «%s» rellena lo mismo %s" % [idioma, id, t[id]], false)
		var letra := ThemeDB.fallback_font
		var raras := {}
		for id in t:
			for f in t[id]:
				for i in f.length():  # las flechas las pone la letra de Windows, como siempre
					if f.unicode_at(i) > 32 and not f[i] in "←→" and not letra.has_char(f.unicode_at(i)):
						raras[f[i]] = true
		_ver("%s: la letra tiene todos sus signos %s" % [idioma, raras.keys()], raras.is_empty())
	# Cada identificador que nombra el juego existe
	var grupos := {}
	for id in es:
		grupos[id.get_slice(".", 0)] = true
	var r := RegEx.create_from_string("\"(%s)\\.([\\wáéíóúñ]+)\"" % "|".join(PackedStringArray(grupos.keys())))
	var nombrados := 0
	for archivo in _archivos("res://"):
		for m in r.search_all(FileAccess.get_file_as_string(archivo)):
			nombrados += 1
			var id := m.get_string(1) + "." + m.get_string(2)
			if id.ends_with("_"):  # la segunda mitad la pone el juego: lo mira _los_nombres
				continue
			if not es.has(id) and not id.get_extension() in ["gd", "json", "tscn", "po"]:
				_ver("%s: existe «%s»" % [archivo, id], false)
	_ver("los que nombra el juego existen (%d)" % nombrados, nombrados > 40)


func _el_sistema() -> void:
	for caso in [["es", "es_ES"], ["es_ES", "es_ES"], ["es_MX", "es_ES"], ["en_US", "en"], ["fr_FR", "en"], ["ja", "en"], ["", "en"]]:
		_ver("con el ordenador en «%s» empieza en %s" % caso, Ajustes.idioma_para(caso[0]) == caso[1])
	var solo := Translation.new()
	solo.locale = "en"
	solo.add_message("prueba.solo_en", "Only here")
	TranslationServer.add_translation(solo)
	Ajustes.poner_idioma("es_ES")
	_ver("si a uno le falta un texto, sale en inglés", tr("prueba.solo_en") == "Only here")
	TranslationServer.remove_translation(solo)
	Ajustes.poner_idioma("klingon")
	Ajustes.poner_idioma("es_ES")
	var l := Label.new()
	add_child(l)
	l.text = "menu.salir"
	var ancho := l.get_minimum_size().x
	var visto: Array = Texto.en("en", func(): return [Texto.de("menu.salir"), tr("menu.salir"), Texto.en("", func(): return tr("menu.salir"))])
	_ver("se contesta en otro idioma sin cambiar el tuyo %s" % [visto], visto == ["Quit", "Quit", "Salir"] and tr("menu.salir") == "Salir" and l.get_minimum_size().x == ancho)
	l.queue_free()
	Ajustes.poner_idioma("klingon")
	_ver("un idioma que no existe pone el inglés", Ajustes.idioma == "en")
	Ajustes.poner_idioma("es_ES")


func _el_selector() -> void:
	_ui._abrir_opciones("menu")
	await get_tree().process_frame
	_ver("el selector enseña cada idioma con su nombre", range(_ui._idioma.item_count).map(func(i): return _ui._idioma.get_item_text(i)) == ["Español", "English"] and _ui._idioma.selected == 0)
	_ui._idioma.select(1)
	_ui._idioma.item_selected.emit(1)
	await get_tree().process_frame
	_ver("al elegir inglés cambia al momento", TranslationServer.get_locale() == "en" and tr("menu.salir") == "Quit" and _ui._chk_mini.text.begins_with("Minimap:"))
	var otra = load("res://nucleo/ajustes.gd").new()
	add_child(otra)
	_ver("y se recuerda al volver a abrir el juego", otra.idioma == "en")
	otra.queue_free()
	_ui._idioma.item_selected.emit(0)
	_ver("y se puede volver", tr("menu.salir") == "Salir" and _ui._chk_mini.text.begins_with("Minimapa:"))
	_ver("los números concuerdan", (tr_n("opciones.cuenta", "opciones.cuenta", 1) % 1).ends_with("1 segundo.") and (tr_n("opciones.cuenta", "opciones.cuenta", 4) % 4).ends_with("4 segundos."))


# Lo que se lee de verdad en un botón, un letrero o un desplegable.
func _leido(c: Control) -> String:
	return tr(c.get("text")) if c.get("text") is String else ""


# Lo que solo se dice en los otros idiomas, entero y a trozos (lo que rodea a los huecos): si sale con este puesto,
# es que algo no se ha traducido.
func _ajenos(idioma: String) -> Dictionary:
	if not _de_otros.has(idioma):
		var mios := ""
		for t in _textos[idioma]:
			mios += "\n" + "\n".join(PackedStringArray(_textos[idioma][t]))
		var otros := {}
		for otro in _textos:
			if otro != idioma:
				for t in _textos[otro]:
					for f in _textos[otro][t]:
						if t == "opciones.idioma":
							continue
						for trozo in [f] + Array(RegEx.create_from_string("%[-+0-9.]*[sdf]|\\{[a-z_0-9]+\\}").sub(f, "\n", true).split("\n")):
							if (trozo == f or trozo.length() > 5) and trozo != "" and not trozo in mios:
								otros[trozo] = t
		_de_otros[idioma] = otros
	return _de_otros[idioma]


# Repasa todo lo que se lee dentro de "raiz": [cuántos textos, lo que está mal].
func _repasar(raiz: Control, otros: Dictionary) -> Array:
	var id := RegEx.create_from_string("^[a-z_]+\\.[\\wáéíóúñ]+$")
	var ventana := get_viewport().get_visible_rect()
	var fallos := []
	var vistos := 0
	for c in raiz.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is RichTextLabel) or _leido(c) == "":
			continue
		vistos += 1
		var t := _leido(c)
		if id.search(t) or otros.has(t):
			fallos.append("sin traducir: " + t)
		for f in otros:
			if f.length() > 5 and f in t and t != f:
				fallos.append("con un trozo sin traducir: " + t)
		var hueco: Node = c.get_parent()
		while hueco is Control and not hueco is ScrollContainer:
			hueco = hueco.get_parent()
		if not ventana.grow(1.0).encloses(c.get_global_rect()) and not hueco is ScrollContainer:
			fallos.append("se sale: %s %s" % [t, c.get_global_rect()])
		if hueco is ScrollContainer and c.get_global_rect().end.x > hueco.get_global_rect().end.x + 1.0:
			fallos.append("se sale de la lista: " + t)
		if c is Label and (c.get_line_count() > c.get_visible_line_count() or (c.autowrap_mode == TextServer.AUTOWRAP_OFF and c.get_minimum_size().x > c.size.x + 1.0)):
			fallos.append("cortado: " + t)
		if c is Button and c.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING and c.get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x + 18.0 > c.size.x:
			fallos.append("recortado: " + t)
		if c is OptionButton and c.get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x + 50.0 > c.size.x:
			fallos.append("no cabe: " + t)
	return [vistos, fallos]


func _mirar(nombre: String, idioma: String, raiz: Control) -> void:
	for i in 6:
		await get_tree().process_frame
	var r := _repasar(raiz, _ajenos(idioma))
	_ver("%s, «%s»: %d textos traducidos y enteros %s" % [idioma, nombre, r[0], r[1]], r[1].is_empty() and r[0] > 0)
	await _foto("%s_%s" % [nombre, idioma])


func _las_pantallas() -> void:
	_ui._red_info = ["pausa.red_abierta", ["192.168.1.20", "10.0.0.5"]]
	_ui._info_red.visible = true
	_ui._cuenta = 9.0
	_ui._pantalla_antes = [Ajustes.modo_pantalla, Ajustes.resolucion]
	for idioma in _textos:
		Ajustes.poner_idioma(idioma)
		_ui._texto_red()
		_ui._pintar_teclas()
		for nombre in LISTAS:
			if _ui._pantallas.has(nombre):
				if nombre == "creditos":
					_ui._abrir_creditos()
				else:
					_ui._mostrar(nombre)
				_ui._btn_cargar.visible = true  # con partida guardada el menú tiene un botón más
				await _mirar(nombre, idioma, _ui._pantallas[nombre])
		for motivo in ["sin_conexion", "cerrada", "no_admite", "nadie", "direccion_mal"]:
			_ui.mostrar_unirse("red." + motivo)
			await _mirar("unirse", idioma, _ui._pantallas["unirse"])
		_los_creditos(idioma)
	_ui.mostrar_menu()
	_ui._cuenta = 0.0


# Está todo el mundo: cada recurso y cada autoría de CREDITOS.md sale en la pantalla, y las licencias que lo piden.
func _los_creditos(idioma: String) -> void:
	_ui._creditos.escribir(false)
	var t: String = _ui._creditos.get_parsed_text()
	var faltan := []
	for m in RegEx.create_from_string("(?m)^\\| \\[(.+?)\\]\\(.*\\| ([^|]+) \\| `|^- (?:.+ \\()?\"(.+?)\", de").search_all(FileAccess.get_file_as_string("res://CREDITOS.md")):
		for cual in [m.get_string(1), m.get_string(3)] + Array(m.get_string(2).replace(" y ", ", ").split(", ")):
			if cual != "" and not cual in t:
				faltan.append(cual)
	_ver("%s: los créditos nombran a todos %s" % [idioma, faltan], faltan.is_empty() and "creativecommons.org/licenses/by/4.0" in t and Engine.get_license_text() in t and t.count("\n") > 200)
	_ver("%s: y están traducidos, sin la música provisional" % idioma, not "Suno" in t and tr("creditos_info.sonidos") in t and not "creditos." in t and not "creditos_info." in t)
	_ui._creditos.escribir(true)
	_ver("%s: con ella, si está" % idioma, "Suno" in _ui._creditos.get_parsed_text())


# Cada objeto, pieza, acción... tiene su nombre, y los archivos ya traducidos no llevan frases dentro.
func _los_nombres() -> void:
	var faltan := []
	var es: Dictionary = _textos["es_ES"]
	var tipos: Array = Construccion.datos()["piezas"].keys()
	var bichos: Array = JSON.parse_string(FileAccess.get_file_as_string("res://datos/criaturas.json")).keys()
	var guias := Tutorial.datos()
	var misiones: Array = (Misiones.datos()["principales"] + Misiones.datos()["secundarias"]).map(func(m): return m["id"])
	var teclas := []
	for id in guias:
		teclas += guias[id].get("teclas", []).map(func(t): return t[1])
	for par in [["objeto", Objetos.ids()], ["pieza", tipos], ["pieza_info", tipos], ["grupo", tipos.map(func(t): return Construccion.datos()["piezas"][t]["grupo"])],
			["material", Construccion.datos()["materiales"].keys()], ["material_menu", Construccion.datos()["materiales"].keys()], ["efecto", Objetos.EFECTOS.keys()],
			["hueco", Jugador.HUECOS], ["tinte", Objetos.TINTES.slice(1).map(func(t): return t[0])], ["accion", Ajustes.ACCIONES.map(func(a): return a[0])],
			["estacion", Recetas.ESTACIONES], ["mapa", Mapa.TIPOS.keys()], ["mapa", Mapa.MIAS.keys().map(func(m): return "mia_" + m)],
			["barra", ["salud", "hambre", "sed", "calor", "sueno", "aguante"]], ["rumbo", ["este", "sureste", "sur", "suroeste", "oeste", "noroeste", "norte", "noreste"]],
			["mal", ["corte", "fractura", "quemadura", "infeccion", "parasitos", "intoxicacion", "fiebre_pantano"]],
			["causa", ["hambre", "sed", "frio", "arena", "herida", "quemaduras", "caida", "derrumbe"] + bichos], ["animal", bichos],
			["confianza", ["salvaje", "desconfiado", "confiado", "domesticado"]], ["tutorial", guias.keys()], ["tutorial_texto", guias.keys()], ["para", teclas],
			["tutorial_visita", guias.keys().filter(func(t): return guias[t].has("visita"))], ["categoria", Guia.CATEGORIAS], ["barra_info", Guia.BARRAS.keys()], ["mision", misiones], ["objetivo", misiones], ["altar", Misiones.datos()["finales"].keys()]]:
		for cual in par[1]:
			if not es.has("%s.%s" % [par[0], cual]):
				faltan.append("%s.%s" % [par[0], cual])
	_ver("todo lo del juego tiene su nombre %s" % [faltan], faltan.is_empty())
	var frase := RegEx.create_from_string("[áéíóúñ¡¿]|[A-Z][a-z]+,? [a-z]+")
	var cadena := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var sueltas := []
	for archivo in TRADUCIDOS:
		for l in FileAccess.get_file_as_string("res://" + archivo).split("\n"):
			for m in cadena.search_all(RegEx.create_from_string("(^|\\s)#.*$").sub(l, "")):
				if frase.search(m.get_string(1)) and not m.get_string(1) in ["Música", "Diálogos", "Español", "Palatino Linotype", "Book Antiqua", "Raíz", "tocar.inscripción"] and not m.get_string(1).begins_with("1234"):
					sueltas.append("%s: %s" % [archivo, m.get_string(1)])
	_ver("no hay frases escritas dentro del código %s" % [sueltas], sueltas.is_empty())


# Con una partida en marcha: lo que se lee mientras juegas.
func _la_partida(p: Node) -> void:
	await p.empezar_partida(12345)
	_ui.dialogo.cerrar()
	Reloj.escala = 0.0
	Reloj.hora = 11.0
	var j = p.jugador
	var m = p.mundo
	var panel = _ui.panel
	m.fauna.automatica = false
	j.set_physics_process(false)
	j.set_process(false)
	j.inventario.peso_max = 9999.0
	for par in [["martillo_tejedor", 1], ["madera", 60], ["piedra", 40], ["cuero_curtido", 20], ["vidrio", 12], ["concha_guardian", 2], ["cantimplora_hervida", 1], ["seta_roja", 9]]:
		j.inventario.anadir(par[0], par[1])
	for id in Recetas.todas():
		j.conocidas[id] = true
	for t in j.PIEZAS:
		j.conocidas["pieza:" + t] = true
	for n in 7:
		j.equipo.casillas[n] = {"id": ["sombrero_velo", "tunica_desierto", "pantalon_cumbres", "botas_tejedoras", "guantes_curtidos", "capa_pieles", "cinturon_bolsas"][n], "n": 1}
	j.equipo.cambiado.emit()
	Ajustes.minimapa = true
	for idioma in _textos:
		Ajustes.poner_idioma(idioma)
		panel.abrir()
		panel._ver_personaje(false)
		await _mirar("mochila", idioma, panel._pantalla)
		var cortados := []
		var c = panel._casillas_ui[0]
		var antes = j.inventario.casillas[0]
		for id in Objetos.ids():
			j.inventario.casillas[0] = {"id": id, "n": 1}
			c.actualizar()
			await get_tree().process_frame
			if c._nombre.get_line_count() > 2:
				cortados.append(c._nombre.text)
		j.inventario.casillas[0] = antes
		_ver("%s: los nombres caben en su casilla %s" % [idioma, cortados], cortados.is_empty())
		panel._ver_personaje(true)
		panel.pasar_raton(panel._casillas_ui[33])
		await _mirar("personaje", idioma, panel._pantalla)
		panel.pasar_raton(null)
		panel.abrir(m.cofre_inicial)
		await _mirar("cofre", idioma, panel._pantalla)
		panel.cerrar()
		j.cuerpo.dios = idioma == "en"
		panel.abrir_piezas()
		await _mirar("piezas", idioma, panel.piezas)
		var mal := []
		for tipo in panel.piezas.botones:
			var b: Button = panel.piezas.botones[tipo]
			var letra := b.get_theme_font("font")
			for l in b.text.split("\n"):
				if letra.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > b.size.x - 10.0:
					mal.append(l)
		_ver("%s: las piezas caben en su botón %s" % [idioma, mal], mal.is_empty())
		panel.cerrar()
		j.cuerpo.dios = false
		_ui.mapa.alternar()
		await _mirar("mapa", idioma, _ui.mapa.grande)
		var marco: Rect2 = _ui.mapa._marco()
		var anchos: Array = Mapa.TIPOS.keys().filter(func(t): return ThemeDB.fallback_font.get_string_size(tr("mapa." + t), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > 172.0)
		_ver("%s: la leyenda del mapa no pisa el mapa %s" % [idioma, anchos], anchos.is_empty() and marco.position.x > 190.0)
		var paso: int = m.historia.misiones.paso
		var pisan := []
		for i in Misiones.datos()["principales"].size():
			m.historia.misiones.paso = i
			for n in 3:
				await get_tree().process_frame
			var r: Rect2 = _ui._objetivo.get_global_rect()
			if r.end.x > marco.position.x or r.end.y > marco.position.y + 62.0 or r.position.y < 0.0:
				pisan.append([_ui._objetivo.text, r])
		m.historia.misiones.paso = paso
		_ver("%s: el objetivo no pisa el mapa ni su leyenda %s" % [idioma, pisan], pisan.is_empty())
		_ui.mapa.cerrar()
		j.cuerpo.hambre = 5.0
		j.cuerpo.sed = 0.0
		for mal_de in ["corte", "fractura", "fiebre_pantano"]:
			j.cuerpo.males[mal_de] = 1.0
		j.construir = true
		j.elegir_pieza(j.PIEZAS.find("pared_puerta"))
		j.actualizar_fantasma(j.global_position + Vector3(0, 0, -3))
		j.mensaje.emit(Texto.varios("aviso.recetas_nuevas", 3))
		await _mirar("jugar", idioma, _ui._hud)
		j.alternar_construir()
		j.cuerpo.causa = "arena"
		_ver("%s: dice de qué has muerto: %s" % [idioma, j.cuerpo.texto_causa()], j.cuerpo.texto_causa() == _textos[idioma]["causa.arena"][0])
		for mando in [false, true]:
			Ajustes.mando.activo = mando
			var avisos: Array = _textos[idioma].keys().filter(func(t): return RegEx.create_from_string("\\{(%s)\\}" % "|".join(PackedStringArray(Ajustes.teclas.keys() + Ajustes.mando.GESTOS.keys()))).search(_textos[idioma][t][0]) != null)
			var raros: Array = avisos.map(func(t): return Ajustes.con_teclas(t)).filter(func(t): return RegEx.create_from_string("(gesto|tecla|mando|accion)\\.[a-z]").search(t) != null)
			_ver("%s: los avisos dicen las teclas%s %s" % [idioma, " del mando" if mando else "", raros], raros.is_empty() and not avisos.is_empty())
		Ajustes.mando.activo = false
		await _la_historia(idioma, p)
		await _las_criaturas(idioma, p)
		await _las_guias(idioma)


# Todas las frases de la historia, una a una, en su caja; lo que pone delante de cada sitio, y el diario entero.
func _la_historia(idioma: String, p: Node) -> void:
	var h = p.mundo.historia
	var ajenos := _ajenos(idioma)
	var datos := Misiones.datos()
	var frases: Array = datos["intro"].duplicate()
	for m in datos["principales"] + datos["secundarias"]:
		frases += m["al_cumplir"]
	for g in ["diarios", "estelas", "piezas", "voces"]:
		frases += datos[g].values()
	for f in datos["finales"]:
		frases += datos["finales"][f]
	frases.append(datos["inscripcion"])
	# Lo que se contesta según por dónde vayas: se habla con todos en cada misión, sin que avance nada.
	var antes := [h.misiones.hechos.duplicate(), h.misiones.paso, h.misiones.cumplidas.duplicate()]
	var respuestas := []
	var oir := func(l): frases.append_array(l)
	h.dialogo.disconnect(_ui._hablar)
	h.dialogo.connect(oir)
	var visita := {"quien": 2, "inventario": p.jugador.inventario, "cuerpo": {"calor": 1.0, "sed": 1.0, "males": {}}, "global_position": Vector3.ZERO, "velocity": Vector3.ZERO}
	for paso in datos["principales"].size() + 1:
		for hecho in [false, true]:
			for quien in [h._hablar, h._hablar_imani, h._hablar_sable, h._hablar_teo, h._reunirse, h._tocar_nodo, h._tocar_nodo2, h._tocar_nodo3, h._elegir.bind("sanar"), h._elegir.bind("secreto"), h._tocar.bind("Sol"), h._tocar.bind("Ola"), h._escuchar.bind("voz_1")]:
				h.misiones.hechos = {"pacto": true, "registro": true, "remedio": true, "sanar": true, "sanar2": true, "sanar3": true, "ruina": true} if hecho else {}
				h.misiones.paso = paso
				h.pulsadas.clear()
				respuestas.append(quien.call(p.jugador if quien.get_method() != "_hablar_imani" else visita))
	h.misiones.hechos = {}
	h.misiones.paso = datos["principales"].size() - 1
	h._por_confirmar = ""
	respuestas += [h._elegir(p.jugador, "volver"), h._elegir(p.jugador, "volver")]
	h._por_confirmar = ""
	h.eleccion = ""
	h.dialogo.disconnect(oir)
	h.dialogo.connect(_ui._hablar)
	var raro := RegEx.create_from_string("(^|[ :])[a-z]+\\.[a-zA-Z_]+|[{}%]")
	for n in h.get_children():
		if n.is_in_group("interactuables"):
			respuestas.append(n.texto)
	for i in datos["principales"].size():
		h.misiones.paso = i
		respuestas.append(h.texto_objetivo())
	var mal := {}
	for t in respuestas:
		t = Ajustes.con_teclas(t)
		if raro.search(t) or ajenos.keys().any(func(f): return f.length() > 5 and f in t):
			mal[t] = true
	_ver("%s: los sitios, los objetivos y las respuestas (%d) %s" % [idioma, respuestas.size(), mal.keys()], mal.is_empty() and respuestas.size() > 100)
	# El diario con todo descubierto
	for g in ["diarios", "estelas", "piezas", "voces"]:
		for k in datos[g]:
			h.misiones.hechos[k] = true
	for f in datos["finales"]:
		h.misiones.hechos["fin_" + f] = true
	h.misiones.hechos["inscripcion"] = true
	frases += h.misiones.paginas()
	h.misiones.paso = datos["principales"].size()
	frases += h.misiones.paginas()
	h.misiones.hechos = antes[0]
	h.misiones.paso = antes[1]
	h.misiones.cumplidas = antes[2]
	h.restaurar_piedras([])
	var fallos := {}
	var vistas := {}
	for l in frases:
		if vistas.has(l):
			continue
		vistas[l] = true
		_ui.dialogo.cerrar()
		_ui.dialogo.mostrar([l])
		await get_tree().process_frame
		await get_tree().process_frame
		for f in _repasar(_ui.dialogo, ajenos)[1]:
			fallos["%s: %s" % [l[1], f]] = true
		if raro.search(_ui.dialogo._que.text) or raro.search(tr(_ui.dialogo._quien.text)):
			fallos["sin traducir: %s" % [l]] = true
		if l[1] in ["historia.sable_1", "final.secreto_3", "historia.baliza_2"]:
			await _foto("%s_%s" % [l[1].replace(".", "_"), idioma])
	_ui.dialogo.cerrar()
	_ver("%s: las %d frases de la historia, traducidas y enteras %s" % [idioma, vistas.size(), fallos.keys()], fallos.is_empty() and vistas.size() > 150)


# Lo que dicen los animales y los jefes, con el jugador delante.
func _las_criaturas(idioma: String, p: Node) -> void:
	var j = p.jugador
	var t: Dictionary = _textos[idioma]
	var a = p.mundo.fauna.crear("troton", j.global_position + Vector3(2, 0, 0), false)
	await get_tree().process_frame
	a.set_physics_process(false)
	j.inventario.casillas[0] = {"id": "baya", "n": 9}
	j.seleccion = 0
	a.estado = "pastar"
	a._actualizar_texto(j)
	var dicho := [Ajustes.con_teclas(a.texto)]
	j.agachado = false
	dicho.append(Ajustes.con_teclas(a.tratar(j)))
	j.agachado = true
	for i in 3:
		a._espera_comida = 0.0
		dicho.append(Ajustes.con_teclas(a.tratar(j)))
	a._actualizar_texto(j)
	dicho.append(Ajustes.con_teclas(a.texto))
	j.agachado = false
	p.mundo.fauna.retirar(a)
	_ui.dialogo.cerrar()  # MERA comenta el primer amigo, y eso para el juego
	for e in ["guardian", "ahogado", "gorm", "espejismo", "hiemal", "coro"]:
		var jefe = load("res://entidades/%s.gd" % e).new()
		jefe.especie = e
		jefe.info = JSON.parse_string(FileAccess.get_file_as_string("res://datos/criaturas.json"))[e]
		jefe.vida = 7.0
		jefe.estado = "pelear"
		dicho += [jefe.texto_barra(), jefe.texto_protegido()]
		jefe.free()
	var ajenos := _ajenos(idioma)
	var raros := dicho.filter(func(d): return d == "" or RegEx.create_from_string("[a-z_]+\\.[a-z_]+|[{}%]").search(d) != null or ajenos.keys().any(func(f): return f.length() > 5 and f in d))
	_ver("%s: animales y jefes hablan tu idioma %s" % [idioma, raros if not raros.is_empty() else dicho.slice(0, 7)], raros.is_empty())
	_ver("%s: y dicen quién te ha matado" % idioma, t["causa.lobo"][0] in Texto.de("muerte.de_que", Texto.de("causa.lobo")))


# Todas las fichas de los tutoriales, en pantalla y en la guía, con teclado y con mando.
func _las_guias(idioma: String) -> void:
	var t = _ui.tutorial
	var ajenos := _ajenos(idioma)
	var fallos := []
	Tutorial.activos = true
	for mando in [false, true]:
		Ajustes.mando.activo = mando
		for id in Tutorial.datos():
			t._mostrar(id)
			t.set_process(false)
			t.modulate.a = 1.0
			t.offset_right = -24.0
			t.offset_left = -24.0 - t.custom_minimum_size.x
			for i in 2:
				t.reset_size()
				await get_tree().process_frame
			fallos += _repasar(t, ajenos)[1].map(func(f): return id + ": " + f)
			if t.size.x > 352.0 or t.size.y > 480.0:
				fallos.append("%s no cabe: %s" % [id, t.size])
			if id == "hacha" and not mando:
				await _foto("ficha_%s" % idioma)
	Ajustes.mando.activo = false
	t._quitar()
	t.set_process(true)
	Tutorial.activos = false
	_ver("%s: las %d fichas, traducidas y enteras %s" % [idioma, Tutorial.datos().size(), fallos], fallos.is_empty())
	var con_letras := ["fabricar", "talar", "vestir", "domar", "cocinar"].filter(func(v): return ResourceLoader.exists("res://arte/videos/%s/%s.ogv" % [idioma.left(2), v]) == (idioma != "es_ES"))
	_ver("%s: los vídeos con texto están en tu idioma" % idioma, con_letras.size() == 5)
	fallos = []
	t.vistos.clear()
	var g = _ui.guia_menu
	g.abrir()
	_ui._mostrar("guia")
	await _mirar("guia_vacia", idioma, _ui._pantallas["guia"])
	for id in Tutorial.datos():
		t.vistos[id] = "visto"
	g.abrir()
	for c in Guia.CATEGORIAS:
		g.elegir(c)
		for id in g._fichas.keys():
			g.leer(id)
			for i in 2:
				await get_tree().process_frame
			fallos += _repasar(_ui._pantallas["guia"], ajenos)[1].map(func(f): return id + ": " + f)
			if id in ["cuerpo", "lobo", "fabricar"]:
				await _foto("guia_%s_%s" % [id, idioma])
	_ver("%s: la guía de supervivencia, página a página %s" % [idioma, fallos], fallos.is_empty())
	t.vistos.clear()
	_ui._mostrar("")
