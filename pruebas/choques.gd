extends "res://pruebas/construir.gd"
# Cómo se choca con todo: andar, saltar, caer, cuestas, paredes, escalera, cámara, animales y suelo picado. Sirve para comparar motores de choque.
#   godot --headless --fixed-fps 60 --path . res://pruebas/choques.tscn -- --foto
# Escribe cada medida en una línea "CHOQUE nombre valor", para poder comparar dos ejecuciones.

const Casa := preload("res://sistemas/casa_moderna.gd")
const Picar := preload("res://sistemas/picar.gd")

var t
var o: Vector3  # la esquina de la casa


func _ready() -> void:
	seed(7)
	await _empezar()
	t = p.mundo.terreno
	j.usar_entrada_forzada = true
	j.set_physics_process(true)
	print("CHOQUE motor ", ProjectSettings.get_setting("physics/3d/physics_engine"))
	await _suelo()
	await _cuestas()
	_a(t.punto_inicial() + Vector3.UP * 0.3)
	p.mundo.generar_sincrono(j.global_position, 3)
	await _pasos(5)
	var s: Vector2i = Casa.buscar_sitio(p.mundo, t.punto_inicial())
	await Casa.levantar(p.mundo, s, 0)
	o = Vector3(s.x * 3, e.logica.piezas[Vector4i(s.x, 0, s.y, 0)]["y"], s.y * 3)
	await _pasos(5)
	await _casa()
	await _animales()
	await _picado()
	print("CHOQUES: " + ("todo bien" if mal == 0 else "FALLAN %d" % mal))
	get_tree().quit(mal)


func _di(nombre: String, v) -> void:
	print("CHOQUE %s %s" % [nombre, snappedf(v, 0.01) if v is float else v])


func _pasos(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _a(pos: Vector3, yaw := 0.0) -> void:
	p.mundo.generar_sincrono(pos, 1)
	j.entrada_forzada = Vector2.ZERO
	j.correr_forzado = false
	j.velocity = Vector3.ZERO
	j.global_position = pos
	j.mirar(yaw, 0.0)
	j.cuerpo.reiniciar()
	j.aguante = 100.0
	j.cansado = false


func _en(x: float, z: float) -> Vector3:
	return Vector3(x, t.altura(x, z), z)


func _suelo() -> void:
	# Quieto en muchos sitios: ni se hunde ni flota.
	var l := []
	var ini: Vector3 = t.punto_inicial()
	for i in 24:
		var v := _en(ini.x + (i % 6) * 17.0 - 40.0, ini.z - 15.0 - (i / 6) * 19.0)
		_a(v + Vector3.UP * 0.5)
		await _pasos(40)
		l.append(snappedf(j.global_position.y - t.altura(j.global_position.x, j.global_position.z), 0.01))
	_di("quieto_sobre_el_suelo", l)
	_ver("quieto, ni se hunde ni flota (salvo encima de algo)", l.min() > -0.1 and l.filter(func(d): return d > 0.1).size() <= 2)
	# Andar, correr y saltar en la playa.
	for corre in [false, true]:
		_a(ini + Vector3.UP * 0.1, PI / 2.0)
		await _pasos(20)
		var de: Vector3 = j.global_position
		j.correr_forzado = corre
		j.entrada_forzada = Vector2(0, -1)
		await _pasos(120)
		var n := Vector2(j.global_position.x - de.x, j.global_position.z - de.z).length()
		_di("corre_2s" if corre else "anda_2s", n)
		_ver("corriendo" if corre else "andando" + " avanza", n > (10.0 if corre else 5.0))
	_a(ini + Vector3.UP * 0.1)
	await _pasos(20)
	var y0: float = j.global_position.y
	var cima := 0.0
	j._quiere_saltar = true
	var aire := 0
	for i in 90:
		await get_tree().physics_frame
		cima = maxf(cima, j.global_position.y - y0)
		aire += int(not j.is_on_floor())
	_di("salto_alto", cima)
	_di("salto_pasos", aire)
	_ver("salta y vuelve al suelo", cima > 0.7 and j.is_on_floor() and absf(j.global_position.y - y0) < 0.1)
	_a(ini + Vector3.UP * 12.0)
	await _pasos(150)
	_di("caida_queda", j.global_position.y - t.altura(j.global_position.x, j.global_position.z))
	_ver("cayendo de 12 m no atraviesa el suelo", absf(j.global_position.y - t.altura(j.global_position.x, j.global_position.z)) < 0.3)


# Cuesta arriba, en pendientes de verdad del mapa. Más de 42 grados no se sube.
func _cuestas() -> void:
	for g in [15, 30, 38, 48]:
		var n := 0
		var suma := 0.0
		for x in range(120, 1160, 9):
			for z in range(120, 1000, 9):
				var h: float = t.altura(x, z)
				if n >= 4 or h < 3.0:
					continue
				var d := Vector2(t.altura(x + 1, z) - t.altura(x - 1, z), t.altura(x, z + 1) - t.altura(x, z - 1)) / 2.0
				if absf(rad_to_deg(atan(d.length())) - g) > 1.5:
					continue
				var u := d.normalized()
				var sigue := true
				for m in [2.0, 4.0]:
					sigue = sigue and absf(rad_to_deg(atan((t.altura(x + u.x * m, z + u.y * m) - t.altura(x + u.x * (m - 2), z + u.y * (m - 2))) / 2.0)) - g) < 4.0
				if not sigue:
					continue
				_a(_en(x, z) + Vector3.UP * 0.15, atan2(-u.x, -u.y))
				await _pasos(15)
				var de: float = j.global_position.y
				j.entrada_forzada = Vector2(0, -1)
				await _pasos(60)
				suma += j.global_position.y - de
				n += 1
		_di("cuesta_%d_sitios" % g, n)
		if n > 0:
			_di("cuesta_%d_sube_1s" % g, suma / n)
			if g < 40:
				_ver("sube una cuesta de %d grados" % g, suma / n > 0.5)


func _casa() -> void:
	# Contra una pared: se para, andando, corriendo y volando.
	for modo in ["anda", "corre", "vuela"]:
		_a(o + Vector3(1.5, 0.1, -4.0) if modo != "vuela" else o + Vector3(1.5, 1.2, -9.0), PI)
		if modo == "vuela":
			j.velocity = Vector3(0, 0, 25)
			for i in 40:
				j.velocity = Vector3(0, 0, 25)
				j.move_and_slide()
		else:
			j.correr_forzado = modo == "corre"
			j.entrada_forzada = Vector2(0, -1)
			await _pasos(150)
		_di("pared_%s_z" % modo, j.global_position.z - o.z)
		_ver("la pared para al que %s" % modo, j.global_position.z - o.z < -0.3)
	# El escalón del cimiento y la escalera, arriba y abajo.
	_a(o + Vector3(10.5, 0.1, 7.3))
	await _pasos(10)
	j.entrada_forzada = Vector2(0, -1)
	var n := 0
	while j.global_position.z > o.z + 1.9 and n < 300:
		await get_tree().physics_frame
		n += 1
	_di("escalera_sube_pasos", n)
	_di("escalera_arriba_y", j.global_position.y - o.y)
	_ver("sube la escalera", n < 300 and absf(j.global_position.y - o.y - 3.0) < 0.2)
	j.entrada_forzada = Vector2(0, 1)
	n = 0
	while j.global_position.z < o.z + 6.9 and n < 300:
		await get_tree().physics_frame
		n += 1
	_di("escalera_baja_pasos", n)
	_di("escalera_abajo_y", j.global_position.y - o.y)
	_ver("baja la escalera", n < 300 and absf(j.global_position.y - o.y) < 0.2)
	# La cámara, dentro del salón: hasta dónde se separa en 16 direcciones.
	_a(o + Vector3(13.5, 0.1, 8.5))
	await _pasos(10)
	var largos := []
	for i in 16:
		j.mirar(i * TAU / 16.0, -0.2)
		await _pasos(3)
		largos.append(snappedf(j._brazo.get_hit_length(), 0.1))
	_di("camara", largos)
	# Adónde apuntas al construir.
	var rayos := []
	for i in 12:
		j.mirar(i * TAU / 12.0, -0.3)
		await _pasos(2)
		rayos.append(snappedf(j.camara.global_position.distance_to(j._punto_apuntado()), 0.1))
	_di("apunta", rayos)


func _animales() -> void:
	var f = p.mundo.fauna
	var l := []
	_a(o + Vector3(9, 0.5, -20))
	for especie in ["troton", "lobo", "tigre", "rastrillo"]:
		var a = f.crear(especie, o + Vector3(1.5 + l.size() * 4.6, 0, -12))
		a.set_physics_process(false)
		l.append(a)
	await _pasos(5)
	# Van derechos a la casa: chocan con ella y no la atraviesan.
	var de: Array = l.map(func(a): return a.global_position)
	for i in 420:
		for a in l:
			a._mover(Vector3(0, 0, 1), 3.0, 1.0 / 60.0)
		await get_tree().physics_frame
	for i in 4:
		var a = l[i]
		_di("%s_anda" % a.especie, a.global_position.z - de[i].z)
		_di("%s_queda_z" % a.especie, a.global_position.z - o.z)
		_ver("%s anda y no se mete en la casa ni en el suelo" % a.especie, a.global_position.z - de[i].z > 1.0 and a.global_position.y > t.altura(a.global_position.x, a.global_position.z) - 0.3)
	# Por el campo: se pegan al suelo.
	var peor := 0.0
	for i in 4:
		l[i].global_position = _en(o.x + i * 6.0, o.z - 40.0) + Vector3.UP * 0.3
	p.mundo.generar_sincrono(l[0].global_position, 1)
	for i in 300:
		for a in l:
			a._mover(Vector3(1, 0, -1), 4.0, 1.0 / 60.0)
		await get_tree().physics_frame
		if i > 30:
			for a in l:
				peor = maxf(peor, absf(a.global_position.y - t.altura(a.global_position.x, a.global_position.z)))
	_di("animales_separados_del_suelo", peor)
	_ver("los animales van pegados al suelo", peor < 0.6)
	# Muchos a la vez: con el motor de antes, 60 animales costaban unos 18 ms en cada paso y el juego se hundía a 7 imágenes por segundo.
	for a in l:
		f.retirar(a)
	l = []
	for i in 60:
		l.append(f.crear("troton", o + Vector3((i % 10) * 4.0 - 10.0, 0, -25.0 - (i / 10) * 4.0)))
	await _pasos(30)
	var c := Time.get_ticks_usec()
	for i in 20:
		for a in l:
			a._mover(a.frente(), 1.0, 1.0 / 60.0)
	var ms := (Time.get_ticks_usec() - c) / 20000.0
	print("  60 animales andando: %.1f ms en cada paso" % ms)
	_ver("60 animales caben de sobra en un paso", ms < 8.0)
	for a in l:
		f.retirar(a)


# Un hoyo hecho con el pico: el choque baja con el suelo.
func _picado() -> void:
	var v: Vector3 = _en(o.x + 40.0, o.z - 30.0)
	_a(v + Vector3.UP * 0.3)
	await _pasos(20)
	var antes: float = j.global_position.y
	for i in 12:
		Picar.golpear(p.mundo, v, v.y - 1.0, true)
	await _pasos(60)
	_di("hoyo_baja", antes - j.global_position.y)
	_di("hoyo_queda", j.global_position.y - t.altura(j.global_position.x, j.global_position.z))
	_ver("en un hoyo recién hecho se baja con el suelo", antes - j.global_position.y > 0.4 and absf(j.global_position.y - t.altura(j.global_position.x, j.global_position.z)) < 0.3)
