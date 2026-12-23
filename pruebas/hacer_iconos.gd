extends Node
# Fotografía cada objeto (arte/iconos.gd) y guarda arte/iconos/<id>.png con fondo transparente.
# Necesita ventana: godot --path . res://pruebas/hacer_iconos.tscn   (con "-- id1 id2" solo hace esos)
# Con "-- --piezas" hace las de construir, en arte/iconos/piezas/<pieza>_<material>.png

const Iconos := preload("res://arte/iconos.gd")
const Objetos := preload("res://sistemas/objetos.gd")
const Edificio := preload("res://mundo/edificio.gd")
const Construccion := preload("res://sistemas/construccion.gd")
const TAM := 128


class Llano:
	func altura(_x: float, _z: float) -> float:
		return -0.4


func _ready() -> void:
	var ids: Array = Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("-"))
	var de_obra := "--piezas" in OS.get_cmdline_user_args()
	if de_obra:
		ids = []
		DirAccess.make_dir_recursive_absolute("res://arte/iconos/piezas")
		for t in Construccion.datos()["piezas"]:
			if Construccion.clase_de(t) == "objeto":  # ya tienen el suyo
				continue
			for m in Construccion.materiales_de(t):
				ids.append("piezas/%s_%s" % [t, m])
	elif ids.is_empty():
		ids = Objetos.ids()
	var vp := SubViewport.new()
	vp.size = Vector2i(TAM, TAM)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-0.9, 0.6, 0)
	luz.light_energy = 1.4
	vp.add_child(luz)
	var amb := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c8d0d8")
	env.ambient_light_energy = 0.7
	amb.environment = env
	vp.add_child(amb)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var mal := 0
	for id in ids:
		var obj: Node3D = _pieza(id) if de_obra else Iconos.crear(id)
		vp.add_child(obj)
		await get_tree().process_frame
		var caja := _caja(obj)
		if caja.size.length() < 0.01:
			print("  FALLA: %s no tiene dibujo" % id)
			mal += 1
		var centro := caja.get_center()
		var dir := Vector3(0.55, 0.62, 1.0).normalized()
		cam.size = maxf(caja.size.length() * 0.92, 0.4)
		if id in Iconos.HERRAMIENTAS:  # largas y finas: se encuadran por su lado mayor para que llenen la casilla
			cam.size = maxf(maxf(caja.size.x, caja.size.y) * 1.08, 0.4)
		cam.global_position = centro + dir * 12.0 + Vector3(0, -caja.size.y * 0.06, 0)
		cam.look_at(centro)
		await get_tree().process_frame
		await get_tree().process_frame
		vp.get_texture().get_image().save_png("res://arte/iconos/%s.png" % id)
		vp.remove_child(obj)
		obj.queue_free()
	print("ICONOS: %s (%d)" % ["todo bien" if mal == 0 else "FALLAN %d" % mal, ids.size()])
	get_tree().quit(mal)


func _pieza(id: String) -> Node3D:
	var partes := id.trim_prefix("piezas/").rsplit("_", true, 1)
	var e := Edificio.new()
	e.terreno = Llano.new()
	var mat := Edificio.acabado(partes[1], partes[0])
	mat.metallic = 0.0  # sin cielo que reflejar saldrían negros
	mat.albedo_color = mat.albedo_color.darkened(0.25 if partes[0] in ["techo", "tejado", "hastial"] and mat.albedo_texture == null else 0.0)
	var clase: int = {"losa": 0, "pared": 1, "columna": 3, "hueco": 4, "viga": 5, "mueble": 14}[Construccion.clase_de(partes[0])]
	var n := e._formar(Vector4i(0, 0, 0, clase), partes[0], 0.0, 0, mat, partes[1])
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count() if m.has_meta("modelo") else 0:
			var suyo: StandardMaterial3D = m.get_active_material(i).duplicate()  # el del juego lo comparten todas las piezas
			if suyo.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				suyo.metallic = 0.0
				m.set_surface_override_material(i, suyo)
	for hoja in n.get_children():
		if hoja.has_method("usar"):  # la puerta, entreabierta para que se distinga
			hoja.usar()
			hoja.set_process(false)
			hoja.rotation.y = -0.9
	e.free()
	return n


func _caja(n: Node) -> AABB:
	var r := AABB()
	var primero := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		r = a if primero else r.merge(a)
		primero = false
	return r
