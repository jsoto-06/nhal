extends "res://pruebas/lobo.gd"
# Ganarse a un lobo: se acerca a la comida, desconfía, come, te sigue, espera, te defiende y se guarda.
#   godot --headless --path . res://pruebas/domar.tscn -- --foto

const Guardado := preload("res://nucleo/guardado.gd")


# Agachado y con esto en la mano. El jugador se deja quieto para que las teclas no cambien nada.
func _ofrecer(id: String, agachado := true) -> void:
	j.inventario.casillas.fill(null)
	j.seleccion = 0
	if id != "":
		j.inventario.casillas[0] = {"id": id, "n": 20}
	j.agachado = agachado


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	await p.empezar_partida(12345)
	p.interfaz.dialogo.cerrar()
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second = 180
	Reloj.escala = 0.0
	Reloj.hora = 0.0  # de noche, lo más difícil
	j = p.jugador
	m = p.mundo
	f = m.fauna
	f.automatica = false
	j.cuerpo.dios = true
	f.viento = Vector3.RIGHT
	j.set_physics_process(false)
	seed(3)

	var l := _jauria(16.0)
	_ver("al principio es salvaje", l[0].nivel_confianza() == "salvaje")
	_ofrecer("baya")
	_ver("las bayas no le interesan", l[0].ofrenda(j) == "")
	_ofrecer("carne_cruda")
	_ver("se acerca uno a la carne", await _hasta(func(): return l.any(func(a): return a.global_position.distance_to(j.global_position) < 2.4), 40.0))
	var cerca: Array = l.filter(func(a): return a.global_position.distance_to(j.global_position) < 4.0)
	_ver("y los otros miran de lejos", cerca.size() == 1 and _todos(l, ["curioso"]))
	var w = cerca[0]
	var al: Vector3 = j.global_position - w.global_position
	j.mirar(atan2(al.x, al.z), 0.0)
	_ver("se puede tocar con E", "Darle carne cruda" in w.texto and "salvaje, 0/6" in w.texto and w.is_in_group("interactuables") and j.buscar_objetivo().get("nodo") == w)

	# Darle de comer con calma, contando rechazos.
	var rechazos := 0
	var bocados := 0
	var niveles := {}
	for i in 60:
		if w.domado:
			break
		niveles[w.nivel_confianza()] = true
		var antes: int = j.inventario.contar("carne_cruda")
		w._espera_comida = 0.0
		w.tratar(j)
		if j.inventario.contar("carne_cruda") < antes:
			bocados += 1
			_ver("tras el bocado %d está %s" % [bocados, w.nivel_confianza()], true)
			if bocados == 1:
				_ver("hay que esperar entre bocados", "masticando" in w.tratar(j) and w._espera_comida > 15.0)
		else:
			rechazos += 1
	_ver("queda domesticado con 6 bocados y algún rechazo (%d)" % rechazos, w.domado and bocados == 6 and rechazos > 0)
	_ver("pasa por salvaje, desconfiado y confiado", niveles.keys() == ["salvaje", "desconfiado", "confiado"])
	_ver("la historia lo apunta", m.historia.misiones.hechos.has("domado"))
	p.interfaz.dialogo.cerrar()  # MERA lo comenta
	_ver("el juego sigue", not get_tree().paused)
	_ver("ya no es de la manada", l.all(func(a): return a == w or not w in a.manada))

	# Levantarse de golpe.
	l = _jauria(16.0)
	l[0].confianza = 1
	l[0].global_position = j.global_position + Vector3(0, 0.3, -3)
	_ver("vuelve por la carne el que te conoce", await _hasta(func(): return l[0].estado == "curioso", 3.0))
	_ofrecer("carne_cruda", false)
	_ver("si te levantas de golpe, se aparta", await _hasta(func(): return l[0].estado == "huir", 2.0))
	_ver("si le pegas, pierdes su confianza", l[0].recibir(1.0, false, 1.0) != "" and l[0].confianza == 0)
	_jauria(16.0).map(func(a): f.retirar(a))

	# Seguir y esperar.
	_ofrecer("", false)
	var casa: Vector3 = j.global_position
	w.global_position = casa + Vector3(0, 0.3, -20)
	_ver("te sigue", await _hasta(func(): return w.global_position.distance_to(j.global_position) < 5.0, 10.0))
	j.mandar()
	_ver("con T se queda", not w.sigue)
	var puesto: Vector3 = w.global_position
	j.global_position = casa + Vector3(0, 0, 14)
	await _hasta(func(): return false, 3.0)
	_ver("espera en su sitio", w.global_position.distance_to(puesto) < 1.0)
	j.global_position = casa
	j.mandar()

	# Defender.
	var tigre = f.crear("tigre", casa + Vector3(0, 0, -9))
	tigre.global_position.y = m.terreno.altura(tigre.global_position.x, tigre.global_position.z) + 0.3
	tigre.cambiar("embestir")
	_ver("si te atacan, pelea", await _hasta(func(): return w.estado == "pelear" and tigre.vida < 120.0, 8.0))
	_ver("y el tigre se vuelve contra él", await _hasta(func(): return w.vida < 45.0, 8.0))
	w.vida = 5.0
	w._espera_golpe = 3.0
	tigre.cambiar("embestir")
	tigre._rival = w
	tigre._rival_t = 20.0
	_ver("cae malherido, pero no muere", await _hasta(func(): return w.estado == "malherido", 10.0) and is_instance_valid(w))
	f.retirar(tigre)
	_ofrecer("carne_asada")
	w.tratar(j)
	_ver("con carne se levanta", w.vida > 20.0 and await _hasta(func(): return w.estado != "malherido", 1.0))

	# Nunca contra ti ni contra otro domado.
	var otro = f.crear("lobo", w.global_position + Vector3(2, 0, 0))
	otro.domesticar()
	otro.estado = "embestir"
	j.cuerpo.dios = false
	var salud: float = j.cuerpo.salud
	w.vida = 45.0
	otro.vida = 45.0
	await _hasta(func(): return false, 5.0)
	_ver("dos domados no se pelean ni te atacan", w.vida == 45.0 and otro.vida == 45.0 and j.cuerpo.salud >= salud - 0.5 and w.estado in ["seguir", "quieto"])
	_ver("tus golpes no le hacen nada", w.recibir(20.0, true, 1.0) == "" and w.vida == 45.0)
	f.retirar(otro)

	# Guardar y cargar.
	w.vida = 30.0
	w.ordenar(false)
	var datos = bytes_to_var(var_to_bytes(Guardado._recoger(m, j)))
	var sitio: Vector3 = w.global_position
	f.retirar(w)
	datos["cosas"] = []
	Guardado.aplicar_jugador(datos, m, j)
	var mio = f.animales.filter(func(a): return a.domado)
	_ver("al cargar sigue siendo tuyo, donde lo dejaste", mio.size() == 1 and mio[0].especie == "lobo" and mio[0].vida == 30.0 and not mio[0].sigue and mio[0].global_position.distance_to(sitio) < 0.5)

	print("DOMAR: " + ("todo bien" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(1 if _mal else 0)
