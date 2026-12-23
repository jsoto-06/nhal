extends Node3D
# Los monstruos de cerca, cada uno con el cielo de su escenario. Con ventana:
#   godot --path . res://pruebas/monstruos.tscn -- --capturas [--solo=gorm]

const Monstruo := preload("res://arte/monstruos/monstruo.gd")
const CIELOS := {"ahogado": "kloppenheim_07_puresky", "gorm": "belfast_sunset_puresky", "guardian": "kloofendal_overcast_puresky",
	"hiemal": "qwantani_night_puresky", "espejismo": "goegap", "coro": "small_cave"}


func _ready() -> void:
	var solo := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--solo="):
			solo = a.trim_prefix("--solo=")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var pano := PanoramaSkyMaterial.new()
	env.sky.sky_material = pano
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-40, 205, 0)
	sol.light_energy = 1.4
	sol.shadow_enabled = true
	add_child(sol)
	var suelo := MeshInstance3D.new()
	suelo.mesh = PlaneMesh.new()
	suelo.mesh.size = Vector2(60, 60)
	var ms := StandardMaterial3D.new()
	ms.albedo_color = Color("4a4640")
	suelo.material_override = ms
	add_child(suelo)
	var cam := Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	for e in CIELOS:
		if solo != "" and not e in solo.split(","):
			continue
		pano.panorama = load("res://arte/cielos/%s.hdr" % CIELOS[e])
		var vidrio: StandardMaterial3D = null
		if e == "espejismo":
			vidrio = preload("res://entidades/espejismo.gd").vidrio()
		var m := Monstruo.new(e, vidrio)
		add_child(m)
		for v in [["frente", Vector3(-3.2, 2.2, -6.6), "perseguir", 0.0], ["lado", Vector3(-7.4, 2.6, -1.0), "perseguir", 2.4], ["aviso", Vector3(2.6, 1.5, -6.6), "aviso", 0.0], ["cara", Vector3(-1.0, 2.6, -4.0), "abierta" if e == "gorm" else "embestir", 0.0 if e == "gorm" else 6.0]]:
			cam.position = v[1]
			cam.look_at(Vector3(0, 1.9 if v[0] != "cara" else 2.2, -0.3 if v[0] != "cara" else -1.0))
			m.brasas(3.0 if v[2] == "abierta" else 0.0) if e == "gorm" else null
			for i in 40:
				m.mover(1.0 / 30.0, v[2], v[3], 0.5)
				if i > 32:
					await get_tree().process_frame
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("res://arte/capturas/monstruo_%s_%s.jpg" % [e, v[0]], 0.92)
		m.queue_free()
	print("MONSTRUOS: vistos")
	get_tree().quit()
