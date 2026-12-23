extends "res://entidades/guardian.gd"
# Gorm, el que no duerme. Su piel de roca lo para todo: solo se le puede herir cuando, tras embestir,
# se queda quieto con las grietas brillando. Una de cada dos cargas provoca además un derrumbe.

const Aspecto := preload("res://arte/aspecto.gd")
const CAIDA := 1.3  # segundos desde que se ve la marca hasta que cae la roca

var _grietas: Array = []
var _cargas := 0
var _roca: Node3D
var _resta := 0.0


func puede_salir() -> bool:
	return mundo.historia.misiones.hechos.has("nodo2")


func cambiar(nuevo: String) -> void:
	if nuevo == "perseguir" and estado == "embestir":
		nuevo = "abierta"
	elif nuevo == "concha":  # él no se esconde
		nuevo = "aviso"
	super.cambiar(nuevo)
	if nuevo == "aviso":
		_cargas += 1
		if _cargas % 2 == 0:
			derrumbe()


func recibir(dano: float, pesado: bool, romper: float) -> String:
	if estado != "escondido" and estado != "abierta" and vida > 0.0:
		return texto_protegido()
	return super.recibir(dano, pesado, romper)


func texto_protegido() -> String:
	return Texto.de("jefe.roca")


func derrumbe() -> void:
	_crear_roca(mundo.fauna.presa(global_position).global_position)


func extra():
	return _roca.global_position if is_instance_valid(_roca) else null


func poner_extra(x) -> void:
	if x != null and not is_instance_valid(_roca):
		_crear_roca(x)


func _crear_roca(donde: Vector3) -> void:
	_quitar_roca()
	_roca = Node3D.new()
	get_parent().add_child(_roca)
	_roca.global_position = donde
	var marca := MeshInstance3D.new()
	var disco := CylinderMesh.new()
	disco.top_radius = 2.5
	disco.bottom_radius = 2.5
	disco.height = 0.1
	marca.mesh = disco
	var rojo := StandardMaterial3D.new()
	rojo.albedo_color = Color(1.0, 0.25, 0.15, 0.5)
	rojo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marca.material_override = rojo
	_roca.add_child(marca)
	var piedra := MeshInstance3D.new()
	var mallas: Array = preload("res://arte/vestido_costa.gd").mallas_de_roca()
	piedra.mesh = mallas[randi() % mallas.size()]
	var caja := piedra.mesh.get_aabb()
	piedra.scale = Vector3(2.5, 2.1, 2.3) / caja.size  # un pedrusco compacto, no una laja
	piedra.position = -caja.get_center() * piedra.scale
	var roca := StandardMaterial3D.new()
	Aspecto.poner_textura(roca, "dark_rock_02", 1.0)
	roca.albedo_color = Color(1.8, 1.4, 1.2)  # la textura es casi negra; así queda del mismo color que su piel
	piedra.material_override = roca
	var cae := Node3D.new()  # gira sobre su centro
	cae.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	cae.add_child(piedra)
	cae.position.y = 14.0
	_roca.add_child(cae)
	_resta = CAIDA


func _quitar_roca() -> void:
	if is_instance_valid(_roca):
		_roca.queue_free()
	_roca = null


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	for g in _grietas:
		if g.visible != (estado == "abierta"):
			g.visible = not g.visible
			_cuerpo.brasas(3.0 if g.visible else 0.0)
	if not is_instance_valid(_roca):
		return
	if estado == "escondido":
		_quitar_roca()
		return
	_resta -= delta
	_roca.get_child(1).position.y = maxf(0.6, 14.0 * _resta / CAIDA)
	_roca.get_child(1).rotate_x(delta * 2.5)
	if _resta <= 0.0:
		for j in ([] if marioneta else mundo.fauna.jugadores()):  # el daño lo decide el anfitrión
			var v: Vector3 = j.global_position - _roca.global_position
			if Vector2(v.x, v.z).length() < 2.5:
				j.recibir_golpe(info["dano"], j.global_position, "derrumbe")
		_quitar_roca()


func morir() -> void:
	_quitar_roca()
	mundo.fauna.gorm_vencido = true
	mundo.fauna.retirar(self)
	var i := 0
	for id in info["botin"]:
		mundo.tirar(id, info["botin"][id], global_position + Vector3(i * 0.8, 0, 0))
		i += 1


func _crear_modelo() -> void:
	super._crear_modelo()
	var luz := OmniLight3D.new()  # lo que sale de las grietas cuando se abren
	luz.light_color = Color("6af0ff")
	luz.light_energy = 3.0
	luz.omni_range = 9.0
	luz.position = Vector3(0, 2.0, -1.8)
	luz.visible = false
	_modelo.add_child(luz)
	_grietas.append(luz)
