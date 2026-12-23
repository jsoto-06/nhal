extends Node
# Comprueba la cápsula en el juego: tiene choque, el cofre sigue en su sitio y los restos se apartan de lo que se construye.
# godot --headless --path . res://pruebas/restos.tscn

const Mundo := preload("res://mundo/mundo.gd")


func _ready() -> void:
	Reloj.activo = false
	var mundo = Mundo.new()
	add_child(mundo)
	mundo.iniciar(12345)
	var inicio: Vector3 = mundo.terreno.punto_inicial()
	var bien := true
	bien = _ver("la cápsula conserva su choque", mundo.get_children().any(func(n): return n is StaticBody3D and n.position.distance_to(Vector3(inicio.x + 5.0, n.position.y, inicio.z - 8.0)) < 0.1)) and bien
	bien = _ver("el cofre sigue junto a ella", mundo.cofre_inicial.position.distance_to(Vector3(inicio.x + 2.0, mundo.cofre_inicial.position.y, inicio.z - 4.0)) < 0.1) and bien
	mundo._despejar_restos(1.0)
	var sueltos := get_tree().get_nodes_in_group("resto_suelto")
	var visible: Node3D = sueltos.filter(func(n): return n.visible).front()
	var centro: Vector3 = visible.global_transform * visible.mesh.get_aabb().get_center()
	var hoguera: Node3D = mundo.colocar("hoguera", centro)
	mundo._despejar_restos(1.0)
	bien = _ver("un resto se aparta de una hoguera puesta encima", hoguera != null and not visible.visible) and bien
	hoguera.free()
	mundo._despejar_restos(1.0)
	bien = _ver("y vuelve al quitarla", visible.visible) and bien
	var otra = preload("res://arte/restos.gd").new()
	add_child(otra)
	var antes := Time.get_ticks_msec()
	otra.crear(mundo.terreno, inicio, preload("res://arte/planta.gdshader"))
	print("  crear la cápsula al entrar en la partida: %d ms" % (Time.get_ticks_msec() - antes))
	bien = _ver("el casco lleva su chapa con texturas", otra.find_children("*", "MeshInstance3D", true, false).any(func(n): return n.material_override is ShaderMaterial and n.material_override.get_shader_parameter("oxido") != null)) and bien
	var tela: AABB = AABB()
	for n in otra.get_children():
		if n is MeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader == preload("res://arte/paracaidas.gdshader"):
			tela = n.mesh.get_aabb()
			bien = _ver("el paracaídas se aparta si se construye encima", n.is_in_group("resto_suelto")) and bien
	bien = _ver("y sigue en su sitio, junto a la cápsula", absf(tela.get_center().x - inicio.x - 12.5) < 1.0 and absf(tela.get_center().z - inicio.z + 11.5) < 1.0) and bien
	var consola := Node3D.new()
	add_child(consola)
	preload("res://arte/ruinas.gd").consola(consola)
	var texto: Label3D = consola.find_children("*", "Label3D", true, false).front()
	bien = _ver("el texto de la consola cabe en su pantalla", texto.position.x > -0.25 and texto.position.x + texto.get_aabb().end.x < 0.25 and texto.get_aabb().size.y < 0.29) and bien
	print("RESTOS: ", "todo bien" if bien else "MAL")
	get_tree().quit(0 if bien else 1)


func _ver(que: String, ok: bool) -> bool:
	print("  %s  %s" % ["bien" if ok else "MAL ", que])
	return ok
