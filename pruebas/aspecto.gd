extends "res://pruebas/construir.gd"
# Las piezas de madera y de piedra con sus texturas y muebles de Poly Haven (arte/aspecto.gd).
#   godot --headless --path . res://pruebas/aspecto.tscn -- --foto      (con ventana, "--capturas" hace fotos)

const Aspecto := preload("res://arte/aspecto.gd")


func _mallas(n: Node) -> Array:
	return n.find_children("*", "MeshInstance3D", true, false)


func _ready() -> void:
	await _empezar()
	j.cuerpo.dios = true  # para poner de todo sin contar materiales
	j.construir = true
	var b := _sitio()
	for material_de in ["madera", "piedra", "hierro"]:
		await _casa(b, material_de)
	await _complementos(b)
	var cama = load("res://entidades/cama.gd").new()
	add_child(cama)
	var caja := AABB()
	for m in _mallas(cama):
		caja = caja.merge(m.transform * m.get_aabb())
	_ver("la cama lleva texturas y ocupa lo de siempre (1 x 2 m)", _mallas(cama).all(func(m): return m.material_override.albedo_texture != null) and caja.size.x < 1.1 and caja.size.z < 2.1)
	cama.queue_free()
	var hoguera = load("res://entidades/estacion.gd").new()
	hoguera.iniciar("hoguera")
	add_child(hoguera)
	_ver("la hoguera tiene llama, luz y sigue siendo una estación", _mallas(hoguera).any(func(m): return m.material_override is ShaderMaterial) and hoguera._luz != null and hoguera.is_in_group("estaciones"))
	hoguera.queue_free()
	_ver("los demás materiales no cambian", e.acabado("tejedor", "pared").albedo_texture == null)
	print("ASPECTO: " + ("todo bien" if mal == 0 else "FALLAN %d" % mal))
	get_tree().quit(mal)


# Una sala con los complementos: lo que cuelga, contra la pared del fondo.
func _complementos(b: Vector3) -> void:
	j.construir = true
	var pon := func(tipo: String, mat: String, d: Vector3, giro := -1) -> Vector4i:
		j.global_position = b + d + Vector3(0, 1.0, 3.0)
		j.material_actual = mat
		j.elegir_pieza(j.PIEZAS.find(tipo))
		j.giro_pieza = giro
		j.actualizar_fantasma(b + d)
		var k: Vector4i = j.candidato.get("key", Vector4i.MAX)
		_ver("se pone " + tipo, j.construir_colocar())
		return k
	for x in [0, 3]:
		pon.call("cimiento", "madera", Vector3(x, 0, 0))
		pon.call("suelo", "madera", Vector3(x, 0, 3))
		pon.call("pared", "piedra", Vector3(x, 1.3, -1.5))
	var k_porton: Vector4i = pon.call("porton", "piedra", Vector3(-1.5, 1.3, 0))
	pon.call("pared_cristal", "hierro", Vector3(4.5, 1.3, 0))
	pon.call("techo", "madera", Vector3(3, 2.7, 0))
	pon.call("techo", "madera", Vector3(0, 2.7, 0))
	pon.call("reloj", "madera", Vector3(-1, 0, -1), 0)
	pon.call("cuadro", "madera", Vector3(0, 0, -1), 0)
	pon.call("aplique", "hierro", Vector3(1, 0, -1), 0)
	pon.call("espejo", "madera", Vector3(2, 0, -1), 0)
	pon.call("comoda", "madera", Vector3(3, 0, -1), 0)
	pon.call("libreria", "madera", Vector3(4, 0, -1), 0)
	pon.call("lampara_techo", "hierro", Vector3(2, 0, 0), 0)
	pon.call("mesa_redonda", "madera", Vector3(2, 0, 1), 0)
	pon.call("silla", "madera", Vector3(1, 0, 1), 1)
	pon.call("barril", "madera", Vector3(4, 0, 3), 0)
	pon.call("caja", "madera", Vector3(3, 0, 3), 0)
	pon.call("planta", "piedra", Vector3(1, 0, 3), 0)
	pon.call("estatua", "piedra", Vector3(-1, 0, 3), 0)
	var hojas: Array = e.nodos[k_porton].get_children().filter(func(n): return n.has_method("usar"))
	_ver("el portón tiene una sola puerta con dos hojas", hojas.size() == 1 and hojas[0].otra != null and not hojas[0].choque.disabled)
	j.construir = false
	e.ocultar_fantasma()
	e.quitar_avisos()
	await _foto("sala_porton", b + Vector3(-6.0, 1.9, 2.0), b + Vector3(-1.5, 1.2, 0))
	hojas[0].usar()
	_ver("al abrirlo se puede pasar por las dos", hojas[0].choque.disabled and hojas[0].choque_otra.disabled)
	await get_tree().create_timer(0.6).timeout
	_ver("y giran al revés", absf(hojas[0].rotation.y + hojas[0].otra.rotation.y) < 0.01 and absf(hojas[0].rotation.y) > 1.5)
	await _foto("sala_abierto", b + Vector3(-6.0, 1.9, 2.0), b + Vector3(-1.5, 1.2, 0))
	await _foto("sala", b + Vector3(1.5, 1.9, 6.5), b + Vector3(1.5, 1.2, 0))
	await _foto("sala_dentro", b + Vector3(1.2, 1.7, 2.6), b + Vector3(1.6, 1.3, -1))
	for k in e.logica.piezas.keys():
		e.quitar(k)


func _casa(b: Vector3, material_de: String) -> void:
	j.construir = true
	j.material_actual = material_de
	var pon := func(tipo: String, d: Vector3, giro := -1) -> Vector4i:
		j.global_position = b + d + Vector3(0, 1.0, 3.0)
		j.elegir_pieza(j.PIEZAS.find(tipo))
		j.giro_pieza = giro
		j.actualizar_fantasma(b + d)
		var k: Vector4i = j.candidato.get("key", Vector4i.MAX)
		_ver("se pone " + tipo + " de " + material_de, j.construir_colocar())
		return k
	# Una casa de dos por uno, con de todo
	var k_cimiento: Vector4i = pon.call("cimiento", Vector3.ZERO)
	pon.call("cimiento", Vector3(3, 0, 0))
	pon.call("suelo", Vector3(-3, 0, 0))
	pon.call("suelo", Vector3(0, 0, 3))
	pon.call("pared", Vector3(0, 1.3, -1.5))
	pon.call("pared_ventana", Vector3(3, 1.3, -1.5))
	pon.call("pared_puerta", Vector3(4.5, 1.3, 0))
	pon.call("pared_baja", Vector3(-1.5, 0.7, 0))
	pon.call("columna", Vector3(-1.5, 1.3, 1.5))
	pon.call("columna", Vector3(4.5, 1.3, 1.5))
	pon.call("techo", Vector3(3, 2.7, 0))
	pon.call("escalera", Vector3(-3, 1.0, 0), 3)
	pon.call("valla", Vector3(-3, 0.5, 4.5))
	pon.call("valla_puerta", Vector3(-6, 0.5, 4.5))
	var k_banco: Vector4i = pon.call("banco", Vector3(1, 0, 3), 0)
	pon.call("mesa_comer", Vector3(0, 0, 0), 0)
	pon.call("estanteria", Vector3(1, 0, -1), 0)
	pon.call("maceta", Vector3(-1, 0, 4), 0)
	pon.call("hastial", Vector3(1.5, 4.0, 0))
	pon.call("tejado", Vector3(0, 2.7, 0), 0)
	if material_de != "piedra":
		pon.call("farol", Vector3(-1, 0, 2), 0)
		pon.call("viga", Vector3(-1.5, 2.6, 3.0))
	if material_de == "hierro":
		pon.call("pared_cristal", Vector3(3, 1.3, 1.5))
	if material_de == "madera":
		pon.call("cofre", Vector3(5.5, 0, 4.5), 0)
		pon.call("mesa_trabajo", Vector3(3, 0, 4.5), 0)
	j.actualizar_fantasma(b + Vector3(0, 0, 0))

	var mat: StandardMaterial3D = _mallas(e.nodos[k_cimiento])[0].material_override
	_ver("el cimiento lleva su textura", Aspecto.TEXTURAS[material_de]["cimiento"][0] in mat.albedo_texture.resource_path and mat.uv1_triplanar)
	var sin_textura := []
	for k in e.nodos:
		var tipo: String = e.logica.piezas[k]["tipo"]
		if Aspecto.tiene_textura(tipo, material_de):
			if not _mallas(e.nodos[k]).any(func(m): return m.material_override != null and m.material_override.albedo_texture == load("res://arte/texturas/%s/color.jpg" % Aspecto.TEXTURAS[material_de][tipo][0])):
				sin_textura.append(tipo)
	_ver("todas las piezas llevan la suya %s" % [sin_textura], sin_textura.is_empty())
	_ver("los muebles son los modelos", e.nodos.keys().all(func(k): return not Aspecto.tiene_modelo(e.logica.piezas[k]["tipo"], material_de) or e.nodos[k].find_children("*", "MeshInstance3D", true, false).any(func(m): return m.mesh is ArrayMesh)))
	if Aspecto.tiene_modelo("banco", material_de):
		var vida_banco: float = e.logica.piezas[k_banco]["hp"]
		e.logica.piezas[k_banco]["hp"] = 10.0
		e._pintar(k_banco)
		_ver("un modelo estropeado se oscurece", e.nodos[k_banco].find_children("*", "MeshInstance3D", true, false).all(func(m): return m.get_surface_override_material(0).albedo_color.v < 0.75))
		e.logica.piezas[k_banco]["hp"] = vida_banco
		e._pintar(k_banco)
	# Los iguales comparten forma y material (se dibujan juntos), y estropear uno no oscurece a los demás.
	var gemelas: Array = e.nodos.keys().filter(func(k): return e.logica.piezas[k]["tipo"] == "cimiento" and k != k_cimiento)
	_ver("las piezas iguales comparten material", gemelas.size() > 0 and gemelas.all(func(k): return _mallas(e.nodos[k])[0].material_override == mat))
	_ver("lo macizo tapa lo de detrás", e.nodos[k_cimiento].find_children("*", "OccluderInstance3D", true, false).size() == 1)
	_ver("los muebles chocan", e.nodos[k_banco].find_children("*", "CollisionShape3D", true, false).size() > 0)
	var vida: float = e.logica.piezas[k_cimiento]["hp"]
	e.logica.piezas[k_cimiento]["hp"] = 10.0
	e._pintar(k_cimiento)
	_ver("al estropearse se oscurece", _mallas(e.nodos[k_cimiento])[0].material_override.albedo_color.v < 0.75 and mat.albedo_color.v > 0.95)
	e.logica.piezas[k_cimiento]["hp"] = vida
	e._pintar(k_cimiento)
	_ver("la caja de la nave sigue siendo la militar", _mallas(p.mundo.cofre_inicial).any(func(m): return "military" in m.name))
	j.construir = false
	e.ocultar_fantasma()
	e.quitar_avisos()
	await _foto(material_de, b + Vector3(-3.5, 4.0, 10.5), b + Vector3(0.5, 0.8, 0))
	await _foto(material_de + "_dentro", b + Vector3(0.5, 2.3, 6.0), b + Vector3(0.3, 0.7, 0))
	await _foto(material_de + "_puerta", b + Vector3(8.5, 1.9, 2.0), b + Vector3(4.5, 1.2, 0))
	await _foto(material_de + "_cerca", b + Vector3(4.2, 1.8, 7.5), b + Vector3(4.2, 0.4, 3.5))
	await _foto(material_de + "_lado", b + Vector3(-7.5, 2.6, 7.5), b + Vector3(-3, 0.7, 1.5))
	for k in e.logica.piezas.keys():
		e.quitar(k)
	e.derrumbe.get_children().all(func(n): n.queue_free(); return true)
	await get_tree().process_frame
