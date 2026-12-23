extends Node
# Picar el terreno para aplanarlo, y volar en modo dios.
# Se ejecuta con:  godot --headless --path . res://pruebas/terreno.tscn -- --capturas  (con ventana, además hace fotos)

const Guardado := preload("res://nucleo/guardado.gd")
const Picar := preload("res://sistemas/picar.gd")
const Trozo := preload("res://mundo/trozo.gd")

var _mal := 0
var p
var m
var j


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


func _pasos(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _foto(nombre: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://arte/capturas/terreno_%s.png" % nombre)


func _empezar(d := {}) -> void:
	if p:
		p.queue_free()
		await get_tree().process_frame
	p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345, d)
	p.interfaz.dialogo.cerrar()
	m = p.mundo
	j = p.jugador
	Reloj.escala = 0.0
	Reloj.hora = 11.0
	m.fauna.automatica = false
	j.usar_entrada_forzada = true


# Una cuesta de tierra adentro, despejada y lejos de todo.
func _cuesta() -> Vector3:
	var a: Vector3 = m.terreno.punto_inicial()
	for r in range(40, 260, 6):
		for g in 24:
			var q := a + Vector3(r, 0, 0).rotated(Vector3.UP, g * TAU / 24.0)
			var h: float = m.terreno.altura(q.x, q.z)
			var sube: float = m.terreno.altura(q.x, q.z - 6.0) - h
			if h < 3.0 or h > 18.0 or sube < 1.5 or sube > 3.0:
				continue
			m.generar_sincrono(q, 1)
			if Picar._estorbos(m, q + Vector3(0, 0, -3), 8.0).is_empty():
				q.y = h
				return q
	return Vector3.ZERO


func _desnivel(q: Vector3, r: int) -> float:
	var hs := []
	for z in range(-r, r + 1):
		for x in range(-r, r + 1):
			hs.append(m.terreno.altura(q.x + x * 0.7, q.z + z * 0.7))
	return hs.max() - hs.min()


# El choque de verdad: un rayo hacia abajo.
func _suelo_real(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 100, z), Vector3(x, -20, z), 1)
	q.exclude = [j.get_rid()]
	return m.get_world_3d().direct_space_state.intersect_ray(q).get("position", Vector3(0, -99, 0)).y


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Guardado.ruta = "user://pruebas.sav"
	await _empezar()
	var sin_tocar := Trozo.generar(m.terreno, 7, 8)
	_ver("sin picar, el suelo es el de siempre", m.terreno.altura(500.3, 520.7) == m.terreno.natural(500.3, 520.7))
	var q := _cuesta()
	_ver("hay una cuesta despejada", q != Vector3.ZERO)
	var frente := q + Vector3(0, 0, -2)
	j.global_position = q + Vector3.UP * 0.3
	j.mirar(0.0, -0.35)
	await _pasos(30)
	await _foto("1_antes")
	var antes := _desnivel(frente, 1)

	# Con las manos vacías no se pica; con el pico, sí
	j.atacar(false)
	_ver("sin pico no cambia nada", m.terreno.cambios.is_empty())
	j.inventario.casillas[0] = {"id": "pico_piedra", "n": 1, "d": 40}
	j.seleccion = 0
	var nivel: float = m.terreno.altura(j.global_position.x, j.global_position.z)
	var golpes := 0
	while _desnivel(frente, 1) > 0.12 and golpes < 12:
		j._espera_ataque = 0.0
		j.aguante = 100.0
		j.atacar(false)
		golpes += 1
		await _pasos(4)
	_ver("%d golpes dejan llano lo de delante (de %.2f a %.2f m)" % [golpes, antes, _desnivel(frente, 1)], _desnivel(frente, 1) <= 0.12)
	_ver("a la altura que pisabas", absf(m.terreno.altura(frente.x, frente.z) - nivel) < 0.1)
	_ver("el choque es el del suelo nuevo", absf(_suelo_real(frente.x, frente.z) - m.terreno.altura(frente.x, frente.z)) < 0.06)
	j.entrada_forzada = Vector2(0, -1)
	await _pasos(30)
	j.entrada_forzada = Vector2.ZERO
	await _pasos(10)
	_ver("se anda por encima sin hundirse", absf(j.global_position.y - m.terreno.altura(j.global_position.x, j.global_position.z)) < 0.25)

	# Avanzando, todo sigue al mismo nivel
	for i in 30:
		j._espera_ataque = 0.0
		j.aguante = 100.0
		j._golpear(false)
		if i % 5 == 4:
			j.global_position += Vector3(0, 0, -0.8)
			await _pasos(5)
	_ver("al avanzar cuesta arriba se mantiene el nivel", absf(m.terreno.altura(j.global_position.x, j.global_position.z - 1.0) - nivel) < 0.15)
	_ver("el pico se gasta, pero poco (%d de 40)" % j.inventario.casillas[0]["d"], j.inventario.casillas[0]["d"] < 40 and j.inventario.casillas[0]["d"] > 15)
	await _foto("2_con_pico")

	# Lo que no se toca
	var cambios: int = m.terreno.cambios.size()
	var nave: Vector3 = m.cofre_inicial.position
	_ver("la nave no se socava", Picar.golpear(m, nave, 9.0, true) != "" and m.terreno.cambios.size() == cambios)
	_ver("ni los lugares de la historia", Picar.golpear(m, m.historia.lugares["consola"], 9.0, false) != "")
	var arbol := Vector3.ZERO
	for t in m.trozos.values():
		for k in t.recolectables.size() / Trozo.PASO:
			if int(t.recolectables[k * Trozo.PASO]) == Trozo.T_ARBOL and t.recolectables[k * Trozo.PASO + 2] > 3.0:
				arbol = Vector3(t.recolectables[k * Trozo.PASO + 1], t.recolectables[k * Trozo.PASO + 2], t.recolectables[k * Trozo.PASO + 3])
	Picar.golpear(m, arbol, arbol.y + 3.0, true)
	_ver("al pie de un árbol tampoco", absf(m.terreno.altura(arbol.x, arbol.z) - m.terreno.natural(arbol.x, arbol.z)) < 0.01)

	# Modo dios: de golpe y más grande; una cosa puesta en el suelo baja con él
	j.cuerpo.dios = true
	var cofre = m.colocar("cofre", frente + Vector3(0, 0, -9))
	var t0 := Time.get_ticks_usec()
	Picar.golpear(m, cofre.position, nivel, true)
	var tardo := (Time.get_ticks_usec() - t0) / 1000.0
	_ver("en modo dios, un golpe basta (%.1f ms)" % tardo, _desnivel(cofre.position, 3) < 0.15 and absf(cofre.position.y - nivel) < 0.1)
	for dx in range(-9, 10, 4):
		for dz in range(-14, 2, 4):
			Picar.golpear(m, q + Vector3(dx, 0, dz), nivel, true)
	j.global_position = q + Vector3(0, 0.3, 3)
	await _pasos(20)
	await _foto("3_dios")

	# La numeración de lo recogible no se mueve, y todo se guarda
	var otra := Trozo.generar(m.terreno, 7, 8)
	_ver("árboles y rocas siguen con su número", otra["rec"] == sin_tocar["rec"] and otra["alturas"] == sin_tocar["alturas"])
	var guardado: Dictionary = m.terreno.cambios.duplicate()
	_ver("se guarda", Guardado.guardar(m, j))
	var d := Guardado.leer()
	await _empezar(d)
	_ver("y al cargar sigue igual (%d puntos)" % guardado.size(), m.terreno.cambios == guardado)
	m.generar_sincrono(q, 1)
	await _pasos(3)
	_ver("también al pisarlo", absf(_suelo_real(frente.x, frente.z) - nivel) < 0.12)
	d.erase("terreno")
	await _empezar(d)
	_ver("una partida de antes se carga sin nada picado", m.terreno.cambios.is_empty())

	await _marca()
	await _volar()
	Guardado.borrar()
	print("TERRENO: " + ("todo bien" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(1 if _mal else 0)


# La marca del aterrizaje y el paracaídas van pegados al suelo, también después de picarlo y de cargar.
func _marca() -> void:
	var nave: Vector3 = m.terreno.punto_inicial() + preload("res://arte/restos.gd").SITIO
	var sitios := [nave + Vector3(-0.42, 0, -0.91) * 13.0, nave + Vector3(8.5, 0, -3.5)]
	var antes := []
	for d in m._restos._pegados:
		antes.append(d[1][Mesh.ARRAY_VERTEX].duplicate())
	_ver("sin picar, la marca está en su sitio", _despegue() < 0.05)
	j.cuerpo.dios = true
	for s in sitios:
		var y: float = m.terreno.altura(s.x, s.z)
		var t := Time.get_ticks_usec()
		var dicho := Picar.golpear(m, s, y + 1.5, true)
		_ver("junto a la nave se puede picar (%.0f ms) %s" % [(Time.get_ticks_usec() - t) / 1000.0, dicho], dicho == "")
		Picar.golpear(m, s + Vector3(0, 0, -1), maxf(0.4, y - 1.2), true)
	_ver("la marca, el paracaídas y las cuerdas siguen al suelo (%.2f m)" % _despegue(), _despegue() < 0.05)
	_ver("se guarda", Guardado.guardar(m, j))
	var d := Guardado.leer()
	await _empezar(d)
	_ver("y al cargar también", not m.terreno.cambios.is_empty() and _despegue() < 0.05)
	d.erase("terreno")
	await _empezar(d)
	var igual := true
	for i in antes.size():
		igual = igual and antes[i] == m._restos._pegados[i][0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_ver("sin nada picado, quedan como siempre", igual)


# Cuánto se separa como mucho una pieza pegada de donde debería estar, medido contra los triángulos del suelo que se ve.
func _despegue() -> float:
	var peor := 0.0
	for d in m._restos._pegados:
		var base: PackedVector3Array = d[1][Mesh.ARRAY_VERTEX]
		var ahora: PackedVector3Array = d[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if ahora.size() != base.size():
			return INF
		for i in range(0, ahora.size(), 5):
			var v := ahora[i]
			var sube := _dibujado(v.x, v.z, m.terreno.altura) - _dibujado(v.x, v.z, m.terreno.natural)
			peor = maxf(peor, absf(v.y - base[i].y - sube))
	return peor


func _dibujado(x: float, z: float, alto: Callable) -> float:
	var ix := Trozo.indices()
	var o := Vector2(floorf(x), floorf(z))
	for t in 2:  # los dos triángulos de ese metro cuadrado, sacados de la malla de verdad
		var p3 := []
		for k in 3:
			var q := o + Vector2(ix[t * 3 + k] % Trozo.V, ix[t * 3 + k] / Trozo.V)
			p3.append(Vector3(q.x, alto.call(q.x, q.y), q.y))
		var pesos := Geometry3D.get_triangle_barycentric_coords(Vector3(x, 0, z), p3[0] * Vector3(1, 0, 1), p3[1] * Vector3(1, 0, 1), p3[2] * Vector3(1, 0, 1))
		if minf(pesos.x, minf(pesos.y, pesos.z)) >= -0.001:
			return pesos.x * p3[0].y + pesos.y * p3[1].y + pesos.z * p3[2].y
	return INF


func _volar() -> void:
	j.global_position = m.terreno.punto_inicial() + Vector3.UP * 0.5
	await _pasos(30)
	j._pulsar_salto()
	j._pulsar_salto()
	_ver("sin modo dios no se vuela", not j.volando)
	j.cuerpo.dios = true
	j._toque_salto = -1.0
	j._pulsar_salto()
	_ver("un solo toque es un salto normal", not j.volando)
	j._pulsar_salto()
	_ver("dos toques a Saltar: vuela", j.volando)
	var y: float = j.global_position.y
	j.subir_forzado = 1.0
	await _pasos(120)
	_ver("sube (%.0f m)" % (j.global_position.y - y), j.global_position.y > y + 15.0)
	j.subir_forzado = 0.0
	await _pasos(60)
	y = j.global_position.y
	await _pasos(60)
	_ver("y se queda en el aire", absf(j.global_position.y - y) < 0.2)
	var a: Vector3 = j.global_position
	j.entrada_forzada = Vector2(0, -1)
	j.mirar(0.0, -0.4)
	await _pasos(60)
	await _foto("4_volando")
	j.correr_forzado = true
	await _pasos(180)
	_ver("avanza deprisa (%.0f m en 4 s)" % a.distance_to(j.global_position), a.distance_to(j.global_position) > 80.0)
	j.correr_forzado = false
	j.entrada_forzada = Vector2.ZERO
	j.subir_forzado = -1.0
	await _pasos(200)
	_ver("al bajar se posa en el suelo o en el agua", j.global_position.y - maxf(m.terreno.altura(j.global_position.x, j.global_position.z), 0.0) < 0.5)
	j.subir_forzado = 1.0
	await _pasos(1100)
	_ver("no llega a la cueva del final (%.0f m)" % j.global_position.y, j.global_position.y <= j.TECHO and not m.historia.en_corazon(j.global_position))
	j.subir_forzado = 0.0
	j._pulsar_salto()
	j._pulsar_salto()
	_ver("dos toques más: deja de volar", not j.volando)
	j.global_position.y = m.terreno.altura(j.global_position.x, j.global_position.z) + 12.0
	await _pasos(150)
	_ver("y cae sin hacerse daño", j.cuerpo.salud == 100.0 and j.cuerpo.males.is_empty())
	j.volando = true
	j.cuerpo.dios = false
	await _pasos(2)
	_ver("al quitar el modo dios se acaba el vuelo", not j.volando)
