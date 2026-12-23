extends Node
# Opciones del jugador. Se guardan en un archivo del usuario y valen para todas las partidas.

signal cambiado

enum {VENTANA, SIN_BORDES, COMPLETA}
const IDIOMAS := [["es_ES", "Español"], ["en", "English"]]  # cada uno, con su archivo en idiomas/ y en project.godot
const RESOLUCIONES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160)]

# [acción, teclas de fábrica]; su nombre en pantalla es "accion." + acción, en idiomas/. Son teclas físicas: valen con cualquier idioma de teclado.
# Esc, F2, F3 y los botones del ratón no se cambian.
const ACCIONES := [
	["avanzar", [KEY_W, KEY_UP]], ["retroceder", [KEY_S, KEY_DOWN]],
	["izquierda", [KEY_A, KEY_LEFT]], ["derecha", [KEY_D, KEY_RIGHT]],
	["correr", [KEY_SHIFT]], ["saltar", [KEY_SPACE]], ["agacharse", [KEY_C, KEY_CTRL]],
	["interactuar", [KEY_E]], ["inventario", [KEY_TAB, KEY_I]],
	["barra_1", [KEY_1]], ["barra_2", [KEY_2]], ["barra_3", [KEY_3]],
	["barra_4", [KEY_4]], ["barra_5", [KEY_5]], ["barra_6", [KEY_6]],
	["barra_7", [KEY_7]], ["barra_8", [KEY_8]],
	["construir", [KEY_B]], ["piezas", [KEY_V]], ["girar", [KEY_Z]], ["cambiar", [KEY_K]],
	["material", [KEY_N]], ["mejorar", [KEY_U]],
	["reparar", [KEY_R]], ["colocar", [KEY_F]],
	["bloquear", [KEY_Q]], ["tirar", [KEY_Q]], ["esquivar", [KEY_X]],
	["lanzar", [KEY_G]], ["troton", [KEY_T]], ["diario", [KEY_J]],
	["mapa", [KEY_M]],
	["guiar", [KEY_H]],
	["pausa", [KEY_ESCAPE]],
]
const FIJAS: Array[int] = [KEY_ESCAPE, KEY_F2, KEY_F3, KEY_F5, KEY_F6, KEY_F7, KEY_F8]
const JUNTAS := ["bloquear", "tirar"]  # pueden compartir tecla: una es jugando y otra dentro de la mochila
const NOMBRES_TECLA := {KEY_SPACE: "tecla.espacio", KEY_SHIFT: "tecla.mayusculas", KEY_CTRL: "Ctrl", KEY_ALT: "Alt", KEY_ESCAPE: "Esc",
	KEY_TAB: "Tab", KEY_ENTER: "tecla.intro", KEY_UP: "tecla.arriba", KEY_DOWN: "tecla.abajo", KEY_LEFT: "tecla.izquierda",
	KEY_RIGHT: "tecla.derecha", KEY_BACKSPACE: "tecla.retroceso", KEY_CAPSLOCK: "tecla.bloq_mayus"}

# Canales de sonido, por su nombre en Godot; en pantalla, "sonido." + nombre en idiomas/. Todos se mezclan en el general.
const CANALES := [["Master"], ["Música"], ["Ambiente"], ["Efectos"], ["Criaturas"], ["Interfaz"], ["Diálogos"]]

var volumen := {}         # canal -> de 0 a 1
var idioma := ""
var teclas := {}
var mando := preload("res://nucleo/mando.gd").new()
var minimapa := true
var guia := false        # la flecha que lleva al objetivo
var sonido_guia := true
var sensibilidad := 5.0   # de 1 a 10
var calidad := 1          # 0 baja, 1 media, 2 alta
var mostrar_fps := false
var modo_pantalla := VENTANA
var resolucion := Vector2i.ZERO  # cero: no se ha elegido, la ventana se queda como arranca
# Las pruebas (que arrancan con argumentos) usan otro archivo, para no pisar tus preferencias.
var ruta := "user://ajustes.cfg" if OS.get_cmdline_user_args().is_empty() else "user://ajustes_pruebas.cfg"


func _ready() -> void:
	add_child(mando)
	restaurar_teclas()
	for c in CANALES:
		volumen[c[0]] = 1.0
		if AudioServer.get_bus_index(c[0]) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, c[0])
	var args := OS.get_cmdline_user_args()
	poner_idioma(idioma_para(OS.get_locale()) if args.is_empty() else "es_ES")  # las pruebas, siempre en el mismo
	var cfg := ConfigFile.new()
	if cfg.load(ruta) == OK:
		if cfg.has_section_key("juego", "idioma"):
			poner_idioma(str(cfg.get_value("juego", "idioma")))
		sensibilidad = clampf(float(cfg.get_value("juego", "sensibilidad", sensibilidad)), 1.0, 10.0)
		calidad = clampi(int(cfg.get_value("juego", "calidad", calidad)), 0, 2)
		mostrar_fps = bool(cfg.get_value("juego", "mostrar_fps", mostrar_fps))
		modo_pantalla = clampi(int(cfg.get_value("pantalla", "modo", modo_pantalla)), VENTANA, COMPLETA)
		minimapa = bool(cfg.get_value("juego", "minimapa", minimapa))
		guia = bool(cfg.get_value("juego", "guia", guia))
		sonido_guia = bool(cfg.get_value("juego", "sonido_guia", sonido_guia))
		for c in CANALES:
			poner_volumen(c[0], float(cfg.get_value("sonido", c[0], 1.0)))
		var r = cfg.get_value("pantalla", "resolucion", resolucion)
		if r is Vector2i and r in RESOLUCIONES:
			resolucion = r
		for a in ACCIONES:
			var v = cfg.get_value("teclas", a[0]) if cfg.has_section_key("teclas", a[0]) else null
			if v is Array and v.all(func(k): return k is int):
				teclas[a[0]] = v
		# Una acción nueva no le quita la tecla a la que tú ya habías puesto.
		for a in ACCIONES:
			if not cfg.has_section_key("teclas", a[0]) and cfg.has_section("teclas"):
				teclas[a[0]] = teclas[a[0]].filter(func(k): return not ACCIONES.any(func(b): return b[0] != a[0] and cfg.has_section_key("teclas", b[0]) and k in teclas[b[0]]))
	for a in args:
		if a.begins_with("--idioma="):
			poner_idioma(a.substr(9))
	aplicar_pantalla()


# El que mejor le va a quien tiene así su ordenador ("es_MX" es español); si no hay, inglés.
func idioma_para(sistema: String) -> String:
	for i in IDIOMAS:
		if TranslationServer.compare_locales(i[0], sistema) > 0:
			return i[0]
	return "en"


func poner_idioma(cual: String) -> void:
	idioma = cual if IDIOMAS.any(func(i): return i[0] == cual) else "en"
	TranslationServer.set_locale(idioma)


func guardar() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("juego", "idioma", idioma)
	cfg.set_value("juego", "sensibilidad", sensibilidad)
	cfg.set_value("juego", "calidad", calidad)
	cfg.set_value("juego", "mostrar_fps", mostrar_fps)
	cfg.set_value("juego", "minimapa", minimapa)
	cfg.set_value("juego", "guia", guia)
	cfg.set_value("juego", "sonido_guia", sonido_guia)
	for c in CANALES:
		cfg.set_value("sonido", c[0], volumen[c[0]])
	cfg.set_value("pantalla", "modo", modo_pantalla)
	cfg.set_value("pantalla", "resolucion", resolucion)
	for a in ACCIONES:
		cfg.set_value("teclas", a[0], teclas[a[0]])
	cfg.save(ruta)


func poner_volumen(canal: String, v: float) -> void:
	volumen[canal] = clampf(v, 0.0, 1.0)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(canal), volumen[canal])


func restaurar_teclas() -> void:
	for a in ACCIONES:
		teclas[a[0]] = (a[1] as Array).duplicate()


func es(e: InputEventKey, accion: String) -> bool:
	return e.physical_keycode in teclas[accion] or e.physical_keycode == mando.codigo(accion)


func pulsada(accion: String) -> bool:
	return teclas[accion].any(func(k): return Input.is_physical_key_pressed(k)) or Input.is_physical_key_pressed(mando.codigo(accion)) or mando.empuja(accion)


# Hacia dónde se quiere andar: x a la derecha, y hacia atrás.
func direccion() -> Vector2:
	var v := Vector2(float(pulsada("derecha")) - float(pulsada("izquierda")), float(pulsada("retroceder")) - float(pulsada("avanzar")))
	return mando.izquierda() if mando.activo and mando.izquierda() != Vector2.ZERO else v


# Pone "k" como tecla principal. Si la usaba otra acción, se la cambia por la que esta deja libre.
# Devuelve los nombres de las acciones que han cambiado por ello.
func asignar(accion: String, k: int) -> Array[String]:
	var cambiadas: Array[String] = []
	var mias: Array = teclas[accion]
	if k in FIJAS or (not mias.is_empty() and mias[0] == k):
		return cambiadas
	var vieja: int = mias[0] if not mias.is_empty() else KEY_NONE
	mias.erase(k)
	if mias.is_empty():
		mias.append(k)
	else:
		mias[0] = k
	for a in ACCIONES:
		var otra: String = a[0]
		if otra == accion or not k in teclas[otra] or (accion in JUNTAS and otra in JUNTAS):
			continue
		var libre := vieja != KEY_NONE and not ACCIONES.any(func(b): return b[0] != otra and vieja in teclas[b[0]] \
			and not (b[0] in JUNTAS and otra in JUNTAS))
		var i: int = teclas[otra].find(k)
		if libre:
			teclas[otra][i] = vieja
		else:
			teclas[otra].remove_at(i)
		cambiadas.append(tr("accion." + a[0]))
	return cambiadas


func nombre_de(k: int) -> String:
	if NOMBRES_TECLA.has(k):
		return tr(NOMBRES_TECLA[k])
	if DisplayServer.get_name() != "headless":
		k = DisplayServer.keyboard_get_keycode_from_physical(k)
	return OS.get_keycode_string(k)


# Lo que hay que pulsar para una acción o un gesto, para los avisos: del mando, si es lo que estás usando.
func tecla(accion: String) -> String:
	if mando.activo or mando.GESTOS.has(accion):
		return mando.nombre(accion)
	return tr("controles.sin_tecla") if teclas[accion].is_empty() else nombre_de(teclas[accion][0])


# Un texto (o su identificador en idiomas/) con "E · " y los huecos {accion} cambiados por las teclas que tengas puestas.
func con_teclas(texto: String) -> String:
	texto = tr(texto) if texto != "" else ""
	if texto.begins_with("E · "):
		texto = "{interactuar}" + texto.substr(1)
	var i := texto.find("{")
	while i >= 0:  # se mira varias veces por imagen: solo se busca lo que el texto nombra
		var fin := texto.find("}", i)
		if fin < 0:
			break
		var que := texto.substr(i + 1, fin - i - 1)
		if teclas.has(que) or mando.GESTOS.has(que):
			texto = texto.left(i) + tecla(que) + texto.substr(fin + 1)
		else:
			i += 1
		i = texto.find("{", i)
	return texto


# Las que caben en tu monitor.
func resoluciones() -> Array[Vector2i]:
	var monitor := DisplayServer.screen_get_size()
	var caben: Array[Vector2i] = RESOLUCIONES.filter(func(r): return r.x <= monitor.x and r.y <= monitor.y)
	return caben if not caben.is_empty() else RESOLUCIONES.slice(0, 1)


# En ventana, la resolución es el tamaño de la ventana. A pantalla entera el monitor no cambia:
# es el detalle con el que se dibuja el mundo (los menús siguen nítidos).
func aplicar_pantalla() -> void:
	if DisplayServer.get_name() != "headless":
		var modo: int = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN,
			DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][modo_pantalla]
		# Recién arrancado en ventana y sin haber elegido nada, no se toca.
		if modo != DisplayServer.WINDOW_MODE_WINDOWED or DisplayServer.window_get_mode() != modo:
			DisplayServer.window_set_mode(modo)
		if modo_pantalla == VENTANA and resolucion != Vector2i.ZERO:
			var sitio := DisplayServer.screen_get_usable_rect()
			if resolucion.x >= sitio.size.x or resolucion.y >= sitio.size.y:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_size(resolucion)
				DisplayServer.window_set_position(sitio.position + (sitio.size - resolucion) / 2)
	aplicar()


func escala_de_resolucion() -> float:
	var alto := DisplayServer.screen_get_size().y
	if modo_pantalla == VENTANA or resolucion == Vector2i.ZERO or alto <= 0:
		return 1.0
	return minf(1.0, resolucion.y / float(alto))


func aplicar() -> void:
	# En baja el mundo se dibuja más pequeño y se amplía; los menús no cambian.
	get_viewport().scaling_3d_scale = [0.75, 1.0, 1.0][calidad] * escala_de_resolucion()
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][calidad]
	cambiado.emit()


# Radianes de giro de la cámara por cada píxel que se mueve el ratón.
func factor_raton() -> float:
	return sensibilidad * 0.0006


# Cuántos trozos de mundo se ven alrededor del jugador (cada uno mide 64 m).
func radio_trozos() -> int:
	return [3, 4, 5][calidad]
