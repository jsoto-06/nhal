extends RichTextLabel
# Los créditos: lo de datos/creditos.json, con su licencia, y al final los textos legales de Godot (en inglés, como los publican).

const TITULO := Color("e8b35a")
const TEXTO := Color("e6e2d3")
const TENUE := Color("8fa39b")

var letra: Font


func _init(serif: Font) -> void:
	letra = serif
	custom_minimum_size = Vector2(860, 430)
	focus_mode = Control.FOCUS_ALL  # con las flechas o la cruceta se sube y se baja
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


# Godot solo lo mueve con el teclado: así vale también el mando. Al llegar al final, abajo pasa al botón de volver.
func _process(delta: float) -> void:
	if has_focus():
		get_v_scroll_bar().value += Input.get_axis("ui_up", "ui_down") * 700.0 * delta


func _gui_input(e: InputEvent) -> void:
	var barra := get_v_scroll_bar()
	if e.is_action("ui_up") or (e.is_action("ui_down") and barra.value < barra.max_value - barra.page - 1.0):
		accept_event()


func escribir(con_musica: bool) -> void:
	clear()
	for s in JSON.parse_string(FileAccess.get_file_as_string("res://datos/creditos.json")):
		if s["id"] == "musica" and not con_musica:  # las canciones provisionales no van en el juego que se reparte
			continue
		_parrafo(tr("creditos." + s["id"]), TITULO, 26, letra)
		_parrafo(tr("creditos_info." + s["id"]), TENUE, 16)
		for l in s["lineas"]:
			_parrafo("%s: %s" % [l[0], l[1]], TEXTO, 17)
		_parrafo("", TEXTO, 14)
	_parrafo(tr("creditos.legal"), TITULO, 26, letra)
	_parrafo(tr("creditos_info.legal"), TENUE, 16)
	_parrafo(Engine.get_license_text(), TENUE, 13)
	for c in Engine.get_copyright_info():
		for p in c["parts"]:
			_parrafo("%s: © %s (%s)" % [c["name"], ", ".join(PackedStringArray(p["copyright"])), p["license"]], TENUE, 13)
	var licencias := Engine.get_license_info()
	for l in licencias:
		_parrafo("\n%s\n%s" % [l, licencias[l]], TENUE, 13)
	scroll_to_line(0)


func _parrafo(t: String, color: Color, tam: int, fuente: Font = null) -> void:
	if fuente:
		push_font(fuente)
	push_font_size(tam)
	push_color(color)
	add_text(t + "\n")
	pop()
	pop()
	if fuente:
		pop()
