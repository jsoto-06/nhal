extends Node
# Los guardianes en su sitio, con el cielo de su escenario y la partida de verdad:
#   godot --path . res://pruebas/escenarios.tscn -- --capturas [--solo=gorm]        (sin ventana solo comprueba)

const Cielo := preload("res://mundo/cielo.gd")

var _mal := 0


func _ver(que: String, bien: bool) -> void:
	print("  %s  %s" % ["bien" if bien else "MAL", que])
	if not bien:
		_mal += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var solo := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--solo="):
			solo = a.trim_prefix("--solo=")
	preload("res://nucleo/guardado.gd").ruta = "user://pruebas.sav"
	var p = load("res://principal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	await p.empezar_partida(12345)
	print("  empezar tarda %d ms" % (Time.get_ticks_msec() - t0))
	p.interfaz.dialogo.cerrar()
	var m = p.mundo
	var j = p.jugador
	var f = m.fauna
	f.automatica = false
	j.cuerpo.dios = true
	Reloj.escala = 0.0
	Reloj.hora = 11.0
	await get_tree().process_frame
	_ver("lejos de las guaridas el cielo es el de siempre", m._cielo.peso == 0.0)
	for mat in [m.historia._nodo_mat, m.historia._nodo2_mat, m.historia._nodo3_mat]:
		_ver("los cristales tienen vetas y brillan por dentro", mat.albedo_texture != null and mat.emission_texture != null and mat.emission_enabled)
	for e in f.JEFES:  # como en una partida terminada
		f.set(e + "_vencido", true)
		m.historia.misiones.hechos[e] = true
		f.retirar(f.get(e))
	m.historia.misiones.hechos["final"] = true
	m.historia.eleccion = "volver"
	await get_tree().process_frame
	await get_tree().process_frame
	print("  " + f.despertar_jefes())
	_ver("F8 los trae a todos de vuelta", f.JEFES.keys().all(func(e): return is_instance_valid(f.get(e)) and f.get(e).despertado and f.get(e + "_vencido")))
	var con_foto := DisplayServer.get_name() != "headless"
	for e in f.JEFES:
		if solo != "" and not e in solo.split(","):
			continue
		var casa: Vector3 = f.casas[e]
		m.generar_sincrono(casa, 2)
		j.global_position = casa + Vector3(0, 0.6, 9.5)
		var a = f.get(e)
		for i in 400:
			await get_tree().process_frame
			if a.visible and m._cielo.peso > 0.9:
				break
		_ver("%s sale y su cielo es %s" % [e, Cielo.CIELOS[e][0]], a.visible and m._cielo.cual == e and m._cielo.peso > 0.9)
		if con_foto:
			a.set_physics_process(false)
			j.set_physics_process(false)
			p.interfaz.visible = false
			for n in m.get_children():
				if n.get_script() == preload("res://sistemas/truco_dios.gd"):
					n.get_child(0).visible = false
			var cam := Camera3D.new()
			cam.fov = 55.0
			add_child(cam)
			cam.make_current()
			var lado := Vector3(0, 0, 1) if e != "guardian" else Vector3(0, 0, 1)
			j.global_position = casa + lado * 7.0 + Vector3(-1.5, 0, 0)
			j.global_position.y = casa.y + 0.3 if e == "coro" else m.terreno.altura(j.global_position.x, j.global_position.z)
			a.global_position = casa
			if e != "coro":
				a.global_position.y = m.terreno.altura(casa.x, casa.z)
			a.rotation.y = PI
			if e == "espejismo":
				a._modelo.visible = true
			for v in [["1", Vector3(3.6, 1.7, 9.5), "perseguir"], ["2", Vector3(-4.6, 1.3, 6.0), "aviso"], ["3", Vector3(6.0, 1.2, 4.0), "abierta" if e == "gorm" else "embestir"]]:
				cam.global_position = a.global_position + v[1]
				var suelo: float = casa.y if e == "coro" else m.terreno.altura(cam.global_position.x, cam.global_position.z)
				cam.global_position.y = maxf(cam.global_position.y, suelo + 0.9)
				cam.look_at(a.global_position + Vector3(0, 2.3, 0))
				if e == "gorm":
					a._cuerpo.brasas(3.0 if v[2] == "abierta" else 0.0)
				for i in 40:
					a._cuerpo.mover(1.0 / 30.0, v[2], 2.5, 1.0)
					if e == "espejismo":
						a._modelo.visible = true
					if i > 10:
						await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("res://arte/capturas/escena_%s_%s.jpg" % [e, v[0]], 0.92)
			var n0 := Engine.get_frames_drawn()
			t0 = Time.get_ticks_usec()
			while Time.get_ticks_usec() - t0 < 700000:
				a._cuerpo.mover(1.0 / 60.0, "perseguir", 2.5, 1.0)
				await get_tree().process_frame
			print("  %s: %.1f fps" % [e, (Engine.get_frames_drawn() - n0) * 1e6 / (Time.get_ticks_usec() - t0)])
			cam.queue_free()
			a.set_physics_process(true)
			j.set_physics_process(true)
		a.vida = 1.0
		a.caparazon = 0.0
		a.cambiar("abierta" if e == "gorm" else "perseguir")
		a.recibir(50.0, true, 1.0)
		await get_tree().process_frame
		await get_tree().process_frame
		_ver("%s vuelve a caer" % e, not is_instance_valid(f.get(e)))
	print("ESCENARIOS: " + ("todo bien" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(1 if _mal else 0)
