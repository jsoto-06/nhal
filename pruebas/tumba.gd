extends Node
# Al morir, lo que llevas queda en un cofre ("tumba") donde caíste: sale en el mapa, la flecha va a él y se guarda.
# Se ejecuta con:  godot --headless --path . res://pruebas/tumba.tscn -- --foto

const Guardado := preload("res://nucleo/guardado.gd")
var _mal := 0


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	p.interfaz.dialogo.cerrar()
	var j = p.jugador
	var m = p.mundo
	var h = m.historia
	_ver("sin tumba, la flecha va a lo de la misión", not h.destino_es_tumba())

	j.inventario.anadir("madera", 7)
	j.inventario.anadir("hacha_piedra", 1)
	j.equipo.casillas[1] = {"id": "abrigo", "n": 1}
	var lejos: Vector3 = m.terreno.punto_inicial()
	for k in range(10, 120, 5):  # el primer sitio seco a unos metros de la cápsula
		var q: Vector3 = lejos + Vector3(-k, 0, -k)
		if m.terreno.altura(q.x, q.z) > 1.0:
			lejos = q
			break
	lejos.y = m.terreno.altura(lejos.x, lejos.z) + 1.0
	j.global_position = lejos
	var donde: Vector3 = j.global_position
	j.morir()
	for i in 3: await get_tree().process_frame
	var t = m.tumba_mas_cercana()
	_ver("al morir aparece una tumba", t != null)
	if t == null:
		get_tree().quit(1)
		return
	_ver("la mochila queda vacía", j.inventario.contar("madera") == 0 and j.inventario.contar("hacha_piedra") == 0)
	_ver("la tumba guarda las 7 maderas y el hacha", t.inventario.contar("madera") == 7 and t.inventario.contar("hacha_piedra") == 1)
	_ver("y el abrigo que llevabas puesto", t.inventario.contar("abrigo") == 1 and j.puestas().is_empty() and j._modelo._mallas.is_empty())
	print("    cayó en ", donde, " altura del suelo ", m.terreno.altura(donde.x, donde.z), " tumba en ", t.position)
	_ver("está donde caíste", Vector2(t.position.x, t.position.z).distance_to(Vector2(donde.x, donde.z)) < 3.0)
	_ver("no hay objetos sueltos tirados alrededor", get_tree().get_nodes_in_group("tumbas").size() == 1)
	_ver("la flecha apunta a la tumba", h.destino_es_tumba() and (h.destino() as Vector3).distance_to(t.position) < 0.01)
	var en_mapa: bool = p.interfaz.mapa.lugares().any(func(l): return l[0] == "tumba")
	_ver("sale en el mapa", en_mapa)

	# Morir en el agua: la tumba sale a la orilla, no al fondo.
	var mar: Vector3 = m.terreno.punto_inicial() + Vector3(60, 0, 40)
	_ver("(el punto de prueba del mar es agua)", m.terreno.altura(mar.x, mar.z) < 0.0)
	j.inventario.anadir("piedra", 2)
	j.global_position = Vector3(mar.x, -3.0, mar.z)
	j.morir()
	for i in 3: await get_tree().process_frame
	var otra: Node3D = null
	for x in get_tree().get_nodes_in_group("tumbas"):
		if x != t:
			otra = x
	_ver("la del agua sale en tierra", otra != null and m.terreno.altura(otra.position.x, otra.position.z) >= 0.4)
	if otra:
		otra.free()

	var datos = Guardado._recoger(m, j)
	_ver("se guarda como tumba", datos["cosas"].any(func(c): return c.get("que", "") == "cofre" and c.get("tumba", false)))

	# Recoger todo: el panel la abre, se vacía y al cerrar desaparece.
	p.interfaz.panel.abrir(t)
	for n in t.inventario.casillas.size():
		if t.inventario.casillas[n] != null:
			j.inventario.casillas[j.inventario.casillas.find(null)] = t.inventario.sacar_casilla(n)
	p.interfaz.panel.cerrar()
	for i in 3: await get_tree().process_frame
	_ver("vacía, la tumba desaparece", m.tumba_mas_cercana() == null)
	_ver("y la flecha vuelve a la misión", not h.destino_es_tumba())

	print("TUMBA: " + ("todo bien" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(1 if _mal else 0)
