extends Node3D
# Cada animal tiene su aspecto, mueve las patas al andar y los jefes siguen montándose. Con "-- --foto", imagen.

const Criatura := preload("res://entidades/criatura.gd")
const Setas := preload("res://arte/setas.gd")
const Menudo := preload("res://arte/menudo.gd")
const Construccion := preload("res://sistemas/construccion.gd")


class Llano:  # un terreno plano a 2 m
	func altura(_x: float, _z: float) -> float:
		return 2.0

var _bien := true


func _ready() -> void:
	var lista := []
	for par in [["troton", true], ["cria", false], ["rastrillo", false], ["mandibula", false], ["tigre", false], ["lobo", true]]:
		var a := Criatura.new()
		a.iniciar(null, par[0], par[1])
		add_child(a)
		a.position = Vector3(lista.size() * 2.8, 0, 0)
		a.rotation.y = 0.9
		lista.append(a)
		_ver(par[0] + ": tiene modelo animado", a._real != null and a._real.animacion.get_animation_list().size() >= 3)
	await get_tree().process_frame
	for i in 30:
		lista[0].position.z -= 0.05
		await get_tree().process_frame
	_ver("al andar, el trotón trota o galopa", lista[0]._real.animacion.current_animation in ["Trot", "Run_Gallop"])
	for i in 30:
		lista[2].position.z -= 0.02
		await get_tree().process_frame
	_ver("al andar, el rastrillo mueve las patas", lista[2]._real.animacion.current_animation in ["02_Walk", "03_Trot", "04_Gallop"])
	_ver("de cerca mueve las patas en cada imagen; de lejos, menos", Criatura.ritmo_gestos(10.0, false) == 0.0
		and Criatura.ritmo_gestos(30.0, true) < Criatura.ritmo_gestos(60.0, true) and Criatura.ritmo_gestos(60.0, false) <= 0.1)
	lista[4].recibir(5.0, false, 1.0)
	_ver("el tigre herido embiste en vez de huir", lista[4].estado == "embestir")
	# Andando, incluso vadeando (3 m/s), se deja atrás al cocodrilo; y siempre asoma.
	_ver("el cocodrilo es más lento que tú", lista[3].info["correr"] < 3.0)
	lista[3]._asomar()
	_ver("acechando en tierra casi no se hunde", lista[3]._modelo.position.y > -0.2)
	for jefe in ["ahogado", "gorm", "espejismo", "hiemal", "coro", "guardian"]:
		var b = load("res://entidades/%s.gd" % jefe).new()
		b.iniciar(null, jefe)
		add_child(b)
		_ver(jefe + ": sigue montándose", b._modelo.get_child_count() > 0)
		b.queue_free()
	var malla := Setas.malla()
	_ver("la seta apoya en el suelo", absf(malla.get_aabb().position.y + 0.12) < 0.05)
	# La valla se clava en el suelo, no la tira ni la gasta nada y no se le puede poner una pared encima.
	var obra := Construccion.new()
	var sitios := obra.candidatos("valla", Vector3(1, 2, 1), Llano.new())
	_ver("la valla tiene sitio en el suelo", not sitios.is_empty() and sitios[0]["motivo"] == "" and sitios[0]["y"] == 2.0)
	_ver("la valla se coloca", obra.colocar(sitios[0], "madera"))
	_ver("la valla no se cae ni se pudre", obra.colapsar().is_empty() and obra.desgastar(100000.0, 1.0).is_empty())
	_ver("sobre la valla no va una pared", obra.candidatos("pared", Vector3(1, 5, 1), Llano.new()).is_empty())
	_ver("la mata de bayas llega al suelo", absf(Menudo.bayas().get_aabb().position.y + 0.25) < 0.1)
	_ver("las piedras apoyan en el suelo", absf(Menudo.piedras().get_aabb().position.y + 0.11) < 0.06)
	var bichos = load("res://arte/bichos.gd").new()
	add_child(bichos)
	bichos.iniciar(null)
	_ver("las mariposas son modelos animados", bichos.mallas["mariposa"].get_child_count() == bichos.CUANTOS["mariposa"])
	_ver("hay los tres bichos de adorno", bichos.mallas.size() == 3 and bichos.sitios["mariposa"].size() == bichos.CUANTOS["mariposa"])
	bichos.queue_free()
	# La sala de la historia no se ve desde fuera, y sí estando dentro.
	var mundo = load("res://mundo/mundo.gd").new()
	add_child(mundo)
	mundo.iniciar(12345)
	var j = load("res://entidades/jugador.gd").new()
	j.mundo = mundo
	mundo.add_child(j)
	mundo.jugador = j
	var sala: Vector3 = mundo.historia.lugares["corazon"]
	var arriba: Array = mundo.historia.get_children().filter(func(n): return n is Node3D and mundo.historia.en_corazon(n.position))
	mundo.historia._ver_corazon()
	_ver("desde fuera no se ve la sala", arriba.size() >= 4 and arriba.all(func(n): return not n.visible))
	j.position = sala + Vector3(0, 1, 5)
	mundo.historia._ver_corazon()
	_ver("dentro sí se ve", arriba.all(func(n): return n.visible))
	mundo.queue_free()
	print("ANIMALES: ", "todo bien" if _bien else "MAL")
	if "--foto" in OS.get_cmdline_user_args():
		lista[0].position.z = 0.0
		await _foto(malla)
	get_tree().quit(0 if _bien else 1)


func _ver(que: String, ok: bool) -> void:
	_bien = _bien and ok
	if not ok:
		print("  MAL  ", que)


func _foto(malla: Mesh) -> void:
	for i in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = malla
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 2.0), Vector3(2.5 + i * 3.0, 0.24, 2.4)))
		mm.set_instance_color(0, [Color("b08a5a"), Color("d23a2a")][i])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = Setas.material()
		add_child(n)
	var suelo := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(40, 40)
	var verde := StandardMaterial3D.new()
	verde.albedo_color = Color("7d8a5a")
	plano.material = verde
	suelo.mesh = plano
	add_child(suelo)
	var camara := Camera3D.new()
	add_child(camara)
	camara.position = Vector3(4.2, 2.6, 7.5)
	camara.look_at(Vector3(4.2, 0.5, 0.5))
	camara.fov = 48.0
	var sol := DirectionalLight3D.new()
	sol.rotation = Vector3(-0.8, -0.5, 0)
	sol.shadow_enabled = true
	add_child(sol)
	var fondo := WorldEnvironment.new()
	fondo.environment = Environment.new()
	fondo.environment.background_mode = Environment.BG_COLOR
	fondo.environment.background_color = Color("9bb0bd")
	fondo.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	fondo.environment.ambient_light_color = Color("8090a0")
	add_child(fondo)
	DisplayServer.window_set_size(Vector2i(1600, 800))
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://arte/capturas/animales.png")
