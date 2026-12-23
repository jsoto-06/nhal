extends Node
# Truco para probar el juego: escribir "superdios" junto a la nave activa el modo dios
# (nada te hace daño, tienes de todo sin gastarlo y llevas martillo, pico y hacha en llamas), y escribirlo otra vez lo quita.
# Con él se vuela (dos saltos seguidos) y F8 trae de vuelta a los guardianes vencidos.
# No sale en ningún menú y no se guarda: al volver a cargar la partida está apagado.

const PALABRA := "superdios"
const DE_DIOS := {KEY_F5: "martillo", KEY_F6: "pico", KEY_F7: "hacha"}
const ALCANCE := 9.0  # metros alrededor de la cápsula estrellada

var mundo: Node3D
var nave: Vector3
var _letras := 0
var _cartel: Label


func _ready() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	_cartel = Label.new()
	_cartel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cartel.add_theme_color_override("font_color", Color("ffd34a"))
	_cartel.add_theme_color_override("font_outline_color", Color.BLACK)
	_cartel.add_theme_constant_override("outline_size", 6)
	_cartel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 8)
	_cartel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cartel.visible = false
	capa.add_child(_cartel)


func _process(_delta: float) -> void:
	var j = mundo.jugador
	_cartel.visible = j != null and j.cuerpo.dios
	if _cartel.visible:
		_cartel.text = Ajustes.con_teclas("dios.cartel")
		j.aguante = j.cuerpo.aguante_max()


func _input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	var j = mundo.jugador
	if tecla == null or not tecla.pressed or tecla.echo:
		return
	if DE_DIOS.has(tecla.physical_keycode) and j != null and j.cuerpo.dios and not j.invitado and not j.ui_abierta and not get_tree().paused:
		j.sacar_de_dios(DE_DIOS[tecla.physical_keycode])
		return
	if tecla.physical_keycode == KEY_F8 and j != null and j.cuerpo.dios and not j.invitado and not get_tree().paused:
		j.mensaje.emit(mundo.fauna.despertar_jefes())
		return
	# Solo quien abrió la partida, sin menús delante y junto a la nave.
	if j == null or j.invitado or j.ui_abierta or get_tree().paused \
			or Vector2(j.global_position.x - nave.x, j.global_position.z - nave.z).length() > ALCANCE:
		_letras = 0
		return
	var letra := OS.get_keycode_string(tecla.keycode).to_lower()
	if letra == PALABRA[_letras]:
		_letras += 1
	else:
		_letras = 1 if letra == PALABRA[0] else 0
	if _letras >= 3:  # a partir de "sup" es el truco: que la E no abra el cofre ni la I la mochila
		j._recarga = maxf(j._recarga, 1.0)
		get_viewport().set_input_as_handled()
	if _letras == PALABRA.length():
		_letras = 0
		j.cuerpo.dios = not j.cuerpo.dios
		j.inventario.infinito = j.cuerpo.dios
		j.arma_dios = ""
		if j.cuerpo.dios:
			j.cuerpo.avanzar(0.0, {})
		if j.construir != j.cuerpo.dios:
			j.alternar_construir()  # saca el martillo en llamas, o lo guarda
		j.inventario.cambiado.emit()
		j.mensaje.emit(tr("dios.activado" if j.cuerpo.dios else "dios.desactivado"))
