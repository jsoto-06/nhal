extends "res://pruebas/construir.gd"
# La casa moderna: se levanta entera con las reglas del juego, se recorre andando, se abren las puertas y se guarda.
#   godot --headless --path . res://pruebas/casa.tscn -- --foto
# Con "-- --foto --capturas" (y ventana) hace fotos; con "--partida=RUTA" usa una copia de esa partida.

const Casa := preload("res://sistemas/casa_moderna.gd")
const PASO := 0.25

var o: Vector3  # la esquina noroeste, a la altura del suelo de abajo
var espacio: PhysicsDirectSpaceState3D
var forma := CapsuleShape3D.new()


func _ready() -> void:
	forma.radius = 0.36
	forma.height = 1.75
	await _empezar()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--partida="):
			await _cargar(a.trim_prefix("--partida="))
	var t := Time.get_ticks_msec()
	var s: Vector2i = Casa.buscar_sitio(p.mundo, j.global_position)
	_ver("hay sitio (%d ms), a %.0f m" % [Time.get_ticks_msec() - t, Vector2(s * 3).distance_to(Vector2(j.global_position.x, j.global_position.z)) if s != Vector2i.MAX else -1.0], s != Vector2i.MAX)
	if s == Vector2i.MAX:
		get_tree().quit(1)
		return
	var antes: int = e.logica.piezas.size()
	var aqui := Vector3(s.x * 3 + 9, p.mundo.terreno.altura(s.x * 3 + 9, s.y * 3 + 28) + 2.0, s.y * 3 + 28)
	var sin: float = await _ritmo(aqui, aqui + Vector3(0, 0, -20))
	t = Time.get_ticks_msec()
	var faltan: Array = await Casa.levantar(p.mundo, s, 0)
	for f in faltan:
		print("CASA falta ", f[0], " ", f[2] - Vector4i(s.x, 0, s.y, 0))
	_ver("se ponen las %d piezas (%d ms)" % [Casa.plano().size(), Time.get_ticks_msec() - t], faltan.is_empty() and e.logica.piezas.size() == antes + Casa.plano().size())
	var peor := 1.0
	for k in e.logica.piezas:
		peor = minf(peor, e.logica.piezas[k]["est"])
	_ver("la pieza menos firme tiene %.2f (se cae por debajo de 0.30)" % peor, peor >= 0.7)
	var mojadas := Casa.plano().filter(func(f): return f[1] == "madera" and f[0] != "cimiento" and not e.logica.esta_cubierta(f[2] + Vector4i(s.x, 0, s.y, 0)))
	_ver("la lluvia no estropea nada", mojadas.is_empty())
	for f in mojadas:
		print("CASA se moja ", f)
	_ver("nada se cae", e.logica.colapsar().is_empty())
	o = Vector3(s.x * 3, e.logica.piezas[Vector4i(s.x, 0, s.y, 0)]["y"], s.y * 3)
	for i in 5:
		await get_tree().physics_frame
	espacio = e.get_world_3d().direct_space_state
	_choques(s)
	await get_tree().create_timer(0.7).timeout
	var asoman := 0
	for trozo in p.mundo.trozos.values():
		for n in trozo.get_children():
			if n.get_meta("clase", "") in ["hierba", "juncos", "planta"]:
				for i in n.multimesh.instance_count:
					var mata: Transform3D = n.multimesh.get_instance_transform(i)
					var v: Vector3 = (trozo.position + n.position + mata.origin) / 3.0
					if mata.basis.x != Vector3.ZERO and e.logica.piezas.has(Vector4i(floori(v.x), 0, floori(v.z), 0)):
						asoman += 1
	_ver("no asoma hierba por el suelo (%d)" % asoman, asoman == 0)
	if fotos:
		print("CASA imagen: %.2f ms sin la casa, %.2f con ella delante, %.2f dentro del salón" % [sin, await _ritmo(aqui, aqui + Vector3(0, 0, -20)), await _ritmo(o + Vector3(10.2, 1.9, 11.3), o + Vector3(16.5, 1, 7))])
	await _fotos()
	await _recorrer()
	await _guardado(s)
	print("CASA: " + ("todo bien" if mal == 0 else "FALLAN %d" % mal))
	get_tree().quit(mal)


# Una copia de una partida de verdad: se lee y no se escribe.
func _cargar(ruta: String) -> void:
	Guardado.ruta = ruta
	var d := Guardado.leer()
	Guardado.ruta = "user://pruebas.sav"
	_ver("se lee la partida", not d.is_empty())
	p.queue_free()
	await get_tree().process_frame
	p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(d["semilla"], d)
	Reloj.escala = 0.0
	Reloj.hora = 11.0
	j = p.jugador
	e = p.mundo.edificio
	p.mundo.fauna.automatica = false
	j.set_physics_process(false)
	j.set_process(false)


# Lo que tarda cada imagen, de media, mirando desde ahí.
func _ritmo(desde: Vector3, hacia: Vector3) -> float:
	if not fotos:
		return 0.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(desde, hacia)
	cam.make_current()
	for i in 60:
		await get_tree().process_frame
	var t := Time.get_ticks_usec()
	for i in 200:
		await get_tree().process_frame
	var ms := (Time.get_ticks_usec() - t) / 200000.0
	cam.queue_free()
	j.camara.make_current()
	return ms


func _cajas(nodo: Node) -> Array:
	var l := []
	for c in nodo.find_children("*", "CollisionShape3D", true, false):
		if c.shape is BoxShape3D:
			l.append((c.global_transform * AABB(-c.shape.size / 2.0, c.shape.size)).grow(-0.02))
	return l


# Ningún mueble atraviesa nada. Las encimeras y poco más van empotradas: entran hasta media pared, nunca la cruzan.
func _choques(s: Vector2i) -> void:
	var l := []
	for k in e.nodos:
		if k.w != 0:
			for caja in _cajas(e.nodos[k]):
				l.append([k, caja])
	var malos := 0
	for a in l.size():
		if l[a][0].w < 10:
			continue
		for b in l.size():
			if l[a][0] != l[b][0] and (l[b][0].w < 10 or b > a) and l[a][1].intersects(l[b][1]):
				var i: AABB = l[a][1].intersection(l[b][1])
				if i.size[i.size.min_axis_index()] < 0.07:
					continue
				malos += 1
				var k1: Vector4i = l[a][0] - Vector4i(s.x, 0, s.y, 0)
				var k2: Vector4i = l[b][0] - Vector4i(s.x, 0, s.y, 0)
				print("CASA choca %s %s con %s %s: %s" % [e.logica.piezas[l[a][0]]["tipo"], k1, e.logica.piezas[l[b][0]]["tipo"], k2, i.size])
	_ver("ningún mueble atraviesa nada", malos == 0)


func _libre(v: Vector2, y: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forma
	q.exclude = [j.get_rid()]
	q.transform.origin = Vector3(v.x, y + 0.95, v.y)
	if not espacio.intersect_shape(q, 1).is_empty():
		return false
	return not espacio.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(v.x, y + 0.5, v.y), Vector3(v.x, y - 0.12, v.y), 0xffffffff, [j.get_rid()])).is_empty()


# El camino a pie entre dos puntos de la misma planta, en metros desde la esquina; vacío si no se llega.
func _camino(de: Vector2, a: Vector2, y: float) -> Array:
	var ini := Vector2i((de / PASO).round())
	var fin := Vector2i((a / PASO).round())
	var viene := {ini: ini}
	var cola := [ini]
	var i := 0
	while i < cola.size() and not viene.has(fin):
		var c: Vector2i = cola[i]
		i += 1
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if viene.has(n) or n.x < 0 or n.x > 72 or n.y < -11 or n.y > 71 or not _libre(Vector2(n) * PASO + Vector2(o.x, o.z), y):
				continue
			viene[n] = c
			cola.append(n)
	if not viene.has(fin):
		return []
	var l := [fin]
	while l[0] != ini:
		l.push_front(viene[l[0]])
	return l.map(func(c): return Vector2(c) * PASO)


# Anda de verdad, con la física del jugador, por esos puntos.
func _andar(puntos: Array) -> bool:
	for pt in puntos:
		var meta := pt as Vector2 + Vector2(o.x, o.z)
		var quedan := 120
		while true:
			var v := meta - Vector2(j.global_position.x, j.global_position.z)
			if v.length() < 0.15:
				break
			quedan -= 1
			if quedan < 0:
				j.entrada_forzada = Vector2.ZERO
				return false
			j.entrada_forzada = v.normalized()
			await get_tree().physics_frame
	j.entrada_forzada = Vector2.ZERO
	return true


func _ir(que: String, a: Vector2, y: float) -> void:
	var de := Vector2(j.global_position.x - o.x, j.global_position.z - o.z)
	var c := _camino(de, a, y)
	var llega: bool = not c.is_empty() and await _andar(c)
	_ver("se entra andando: " + que, llega and absf(j.global_position.y - y) < 0.2)
	if not llega:
		print("CASA %s: %s, estaba en %s y se quedó en %s" % [que, "sin camino" if c.is_empty() else "atascado", de, j.global_position - o])
		j.global_position = Vector3(a.x + o.x, y + 0.1, a.y + o.z)


func _recorrer() -> void:
	j.set_physics_process(true)
	j.usar_entrada_forzada = true
	j.mirar(0.0, 0.0)
	j.global_position = o + Vector3(7.5, 0.1, -1.5)
	for i in 10:
		await get_tree().physics_frame
	var puertas := []
	for k in e.nodos:
		for n in e.nodos[k].get_children():
			if n.has_method("usar"):
				puertas.append(n)
	_ver("cerrada, la entrada no deja pasar", _camino(Vector2(7.5, -1.5), Vector2(7.5, 1.5), o.y).is_empty())
	j.mirar(PI, 0.0)
	j.global_position.z = o.z - 0.8
	_ver("junto a la entrada se puede abrir con E", j.buscar_objetivo().get("clase", "") == "puerta")
	j.mirar(0.0, 0.0)
	for n in puertas:
		n.usar()
	_ver("las %d puertas se abren" % puertas.size(), puertas.all(func(n): return n.abierta))
	await get_tree().physics_frame
	await get_tree().physics_frame
	for d in [["recibidor", Vector2(7.5, 1.75)], ["cocina", Vector2(4.5, 2.5)], ["almacén", Vector2(1.4, 1.75)], ["comedor", Vector2(6.0, 9.5)],
			["terraza por el comedor", Vector2(4.5, 13.25)], ["salón", Vector2(14.0, 8.5)], ["terraza por el salón", Vector2(13.5, 13.0)],
			["estudio", Vector2(13.5, 5.0)], ["baño de abajo", Vector2(12.75, 1.5)], ["pie de la escalera", Vector2(10.5, 6.75)]]:
		await _ir(d[0], d[1], o.y)
	_ver("se sube la escalera", await _andar([Vector2(10.5, 6.0), Vector2(10.5, 4.5), Vector2(10.5, 3.0), Vector2(10.5, 2.0)]) and absf(j.global_position.y - o.y - 3.0) < 0.2)
	for d in [["baño de arriba", Vector2(5.0, 1.75)], ["dormitorio principal", Vector2(4.5, 5.5)], ["balcón por el dormitorio", Vector2(4.5, 10.0)],
			["zona de descanso", Vector2(10.0, 7.0)], ["segunda habitación", Vector2(13.5, 2.0)], ["tercera habitación", Vector2(13.5, 7.5)],
			["balcón por la tercera habitación", Vector2(13.5, 10.0)], ["alto de la escalera", Vector2(10.5, 1.75)]]:
		await _ir(d[0], d[1], o.y + 3.0)
	_ver("se baja la escalera", await _andar([Vector2(10.5, 3.0), Vector2(10.5, 4.5), Vector2(10.5, 6.0), Vector2(10.5, 6.75)]) and absf(j.global_position.y - o.y) < 0.2)
	for n in puertas:
		n.usar()
	_ver("y se cierran", puertas.all(func(n): return not n.abierta))
	puertas[0].usar()
	j.set_physics_process(false)


func _guardado(s: Vector2i) -> void:
	var cama: Node
	for n in e.nodos[Vector4i(s.x, 1, s.y + 1, 17)].get_children():
		if n.has_method("acostarse"):
			cama = n
	j.global_position = cama.global_position
	cama.acostarse(j)
	_ver("se duerme en la cama grande", j.cama == cama)
	_ver("la partida se guarda", Guardado.guardar(p.mundo, j))
	var d := Guardado.leer()
	var forma_de := func(l): return l.keys().map(func(k): return [k, l[k]["tipo"], l[k]["material"], l[k].get("giro", 0), l[k]["y"]])
	var era: Array = forma_de.call(e.logica.piezas)
	p.queue_free()
	await get_tree().process_frame
	p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(d["semilla"], d)
	e = p.mundo.edificio
	j = p.jugador
	_ver("al cargarla están todas las piezas, igual que antes", forma_de.call(e.logica.piezas) == era and e.nodos.size() == era.size())
	_ver("con sus dos cofres", p.mundo.get_children().filter(func(n): return n.has_method("iniciar") == false and "inventario" in n and n != p.mundo.cofre_inicial and n != j).size() >= 2)
	_ver("con la puerta que dejaste abierta", Guardado._recoger(p.mundo, j)["puertas"].size() == 1)
	_ver("y despiertas en la cama grande", is_instance_valid(j.cama) and j.cama.get_parent() == e.nodos[Vector4i(s.x, 1, s.y + 1, 17)])


func _fotos() -> void:
	if not fotos:
		return
	p.interfaz.visible = false
	j.visible = false
	for v in FOTOS:
		if solo.is_empty() or v[0] in solo:
			Reloj.hora = v[3] if v.size() > 3 else 11.0
			await _foto("casa_" + v[0], o + v[1], o + v[2])
	p.interfaz.visible = true
	j.visible = true


var solo: Array = Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--solo=")).reduce(func(_l, a): return Array(a.trim_prefix("--solo=").split(",")), [])

const FOTOS := [
	["fuera_norte", Vector3(14, 3.4, -12.5), Vector3(8.5, 2.6, 1)], ["fuera_sur", Vector3(12, 4.5, 31), Vector3(9, 2.6, 10)],
	["fuera_este", Vector3(33, 4.5, 6), Vector3(12, 2.6, 8)], ["fuera_oeste", Vector3(-15, 4.5, 6), Vector3(6, 2.6, 8)],
	["fuera_aire", Vector3(28, 15, 26), Vector3(9, 2, 7)], ["fuera_noche", Vector3(18, 4, 28), Vector3(9, 3, 9), 21.5],
	["entrada", Vector3(8.8, 1.9, -6), Vector3(7.5, 1.6, 0)], ["terraza", Vector3(17, 2.2, 17.2), Vector3(5, 0.8, 12.5)],
	["recibidor", Vector3(7.3, 1.8, 0.6), Vector3(11, 1.2, 4.5)], ["cocina", Vector3(5.8, 1.8, 5.8), Vector3(1.5, 0.9, 1.2)],
	["comedor", Vector3(7.5, 1.9, 6.6), Vector3(2.5, 0.8, 9.8)], ["salon", Vector3(10.2, 1.9, 11.3), Vector3(16.5, 1.0, 7)],
	["salon_vistas", Vector3(12.8, 1.9, 6.6), Vector3(15.2, 1.1, 12)], ["almacen", Vector3(1.4, 2.1, 2.8), Vector3(1.5, 0.6, 0.6)],
	["bano_bajo", Vector3(12.4, 1.8, 2.6), Vector3(14.2, 0.8, 0.6)], ["estudio", Vector3(12.5, 1.9, 5.4), Vector3(16.8, 0.9, 1.6)],
	["escalera", Vector3(8.0, 1.8, 7.6), Vector3(10.8, 1.8, 3.5)],
	["dormitorio", Vector3(5.6, 4.9, 8.4), Vector3(0.8, 3.8, 4)], ["dormitorio_vistas", Vector3(2.4, 4.9, 1.6), Vector3(3.6, 4.0, 9)],
	["bano_alto", Vector3(3.3, 4.9, 0.4), Vector3(5.0, 3.6, 2.4)], ["descanso", Vector3(11.5, 4.9, 6.5), Vector3(6.5, 3.8, 7.6)],
	["segunda", Vector3(12.5, 4.9, 2.6), Vector3(16.8, 3.8, 0.8)], ["tercera", Vector3(12.5, 4.9, 8.4), Vector3(16.6, 3.8, 3.8)],
	["balcon", Vector3(17.3, 4.9, 9.7), Vector3(4, 3.8, 11)], ["balcon_vistas", Vector3(9, 4.9, 9.4), Vector3(9.5, 4.2, 30)],
	["salon_noche", Vector3(10.2, 1.9, 11.3), Vector3(16.5, 1.0, 7), 21.5],
]
