extends "res://pruebas/construir.gd"
# El botón "Casa moderna entera" del menú de construir: solo con Superdios, y levanta la casa cerca.
#   godot --headless --path . res://pruebas/casa_boton.tscn -- --foto

const Casa := preload("res://sistemas/casa_moderna.gd")


func _boton() -> Button:
	for b in p.interfaz.panel.piezas._materiales.get_children():
		if not b.is_queued_for_deletion() and "Casa moderna" in tr(b.text):
			return b
	return null


func _ready() -> void:
	await _empezar()
	j.inventario.casillas[0] = {"id": "martillo", "n": 1}
	j.seleccion = 0
	await _tecla(KEY_B)
	_ver("sin Superdios no sale el botón", p.interfaz.panel.piezas.visible and _boton() == null)
	await _tecla(KEY_B)
	j.cuerpo.dios = true
	await _tecla(KEY_B)
	_ver("con Superdios sale", _boton() != null)
	await _foto("casa_boton")
	var avisos := []
	j.mensaje.connect(func(m): avisos.append(m))
	_boton().pressed.emit()
	_ver("al pulsarlo se cierra el menú y dice dónde está", not p.interfaz.panel.piezas.visible and avisos.size() == 1 and "metros hacia el" in avisos[0])
	print("CASA aviso: ", avisos)
	for i in 400:
		if avisos.size() > 1:
			break
		await get_tree().process_frame
	_ver("y se levanta entera", avisos.size() == 2 and avisos[1] == "La casa está terminada" and e.logica.piezas.size() == Casa.plano().size())
	print("CASA_BOTON: " + ("todo bien" if mal == 0 else "FALLAN %d" % mal))
	get_tree().quit(mal)
