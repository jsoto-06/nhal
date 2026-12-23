extends Control
# La flecha guía de MERA: señala el objetivo de la historia, dice a cuántos metros está y avisa al llegar.
# Usa el mismo destino que el mapa y el texto del objetivo, así que los tres coinciden.
# Rodea agua profunda y laderas (sistemas/rutas.gd); si no encuentra camino, señala en línea recta.

const Rutas := preload("res://sistemas/rutas.gd")
const TURQUESA := Color("4fe3c8")
const CERCA := Color("ffd36a")
const LEJOS_M := 40.0    # desde aquí empieza a parpadear y a cambiar de color
const AVISO_M := 12.0    # aquí suena el pitido
const LLEGADA_M := 4.0
const GUARIDA_M := 18.0  # en la guarida basta con entrar: dentro espera algo grande

var jugador: Node3D
var mundo: Node3D
var angulo := 0.0        # 0: de frente; positivo: a la derecha
var metros := 0.0
var llegado := false
var texto := ""
var rodear := true
var ruta := PackedVector2Array()  # el camino hasta el objetivo (x, z); vacío si no hay o no hace falta
var rutas
var _plazo := 0.0
var _destino_ruta := Vector3.INF
var pitidos := 0         # cuántas veces ha avisado (lo miran las pruebas)
var _cercania := 0.0
var _altura := 0.0
var _avisado := Vector3.INF  # el objetivo por el que ya sonó
var _tiempo := 0.0
var _pitido := AudioStreamPlayer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_top = 175
	offset_bottom = 300
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pitido.stream = _sonido()
	_pitido.volume_db = -14.0
	_pitido.bus = "Interfaz"
	add_child(_pitido)


# Dos notas suaves hechas aquí mismo: no hace falta ningún archivo de sonido.
static func _sonido() -> AudioStreamWAV:
	const HZ := 22050
	var datos := PackedByteArray()
	var n := int(HZ * 0.36)
	datos.resize(n * 2)
	for i in n:
		var t := float(i) / HZ
		var segunda := t > 0.14
		var desde := t - (0.14 if segunda else 0.0)
		var v := sin(TAU * (990.0 if segunda else 740.0) * t) * minf(1.0, desde * 200.0) * exp(-desde * 14.0)
		datos.encode_s16(i * 2, int(v * 16000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = HZ
	s.data = datos
	return s


func conectar(j: Node3D, m: Node3D) -> void:
	jugador = j
	if m != mundo:
		mundo = m
		_soltar_rutas()


func _soltar_rutas() -> void:
	if rutas:
		rutas.esperar()
	rutas = null
	ruta = PackedVector2Array()


func _exit_tree() -> void:
	_soltar_rutas()


# Hacia dónde hay que andar ahora: el objetivo, o el siguiente punto del rodeo.
func _hacia(destino: Vector3) -> Vector2:
	var aqui := Vector2(jugador.global_position.x, jugador.global_position.z)
	var fin := Vector2(destino.x, destino.z)
	if not rodear or mundo.historia.en_corazon(destino):  # el Corazón es una sala abierta: recto
		ruta = PackedVector2Array()
		return fin
	if rutas == null:
		rutas = Rutas.new(mundo.terreno)
		rutas.preparar()
	if not rutas.lista():
		return fin
	if _plazo <= 0.0 or destino != _destino_ruta:
		_plazo = 0.5
		_destino_ruta = destino
		ruta = rutas.camino(aqui, fin)
	return fin if ruta.is_empty() else rutas.siguiente(aqui, ruta)


func _process(delta: float) -> void:
	_tiempo += delta
	_plazo -= delta
	actualizar()
	queue_redraw()


func actualizar() -> void:
	texto = ""
	llegado = false
	visible = Ajustes.guia and is_instance_valid(jugador) and is_instance_valid(mundo) and not jugador.ui_abierta
	if not visible:
		return
	var destino = mundo.historia.destino()
	if destino == null:
		ruta = PackedVector2Array()
		if not mundo.historia.misiones.actual().is_empty():
			texto = tr("guia.sin_sitio") % Ajustes.con_teclas("objetivo." + mundo.historia.misiones.actual()["id"])
		return
	var v: Vector3 = destino - jugador.global_position
	var plano := Vector2(v.x, v.z)
	metros = plano.length()
	_altura = v.y
	_cercania = clampf(1.0 - (metros - LLEGADA_M) / (LEJOS_M - LLEGADA_M), 0.0, 1.0)
	var radio := GUARIDA_M if mundo.historia.misiones.actual().get("lugar", "") == "guarida" else LLEGADA_M
	llegado = metros <= radio and absf(_altura) < 6.0
	var hacia := _hacia(destino) - Vector2(jugador.global_position.x, jugador.global_position.z)
	angulo = Vector2.UP.rotated(-jugador.mirada().x).angle_to(hacia)
	if llegado:
		var accion: String = jugador.objetivo.get("texto", "")
		texto = tr("guia.llegado") if accion == "" else tr("guia.llegado_y") % Ajustes.con_teclas(accion).replace(" · ", ": ")
	else:
		texto = (tr("guia.tus_cosas") if mundo.historia.destino_es_tumba() else "%d m") % roundi(metros)
		if hacia.length() > 1.0 and absf(hacia.angle_to(plano)) > 0.5:
			texto += tr("guia.rodeo")
		if absf(_altura) > 6.0:
			texto += tr("guia.arriba" if _altura > 0.0 else "guia.abajo")
	if metros < maxf(AVISO_M, radio) and _avisado != destino:
		_avisado = destino
		pitidos += 1
		if Ajustes.sonido_guia:
			_pitido.play()
	elif metros > LEJOS_M:
		_avisado = Vector3.INF  # si te vas y vuelves, avisa otra vez


func _draw() -> void:
	if texto == "":
		return
	var centro := Vector2(size.x / 2.0, 42.0)
	# Cuanto más cerca, más fuerte, más amarillo y con un parpadeo un poco más rápido (nunca se apaga del todo).
	var pulso := 0.5 + 0.5 * sin(_tiempo * lerpf(2.0, 7.0, _cercania))
	var color := TURQUESA.lerp(CERCA, _cercania)
	color.a = lerpf(0.75, 1.0, _cercania) - 0.3 * pulso * _cercania
	if llegado:
		draw_circle(centro, 14.0 + 5.0 * pulso, Color(color, 0.35))
		draw_circle(centro, 9.0, color)
		draw_arc(centro, 24.0, 0.0, TAU, 40, color, 3.0, true)
	elif mundo.historia.destino() != null:
		draw_circle(centro, 34.0, Color(0.03, 0.09, 0.08, 0.55))
		draw_arc(centro, 34.0, 0.0, TAU, 48, Color(color, color.a * (0.35 + 0.5 * _cercania * pulso)), 2.0 + 3.0 * _cercania, true)
		var flecha := PackedVector2Array([Vector2(0, -26), Vector2(18, 16), Vector2(0, 7), Vector2(-18, 16)])
		for i in flecha.size():
			flecha[i] = centro + flecha[i].rotated(angulo)
		draw_colored_polygon(flecha, color)
		flecha.append(flecha[0])
		draw_polyline(flecha, Color(0, 0, 0, 0.8), 2.0, true)
	var letra := get_theme_default_font()
	var base := Vector2(0, 100.0)
	draw_string_outline(letra, base, texto, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, 6, Color(0, 0, 0, 0.85))
	draw_string(letra, base, texto, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, color)
